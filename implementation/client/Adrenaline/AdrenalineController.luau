--!strict
-- AdrenalineController (client): the Adrenaline Shot's input and presentation (architecture/adrenaline.md, D-021).
-- G (gamepad D-pad up) sends UseAdrenaline() - intent only. The server decides; everything here is cosmetic:
--   * inject motion: a part-built syringe rises in the left of the view, stabs, empties and drops (optimistic: it plays at the
--     press when the local attributes say a use should succeed; the boost effects wait for the server's phase).
--   * Boost (server phase): sharper colours, a heartbeat screen pulse, an FOV push, stamina refilled.
--   * Crash: washed-out colours.
--   * a small HUD line: count, cooldown and the key.
-- All numbers: implementation/shared/AdrenalineConfig.luau. Sound slots are empty until audio is approved.

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))

local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("AdrenalineConfig"))
local ClientRoot = script.Parent.Parent
local MovementController = require(ClientRoot:WaitForChild("Movement"):WaitForChild("MovementController"))
local CameraFeelController = require(ClientRoot:WaitForChild("Movement"):WaitForChild("CameraFeelController"))
local WeaponController = require(ClientRoot:WaitForChild("Weapon"):WaitForChild("WeaponController"))

local player = Players.LocalPlayer
local MAX_FRAME_DT = 0.1

local AdrenalineController = {}

local started = false
local remote: RemoteEvent? = nil
local injectStart = -10
local injecting = false
local syringe: Model? = nil
local liquid: BasePart? = nil
local plunger: BasePart? = nil
local liquidSize = Vector3.zero
local plungerRest = CFrame.identity
local liquidRest = CFrame.identity
local cc: ColorCorrectionEffect? = nil
local boostAlpha, crashAlpha = 0, 0
local lastPhase: string? = nil
local label: TextLabel? = nil
local heartbeat: Sound? = nil

---------------------------------------------------------------------------------------------------- helpers

local function smooth(a: number): number
	local t = math.clamp(a, 0, 1)
	return t * t * (3 - 2 * t)
end

local function playSlot(id: string): Sound?
	if id == "" then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Parent = SoundService
	return sound
end

local function part(
	model: Model,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	cyl: boolean
): Part
	local p = Instance.new("Part")
	p.Name = name
	if cyl then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Size = size
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = model
	return p
end

-- In-house syringe (D-016): barrel, red liquid, plunger, needle. Built along -Z (needle forward); cylinders lie on X, so
-- each is turned 90 degrees about Y. Offsets are relative to the model pivot (the barrel centre).
local ALONG = CFrame.Angles(0, math.rad(90), 0)
local OFFSETS: { [string]: CFrame } = {
	Barrel = ALONG,
	Liquid = CFrame.new(0, 0, -0.05) * ALONG,
	Plunger = CFrame.new(0, 0, 0.42),
	Needle = CFrame.new(0, 0, -0.55) * ALONG,
	Cap = CFrame.new(0, 0, 0.55),
}

local function buildSyringe(): Model
	local model = Instance.new("Model")
	model.Name = "AdrenalineSyringe"
	part(model, "Barrel", Vector3.new(0.7, 0.18, 0.18), Color3.fromRGB(200, 210, 215), Enum.Material.Glass, true).Transparency =
		0.45
	local l = part(model, "Liquid", Vector3.new(0.6, 0.13, 0.13), Color3.fromRGB(200, 20, 30), Enum.Material.Neon, true)
	part(model, "Plunger", Vector3.new(0.08, 0.08, 0.2), Color3.fromRGB(60, 60, 64), Enum.Material.Metal, false)
	part(model, "Needle", Vector3.new(0.4, 0.025, 0.025), Color3.fromRGB(190, 190, 195), Enum.Material.Metal, true)
	part(model, "Cap", Vector3.new(0.2, 0.05, 0.05), Color3.fromRGB(60, 60, 64), Enum.Material.Metal, false)
	liquid = l
	liquidSize = l.Size
	plunger = model:FindFirstChild("Plunger") :: BasePart
	liquidRest = OFFSETS.Liquid
	plungerRest = OFFSETS.Plunger
	return model
