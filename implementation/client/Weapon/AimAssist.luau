--!strict
-- AimAssist (client, 2026-12-05): controller / touch aim assist (AimAssistConfig for the rules and values).
-- Runs before Roblox's camera module (RenderPriority.Camera - 2): the camera module rebuilds the view from the current
-- look direction, so a turn made here is kept, and CameraFeel's bob / roll is still added on top afterwards.
-- Presentation only: it turns the view; the server still validates every shot. Never fires.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AimAssistConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AimAssistConfig"))
local MenuState = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("MenuState"))
local WeaponController = require(script.Parent:WaitForChild("WeaponController"))

local C = AimAssistConfig
local L = AimAssistConfig.logic

local AimAssist = {}
local started = false

local function inputKind(): string
	if Players.LocalPlayer:GetAttribute("AimAssistDebug") == true then
		return "Gamepad" -- Studio test switch (mouse input never gets aim assist otherwise)
	end
	local t = UserInputService:GetLastInputType()
	if t == Enum.UserInputType.Touch then
		return "Touch"
	end
	if string.sub(t.Name, 1, 7) == "Gamepad" then
		return "Gamepad"
	end
	return "Mouse"
end

local function aimPoint(model: Model): BasePart?
	local part = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or model.PrimaryPart
	return if part and part:IsA("BasePart") then part else nil
end

type Target = { model: Model, part: BasePart, angle: number }

-- Visible living zombies with their angle from the crosshair (degrees).
local function scan(cam: Camera, maxAngle: number): { Target }
	local out: { Target } = {}
	local folder = Workspace:FindFirstChild("Zombies")
	if folder == nil then
		return out
	end
	local origin = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local character = Players.LocalPlayer.Character
	params.FilterDescendantsInstances = if character then { character, cam } else { cam }
	local cands = {}
	for _, m in folder:GetChildren() do
		local h = m:FindFirstChildOfClass("Humanoid")
		local part = if m:IsA("Model") then aimPoint(m) else nil
		if h and h.Health > 0 and part then
			local to = part.Position - origin
			local dist = to.Magnitude
			if dist > 0.5 then
				local angle = math.deg(math.acos(math.clamp(look:Dot(to.Unit), -1, 1)))
				if angle <= maxAngle and dist <= C.RANGE then
					local hit = Workspace:Raycast(origin, to, params)
					if hit == nil or hit.Instance:IsDescendantOf(m) then
						table.insert(out, { model = m :: Model, part = part, angle = angle })
						table.insert(cands, { angle = angle, distance = dist })
					end
				end
			end
		end
	end
	local best = L.pick(cands, maxAngle, C.RANGE)
	return if best then { out[best] } else {}
end

local function turnToward(cam: Camera, target: Vector3, share: number)
	local pos = cam.CFrame.Position
	local want = (target - pos).Unit
	local dir = cam.CFrame.LookVector:Lerp(want, share)
	if dir.Magnitude > 1e-3 then
		cam.CFrame = CFrame.lookAt(pos, pos + dir.Unit)
	end
end

function AimAssist.start()
	if started then
		return
	end
	started = true
	local wasAiming = false
	local snap: { part: BasePart, elapsed: number }? = nil
	local follow: { part: BasePart, dir: Vector3 }? = nil
	RunService:BindToRenderStep("SoB_AimAssist", Enum.RenderPriority.Camera.Value - 2, function(dt: number)
		local cam = Workspace.CurrentCamera
		local aiming = WeaponController.getAdsAlpha() > 0.05
		local on = cam ~= nil
			and Players.LocalPlayer:GetAttribute("MenuOpen") ~= true
			and L.eligible(inputKind(), MenuState.get().aimAssist)
		if not on or not aiming then
			wasAiming = aiming
			snap, follow = nil, nil
			return
		end
		local camera = cam :: Camera
		if not wasAiming then
			wasAiming = true
			local t = scan(camera, C.SNAP_ANGLE)[1]
			snap = if t then { part = t.part, elapsed = 0 } else nil
			if Players.LocalPlayer:GetAttribute("AimAssistDebug") == true then
				Players.LocalPlayer:SetAttribute("AimAssistTarget", if t then t.model.Name else "none")
			end
		end
		local s = snap
		if s then
			if s.part.Parent == nil then
				snap = nil
			else
				local share = L.snapStep(s.elapsed, dt, C.SNAP_TIME)
				s.elapsed += dt
				turnToward(camera, s.part.Position, share)
				if share >= 1 then
					snap = nil
				end
				return
			end
		end
		-- follow: keep FOLLOW of the target's angular movement since last frame
		local origin = camera.CFrame.Position
		local f = follow
		if f and f.part.Parent ~= nil then
			local now = (f.part.Position - origin).Unit
			local moved = math.deg(math.acos(math.clamp(now:Dot(f.dir), -1, 1)))
			if moved > 0.01 and moved < 10 then
				local look = camera.CFrame.LookVector
				local turn = CFrame.fromRotationBetweenVectors(f.dir, now)
				local fullDir = turn:VectorToWorldSpace(look)
				local dir = look:Lerp(fullDir, C.FOLLOW)
				camera.CFrame = CFrame.lookAt(origin, origin + dir.Unit)
			end
		end
		local t = scan(camera, C.FOLLOW_ANGLE)[1]
		follow = if t then { part = t.part, dir = (t.part.Position - origin).Unit } else nil
	end)
end

return AimAssist
