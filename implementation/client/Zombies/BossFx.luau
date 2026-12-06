--!strict
-- BossFx (client, D-040): presentation for the boss's slam and roar, driven by GameState.BossEvent (BossService):
--   "windup" pos, seconds, radius  red ring on the floor that fills in over the windup; the boss's arms go up
--                                   (R6 shoulder C0 offsets, restored exactly afterwards)
--   "slam"   pos, radius           arms crash down, dust ring, camera shake comes from the ExplosionFx blast
--   "roar"   pos                   roar sound (SoundConfig.MISC.BOSS_ROAR) + a short red screen pulse
--   "knock"  velocity              only sent to a player inside the slam: pushes the local character (client-owned physics;
--                                   the server's MovementGuard excuses it for 1 s)
-- No animation assets yet (procedural, like the zombie flinches); an imported boss rig can replace the arm swing later.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SoundConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundConfig"))

local player = Players.LocalPlayer
local BossFx = {}
local started = false

local RING_COLOR = Color3.fromRGB(220, 30, 20)
local ARM_UP_DEG = 150

local function bossModel(): Model?
	local folder = Workspace:FindFirstChild("Zombies")
	if folder == nil then
		return nil
	end
	for _, m in folder:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Boss") == true and m:GetAttribute("Dead") ~= true then
			return m
		end
	end
	return nil
end

local function floorUnder(pos: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, name in { "Zombies", "LocalZombieFx", "WeaponFxLocal" } do
		local f = Workspace:FindFirstChild(name)
		if f then
			table.insert(ignore, f)
		end
	end
	if player.Character then
		table.insert(ignore, player.Character)
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -40, 0), params)
	return if hit then hit.Position else pos
end

local function disc(name: string, pos: Vector3, diameter: number, color: Color3, transparency: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency
	p.Size = Vector3.new(0.05, diameter, diameter)
	p.CFrame = CFrame.new(pos + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Parent = Workspace
	return p
end

local function arms(model: Model, up: boolean, seconds: number)
	local torso = model:FindFirstChild("Torso")
	if torso == nil then
		return
	end
	for _, name in { "Right Shoulder", "Left Shoulder" } do
		local joint = torso:FindFirstChild(name)
		if joint and joint:IsA("Motor6D") then
			local base = joint:GetAttribute("BossBaseC0")
			if typeof(base) ~= "CFrame" then
				joint:SetAttribute("BossBaseC0", joint.C0)
				base = joint.C0
			end
			-- R6 shoulders swing about their local X axis (sign UNVERIFIED in Studio; flip ARM_UP_DEG if arms go backwards)
			local side = if name == "Right Shoulder" then 1 else -1
			local goal = if up
				then (base :: CFrame) * CFrame.Angles(0, 0, math.rad(ARM_UP_DEG * side))
				else base :: CFrame
			TweenService:Create(joint, TweenInfo.new(seconds, Enum.EasingStyle.Quad), { C0 = goal }):Play()
		end
	end
end

local function playSound(id: string, pos: Vector3?)
	if id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = 1
	s.TimePosition = SoundConfig.startOf(id)
	if pos then
		local holder = Instance.new("Attachment")
		holder.WorldPosition = pos
		holder.Parent = Workspace.Terrain
		s.Parent = holder
		s.Ended:Connect(function()
			holder:Destroy()
		end)
	else
		s.Parent = SoundService
		s.Ended:Connect(function()
			s:Destroy()
		end)
	end
	s:Play()
end

local function windup(pos: Vector3, seconds: number, radius: number)
	local floor = floorUnder(pos)
	local outline = disc("SlamWarn", floor, radius * 2, RING_COLOR, 0.65)
	local core = disc("SlamFill", floor + Vector3.new(0, 0.01, 0), 0.5, RING_COLOR, 0.35)
	TweenService:Create(core, TweenInfo.new(seconds, Enum.EasingStyle.Linear), {
		Size = Vector3.new(0.05, radius * 2, radius * 2),
	}):Play()
	task.delay(seconds + 0.1, function()
		outline:Destroy()
		core:Destroy()
	end)
	local model = bossModel()
	if model then
		arms(model, true, seconds * 0.8)
	end
end

local function slam(pos: Vector3, radius: number)
	local model = bossModel()
	if model then
		arms(model, false, 0.12)
	end
	playSound(SoundConfig.MISC.BOSS_SLAM, pos)
	local floor = floorUnder(pos)
	local ring = disc("SlamDust", floor, 2, Color3.fromRGB(120, 108, 92), 0.3)
	ring.Material = Enum.Material.SmoothPlastic
	TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.05, radius * 2.2, radius * 2.2),
		Transparency = 1,
	}):Play()
	task.delay(0.5, function()
		ring:Destroy()
	end)
end

local function roar(pos: Vector3)
	playSound(SoundConfig.MISC.BOSS_ROAR, pos)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "BossRoar"
	cc.TintColor = Color3.fromRGB(255, 190, 180)
	cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(0.8), { TintColor = Color3.new(1, 1, 1) }):Play()
	task.delay(0.85, function()
		cc:Destroy()
	end)
end

local function knock(velocity: Vector3)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid then
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		root.AssemblyLinearVelocity = velocity
	end
end

-- D-093: a short centre banner for the mini-boss arriving / falling.
local function banner(title: string, sub: string)
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_BossBanner"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 6
	local function label(text: string, y: number, h: number, color: Color3): TextLabel
		local l = Instance.new("TextLabel")
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(0.5, y)
		l.Size = UDim2.fromScale(0.7, h)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBlack
		l.TextScaled = true
		l.Text = text
		l.TextColor3 = color
		l.TextStrokeTransparency = 0.2
		l.Parent = gui
		return l
	end
	local big = label(title, 0.24, 0.07, Color3.fromRGB(220, 40, 30))
	local small = label(sub, 0.3, 0.032, Color3.fromRGB(236, 220, 210))
	gui.Parent = player:WaitForChild("PlayerGui")
	task.delay(3.5, function()
		TweenService:Create(big, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(small, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(1.1)
		gui:Destroy()
	end)
end

function BossFx.start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		local state = ReplicatedStorage:WaitForChild("GameState", 30)
		local remote = state and state:WaitForChild("BossEvent", 30)
		if remote == nil or not remote:IsA("RemoteEvent") then
			return
		end
		remote.OnClientEvent:Connect(function(kind: any, a: any, b: any, c: any)
			if kind == "windup" and typeof(a) == "Vector3" and type(b) == "number" and type(c) == "number" then
				windup(a, math.clamp(b, 0.1, 3), math.clamp(c, 1, 40))
			elseif kind == "slam" and typeof(a) == "Vector3" and type(b) == "number" then
				slam(a, math.clamp(b, 1, 40))
			elseif kind == "roar" and typeof(a) == "Vector3" then
				roar(a)
			elseif kind == "knock" and typeof(a) == "Vector3" and a.Magnitude < 200 then
				knock(a)
			elseif kind == "mini" and type(a) == "string" then
				banner(a .. " IS HERE", "kill it for a power-up")
			elseif kind == "felled" and type(a) == "string" then
				banner(a .. " FALLS", "power-up dropped")
			end
		end)
	end)
end

return BossFx