end

-- Camera-space keyframes of the inject motion (fraction of INJECT_TIME) - [ROBLOX] presentation.
local POSE_LOW = CFrame.new(-0.9, -1.6, -1.4) * CFrame.Angles(math.rad(20), math.rad(30), math.rad(-40))
local POSE_HOLD = CFrame.new(-0.45, -0.5, -1.1) * CFrame.Angles(math.rad(-10), math.rad(25), math.rad(-70))
local POSE_STAB = CFrame.new(-0.32, -0.72, -0.9) * CFrame.Angles(math.rad(-28), math.rad(25), math.rad(-70))

-- (pose, plunge 0..1) for inject progress u in 0..1.
local function injectPose(u: number): (CFrame, number)
	if u < 0.35 then
		return POSE_LOW:Lerp(POSE_HOLD, smooth(u / 0.35)), 0
	elseif u < 0.5 then
		return POSE_HOLD:Lerp(POSE_STAB, smooth((u - 0.35) / 0.15)), 0
	elseif u < 0.8 then
		return POSE_STAB, smooth((u - 0.5) / 0.3)
	end
	return POSE_STAB:Lerp(POSE_LOW, smooth((u - 0.8) / 0.2)), 1
end

local function placeSyringe(camera: Camera, pose: CFrame, plunge: number)
	local model = syringe
	if model == nil then
		return
	end
	local pivot = camera.CFrame * pose
	for name, offset in OFFSETS do
		local p = model:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.CFrame = pivot * offset
		end
	end
	local pl = plunger
	if pl then
		pl.CFrame = pivot * plungerRest * CFrame.new(0, 0, -0.5 * plunge)
	end
	local lq = liquid
	if lq then
		local remaining = math.max(0.02, 1 - plunge)
		lq.Size = Vector3.new(liquidSize.X * remaining, liquidSize.Y, liquidSize.Z)
		-- keep the liquid's needle end fixed while it shrinks
		lq.CFrame = pivot * liquidRest * CFrame.new(liquidSize.X * (1 - remaining) / 2, 0, 0)
	end
end

local function attrNumber(name: string): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" and v == v then v else 0
end

local function isAlive(): boolean
	local life = player:GetAttribute("LifeState")
	if life ~= nil and life ~= "Alive" then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- Local prediction of the server's checks, only to decide whether the inject motion should play.
local function likelyAccepted(): boolean
	return isAlive()
		and player:GetAttribute("MenuOpen") ~= true
		and attrNumber("AdrenalineCount") > 0
		and Workspace:GetServerTimeNow() >= attrNumber("AdrenalineReadyAt")
		and player:GetAttribute("AdrenalinePhase") == nil
end

---------------------------------------------------------------------------------------------------- use

local function onUseAction(_n: string, inputState: Enum.UserInputState, _i: InputObject): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Sink
	end
	if remote then
		remote:FireServer()
	end
	if not injecting and likelyAccepted() then
		injecting = true
		injectStart = os.clock()
		WeaponController.setHolstered(true)
		local camera = Workspace.CurrentCamera
		if camera and syringe then
			syringe.Parent = camera
		end
		local s = playSlot(C.SOUND_INJECT)
		if s then
			s:Play()
			task.delay(3, function()
				s:Destroy()
			end)
		end
	end
	return Enum.ContextActionResult.Sink
end

---------------------------------------------------------------------------------------------------- frame

