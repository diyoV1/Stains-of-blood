--!strict
-- LeanReplicator (client, D-048): makes shoulder peeks visible in third person.
--   Sending: reads CameraFeelController.getPeek() (-1..1), quantises it (PeekLogic.quantize) and sends it on
--   LeanRemotes.LeanIntent when it changes (at most every SEND_INTERVAL), plus a 1 s refresh so a dropped unreliable
--   packet cannot leave a lean stuck.
--   Showing: every OTHER character's server-written attribute Lean is smoothed and applied locally as a roll of the
--   waist joint (R15 "Waist", R6 "RootJoint") with the neck rolled partly back. Purely cosmetic, never sent anywhere.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PeekConfig = require(Shared:WaitForChild("PeekConfig"))
local PeekLogic = require(Shared:WaitForChild("PeekLogic"))

local player = Players.LocalPlayer
local LeanReplicator = {}
local started = false

type Rig = { waist: Motor6D, waistC0: CFrame, neck: Motor6D?, neckC0: CFrame?, alpha: number }
local rigs: { [Model]: Rig } = {}

local function findRig(character: Model): Rig?
	local waist: Motor6D? = nil
	local neck: Motor6D? = nil
	local upper = character:FindFirstChild("UpperTorso")
	if upper then
		local w = upper:FindFirstChild("Waist")
		waist = if w and w:IsA("Motor6D") then w else nil
		local head = character:FindFirstChild("Head")
		local n = head and head:FindFirstChild("Neck")
		neck = if n and n:IsA("Motor6D") then n else nil
	else
		local hrp = character:FindFirstChild("HumanoidRootPart")
		local r = hrp and hrp:FindFirstChild("RootJoint")
		waist = if r and r:IsA("Motor6D") then r else nil
		local torso = character:FindFirstChild("Torso")
		local n = torso and torso:FindFirstChild("Neck")
		neck = if n and n:IsA("Motor6D") then n else nil
	end
	if waist == nil then
		return nil
	end
	return {
		waist = waist,
		waistC0 = waist.C0,
		neck = neck,
		neckC0 = if neck then neck.C0 else nil,
		alpha = 0,
	}
end

local function rollAbout(c0: CFrame, angle: number): CFrame
	return CFrame.new(c0.Position) * CFrame.Angles(0, 0, angle) * c0.Rotation
end

local function applyOthers(dt: number)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local character = other.Character
			if character and character.Parent then
				local rig = rigs[character]
				if rig == nil or rig.waist.Parent == nil then
					rig = findRig(character)
					if rig then
						rigs[character] = rig
					end
				end
				if rig then
					local target = character:GetAttribute(PeekConfig.LEAN_ATTRIBUTE)
					local want = if type(target) == "number" and target == target then math.clamp(target, -1, 1) else 0
					rig.alpha = PeekLogic.step(rig.alpha, want, PeekConfig.BODY_SPEED, dt)
					-- positive lean = right. The roll is about the PARENT part's Z axis (the body's front-back axis), applied
					-- around the joint position so it works for R15 Waist and R6 RootJoint whatever their C0 rotation.
					local roll = math.rad(PeekConfig.BODY_LEAN_DEG) * rig.alpha
					rig.waist.C0 = rollAbout(rig.waistC0, -roll)
					if rig.neck and rig.neckC0 then
						rig.neck.C0 = rollAbout(rig.neckC0, roll * PeekConfig.HEAD_COUNTER)
					end
				end
			end
		end
	end
	for character in rigs do
		if character.Parent == nil then
			rigs[character] = nil
		end
	end
end

function LeanReplicator.start(getPeek: () -> number)
	if started then
		return
	end
	started = true
	local folder = ReplicatedStorage:WaitForChild(PeekConfig.REMOTES_FOLDER, 30)
	local remote = folder and folder:WaitForChild(PeekConfig.REMOTE_NAME, 30)
	local lastSent: number? = nil
	local sinceSend = math.huge
	RunService.Heartbeat:Connect(function(dt: number)
		sinceSend += dt
		if remote and remote:IsA("UnreliableRemoteEvent") then
			local q = PeekLogic.quantize(getPeek(), PeekConfig.SEND_STEPS)
			if (q ~= lastSent and sinceSend >= PeekConfig.SEND_INTERVAL) or sinceSend >= 1 then
				remote:FireServer(q)
				lastSent = q
				sinceSend = 0
			end
		end
		applyOthers(dt)
	end)
end

return LeanReplicator