local function onFrame(dtRaw: number)
	local dt = math.min(dtRaw, MAX_FRAME_DT)
	local camera = Workspace.CurrentCamera

	-- inject motion
	if injecting then
		local u = (os.clock() - injectStart) / C.INJECT_TIME
		if u >= 1 or camera == nil then
			injecting = false
			WeaponController.setHolstered(false)
			if syringe then
				syringe.Parent = nil
			end
		else
			local pose, plunge = injectPose(u)
			placeSyringe(camera :: Camera, pose, plunge)
		end
	end

	-- server phase -> effects
	local phase = player:GetAttribute("AdrenalinePhase")
	if phase ~= lastPhase then
		if phase == "Boost" then
			MovementController.refillStamina()
			if heartbeat then
				heartbeat:Play()
			end
		elseif lastPhase == "Boost" and heartbeat then
			heartbeat:Stop()
		end
		lastPhase = phase
	end
	local step = if C.FX_BLEND_TIME > 0 then dt / C.FX_BLEND_TIME else 1
	boostAlpha = math.clamp(boostAlpha + (if phase == "Boost" then step else -step), 0, 1)
	crashAlpha = math.clamp(crashAlpha + (if phase == "Crash" then step else -step), 0, 1)
	local effect = cc
	if effect then
		local beatsPerSecond = C.PULSE_BPM / 60
		local wave = math.max(0, math.sin(os.clock() * beatsPerSecond * 2 * math.pi))
		local beat = boostAlpha * wave ^ 8
		effect.Enabled = boostAlpha > 0 or crashAlpha > 0
		effect.Saturation = C.BOOST_SATURATION * boostAlpha + C.CRASH_SATURATION * crashAlpha
		effect.Contrast = C.BOOST_CONTRAST * boostAlpha
		effect.Brightness = C.PULSE_BRIGHTNESS * beat
		local tint = Color3.fromRGB(C.PULSE_TINT[1], C.PULSE_TINT[2], C.PULSE_TINT[3])
		effect.TintColor = Color3.new(1, 1, 1):Lerp(tint, beat)
	end
	CameraFeelController.setFovOffset(C.FOV_PUSH * boostAlpha)

	-- HUD line
	local l = label
	if l then
		local count = attrNumber("AdrenalineCount")
		local wait = attrNumber("AdrenalineReadyAt") - Workspace:GetServerTimeNow()
		local visible = player:GetAttribute("AdrenalineCount") ~= nil and player:GetAttribute("MenuOpen") ~= true
		l.Visible = visible
		if visible then
			if phase ~= nil then
				l.Text = string.format("ADRENALINE x%d  %s", count, string.upper(phase))
			elseif count > 0 and wait > 0 then
				l.Text = string.format("ADRENALINE x%d  %ds", count, math.ceil(wait))
			else
				l.Text = string.format("ADRENALINE x%d  [%s]", count, KeyBind.label("adrenaline"))
			end
			l.TextTransparency = if count > 0 then 0 else 0.5
		end
	end
end

---------------------------------------------------------------------------------------------------- start

local function buildHud()
	local gui = Instance.new("ScreenGui")
	gui.Name = "AdrenalineHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0, 1)
	l.Position = UDim2.fromScale(0.02, 0.8)
	l.Size = UDim2.fromScale(0.22, 0.035)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextColor3 = Color3.fromRGB(225, 60, 60)
	l.TextStrokeTransparency = 0.5
	l.Text = ""
	l.Visible = false
	l.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	label = l
end

-- Start after the main menu has closed (Main.client): needs movement, camera feel and the weapon controller running.
function AdrenalineController.start()
	if started then
		return
	end
	started = true
	syringe = buildSyringe()
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name = "AdrenalineCC"
	effect.Enabled = false
	effect.Parent = Lighting -- created by this client: local only
	cc = effect
	heartbeat = playSlot(C.SOUND_HEARTBEAT)
	if heartbeat then
		heartbeat.Looped = true
	end
	buildHud()
	KeyBind.bind(
		"SoB_Adrenaline",
		"adrenaline",
		onUseAction,
		true,
		{ (Enum.KeyCode :: any)[C.GAMEPAD_KEY] },
		Enum.ContextActionPriority.High.Value,
		function()
			ContextActionService:SetTitle("SoB_Adrenaline", "Stim")
			ContextActionService:SetPosition("SoB_Adrenaline", UDim2.new(1, -330, 1, -150))
		end
	)
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(C.REMOTES_FOLDER, 15)
		local r = folder and folder:WaitForChild("UseAdrenaline", 5)
		if r and r:IsA("RemoteEvent") then
			remote = r
		else
			warn("[AdrenalineController] UseAdrenaline remote not found")
		end
	end)
	RunService.RenderStepped:Connect(onFrame)
end

return AdrenalineController
