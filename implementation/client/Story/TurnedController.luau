--!strict
-- TurnedController (client, D-139): what Chapter 4 looks and plays like once you are bitten (TurnedConfig).
--   fever  the screen beats red; everything else is normal
--   husk   no gun: two dead hands; fire = swipe (the normal Stab remote, the server decides what it hits)
--   boss   the same hands, bigger and burning, the shared bar of the Last Heart at the top, and three powers:
--          1 LEAP · 2 SCREAM · 3 BLACK HEART (gamepad LB / RB / Y, or touch the buttons). The server owns the
--          cooldowns and the damage; this file shows them and throws your own body for the leap.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Turned = require(Shared:WaitForChild("TurnedConfig"))
local MeleeConfig = require(Shared:WaitForChild("MeleeConfig"))
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local MusicController = require(script.Parent.Parent:WaitForChild("MusicController"))
local ViewmodelHide = require(script.Parent.Parent:WaitForChild("Weapon"):WaitForChild("ViewmodelHide"))
local C, L = Turned.config, Turned.logic

local TurnedController = {}

local player = Players.LocalPlayer
local started = false
local state: string? = nil
local swipeAt = -math.huge
local swipeSide = 1
local stabSent = true
local lastPower: { [string]: number } = {}
local holding = false -- fire held
local stab: RemoteEvent? = nil
local power: RemoteEvent? = nil

local KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.One] = "leap",
	[Enum.KeyCode.Two] = "scream",
	[Enum.KeyCode.Three] = "heart",
	[Enum.KeyCode.ButtonL1] = "leap",
	[Enum.KeyCode.ButtonR1] = "scream",
	[Enum.KeyCode.ButtonY] = "heart",
}
-- what a monster has no use for
local HIDDEN_GUIS = {
	"AdrenalineHud",
	"SoB_Daily",
	"SoB_Wrath",
	"SoB_Rank",
	"SoB_LightCard",
	"SoB_Grenade_Cook",
	"PerkHud",
	"FunHud",
	"RoundStatus",
	"GunPanel",
	"ItemCards",
}

local function busy(): boolean
	return player:GetAttribute("MenuOpen") == true
		or player:GetAttribute("InCutscene") == true
		or UserInputService:GetFocusedTextBox() ~= nil
end

local function rootPart(): BasePart?
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

------------------------------------------------------------------------------------------------ hands

type Hand = { model: Model, root: BasePart, side: number }
local hands: { Hand } = {}

local function dropHands()
	for _, h in hands do
		h.model:Destroy()
	end
	table.clear(hands)
end

local function buildHand(side: number, boss: boolean): Hand
	local m = Instance.new("Model")
	m.Name = "SoB_TurnedHand"
	local skin = if boss then Color3.fromRGB(40, 14, 16) else Color3.fromRGB(104, 112, 92)
	local function piece(size: Vector3, offset: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Size = size
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = offset
		p.Parent = m
		return p
	end
	local arm = piece(Vector3.new(0.34, 0.34, 1.5), CFrame.identity, skin, Enum.Material.Slate)
	piece(Vector3.new(0.4, 0.2, 0.42), CFrame.new(0, 0, -0.9), skin, Enum.Material.Slate)
	for i = -1, 1 do
		piece(
			Vector3.new(0.07, 0.07, 0.34),
			CFrame.new(i * 0.13, -0.02, -1.22) * CFrame.Angles(math.rad(-14), 0, 0),
			if boss then Color3.fromRGB(255, 50, 30) else Color3.fromRGB(60, 20, 18),
			if boss then Enum.Material.Neon else Enum.Material.SmoothPlastic
		)
	end
	piece(
		Vector3.new(0.3, 0.07, 0.07),
		CFrame.new(side * -0.13, -0.04, -0.86) * CFrame.Angles(0, math.rad(side * 40), 0),
		skin,
		Enum.Material.Slate
	)
	-- the bite, on the left arm
	if side < 0 then
		piece(
			Vector3.new(0.36, 0.1, 0.3),
			CFrame.new(0, 0.14, -0.1),
			Color3.fromRGB(110, 12, 14),
			if boss then Enum.Material.Neon else Enum.Material.SmoothPlastic
		)
	end
	if boss then
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 50, 30)
		l.Range = 26
		l.Brightness = 1.6
		l.Parent = arm
	end
	m.PrimaryPart = arm
	m.Parent = Workspace.CurrentCamera
	return { model = m, root = arm, side = side }
end

local function moveHands(now: number)
	local cam = Workspace.CurrentCamera
	if cam == nil then
		return
	end
	local third = player:GetAttribute("ThirdPerson") == true
	local a = (now - swipeAt) / 0.38
	for _, h in hands do
		local swing = if a >= 0 and a < 1 and h.side == swipeSide then math.sin(a * math.pi) else 0
		local sway = math.sin(now * 1.6 + h.side) * 0.03
		local at = CFrame.new(h.side * (0.75 - swing * 0.75), -0.62 + sway + swing * 0.35, -1.1 - swing * 0.7)
			* CFrame.Angles(math.rad(18 - swing * 30), math.rad(h.side * (8 + swing * 40)), math.rad(h.side * -12))
		local hide = third or busy()
		h.model:PivotTo(cam.CFrame * (if hide then CFrame.new(0, -500, 0) else at))
	end
end

------------------------------------------------------------------------------------------------ look

local grade: ColorCorrectionEffect? = nil

local function tickGrade(now: number)
	if state == nil then
		if grade then
			grade:Destroy()
			grade = nil
		end
		return
	end
	local g: ColorCorrectionEffect = grade :: any
	if g == nil then
		g = Instance.new("ColorCorrectionEffect")
		g.Name = "SoB_Turned"
		g.Parent = Lighting
		grade = g
	end
	g.Enabled = player:GetAttribute("InCutscene") ~= true
	-- two thumps a second and a half: a heart
	local k = (now % 1.3) / 1.3
	local beat = math.max(0, 1 - k * 5) + math.max(0, 1 - math.abs(k - 0.28) * 8) * 0.7
	if state == "fever" then
		g.TintColor = Color3.fromRGB(255, 226, 220):Lerp(Color3.fromRGB(255, 150, 140), beat * 0.7)
		g.Saturation = -0.25
		g.Contrast = 0.08 + beat * 0.06
		g.Brightness = 0
	elseif state == "husk" then
		g.TintColor = Color3.fromRGB(226, 160, 150):Lerp(Color3.fromRGB(255, 110, 100), beat * 0.5)
		g.Saturation = -0.55
		g.Contrast = 0.18
		g.Brightness = 0.1
	else
		g.TintColor = Color3.fromRGB(255, 120, 105):Lerp(Color3.fromRGB(255, 70, 60), beat * 0.6)
		g.Saturation = -0.2
		g.Contrast = 0.12 + beat * 0.06
		g.Brightness = 0.1
	end
end

------------------------------------------------------------------------------------------------ hud

local gui: ScreenGui
local bar: Frame
local fill: Frame
local row: Frame
local clawButton: TextButton
local cools: { [string]: Frame } = {}

local function stroke(of: GuiObject, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = color
	s.Thickness = thickness
	s.Parent = of
end

local function word(parent: Instance, text: string, pos: UDim2, size: UDim2, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Font = Enum.Font.GothamBlack
	l.TextScaled = true
	l.Text = text
	l.TextColor3 = color
	l.TextStrokeTransparency = 0.4
	l.ZIndex = 3
	l.Parent = parent
	return l
end

local function buildGui(use: (string) -> (), swipe: () -> ())
	gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Turned"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.fromScale(0.5, 0.12)
	bar.Size = UDim2.fromScale(0.42, 0.02)
	bar.BackgroundColor3 = Color3.fromRGB(20, 6, 6)
	bar.BackgroundTransparency = 0.2
	bar.BorderSizePixel = 0
	bar.Parent = gui
	stroke(bar, Color3.fromRGB(255, 60, 40), 1.5)
	fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(190, 14, 14)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	word(bar, "THE LAST HEART (YOU)", UDim2.fromScale(0, -1.7), UDim2.fromScale(1, 1.5), Color3.fromRGB(255, 220, 210))

	row = Instance.new("Frame")
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.fromScale(0.5, 0.965)
	row.Size = UDim2.fromScale(0.36, 0.085)
	row.BackgroundTransparency = 1
	row.Parent = gui
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0.03, 0)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	for i, id in C.POWER_ORDER do
		local b = Instance.new("TextButton")
		b.LayoutOrder = i
		b.Size = UDim2.fromScale(0.31, 1)
		b.BackgroundColor3 = Color3.fromRGB(60, 8, 8)
		b.BackgroundTransparency = 0.15
		b.Text = ""
		b.ClipsDescendants = true
		b.Parent = row
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.12, 0)
		c.Parent = b
		stroke(b, Color3.fromRGB(255, 60, 40), 2)
		word(b, C.POWER_NAMES[id], UDim2.fromScale(0.06, 0.44), UDim2.fromScale(0.88, 0.46), Color3.new(1, 1, 1))
		word(b, tostring(i), UDim2.fromScale(0.06, 0.06), UDim2.fromScale(0.88, 0.36), Color3.fromRGB(255, 150, 120))
		local cool = Instance.new("Frame")
		cool.BackgroundColor3 = Color3.new(0, 0, 0)
		cool.BackgroundTransparency = 0.35
		cool.BorderSizePixel = 0
		cool.Size = UDim2.fromScale(0, 1)
		cool.ZIndex = 4
		cool.Parent = b
		cools[id] = cool
		b.Activated:Connect(function()
			use(id)
		end)
	end

	clawButton = Instance.new("TextButton")
	clawButton.AnchorPoint = Vector2.new(1, 1)
	clawButton.Position = UDim2.fromScale(0.97, 0.7)
	clawButton.Size = UDim2.fromScale(0.1, 0.16)
	clawButton.BackgroundColor3 = Color3.fromRGB(90, 12, 12)
	clawButton.BackgroundTransparency = 0.3
	clawButton.Font = Enum.Font.GothamBlack
	clawButton.TextScaled = true
	clawButton.Text = "CLAW"
	clawButton.TextColor3 = Color3.new(1, 1, 1)
	clawButton.Parent = gui
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(1, 0)
	cc.Parent = clawButton
	clawButton.Activated:Connect(swipe)
end

local function tickGui(now: number, folder: Instance)
	local boss = state == "boss" and folder:GetAttribute("Active") == true -- not while the last choice is up
	gui.Enabled = L.clawed(state) and not busy()
	bar.Visible = boss
	row.Visible = boss
	clawButton.Visible = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local share = folder:GetAttribute("BossHealth")
	fill.Size = UDim2.fromScale(if type(share) == "number" then share else 1, 1)
	for id, f in cools do
		local last = lastPower[id]
		local left = if last then math.max(0, C.POWERS[id].cooldown - (now - last)) else 0
		f.Size = UDim2.fromScale(left / C.POWERS[id].cooldown, 1)
	end
end

local hud: { Instance } = {}
local shown: { [Instance]: string } = {}
local function findHud()
	table.clear(hud)
	local pg = player:FindFirstChild("PlayerGui")
	for _, name in HIDDEN_GUIS do
		local g = pg and pg:FindFirstChild(name, true)
		if g then
			table.insert(hud, g)
		end
	end
end
local function hideGuns(hide: boolean)
	if hide then
		for _, g in hud do
			local prop = if g:IsA("ScreenGui") then "Enabled" else "Visible"
			if (g :: any)[prop] == true then
				shown[g] = prop;
				(g :: any)[prop] = false
			end
		end
	else
		for g, prop in shown do
			(g :: any)[prop] = true
		end
		table.clear(shown)
	end
end

------------------------------------------------------------------------------------------------ fx

local function neon(size: Vector3, at: CFrame, color: Color3, life: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = at
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Parent = Workspace
	Debris:AddItem(p, life)
	return p
end

local function shot(from: Vector3, to: Vector3, strong: boolean)
	local d = (to - from).Magnitude
	if d < 1 then
		return
	end
	local w = if strong then 0.16 else 0.07
	local color = if strong then Color3.fromRGB(120, 220, 255) else Color3.fromRGB(255, 220, 150)
	local beam = neon(Vector3.new(w, w, d), CFrame.lookAt(from:Lerp(to, 0.5), to), color, 0.2)
	TweenService:Create(beam, TweenInfo.new(0.14), { Transparency = 1 }):Play()
	local muzzle = neon(Vector3.new(0.5, 0.5, 0.5), CFrame.new(from), color, 0.4)
	muzzle.Shape = Enum.PartType.Ball
	muzzle.Transparency = 0.2
	TweenService:Create(muzzle, TweenInfo.new(0.1), { Transparency = 1 }):Play()
	local s = Instance.new("Sound")
	s.SoundId = if strong then SoundConfig.MISC.TURRET_SHOT else "rbxassetid://9114727268"
	s.Volume = 0.35
	s.RollOffMaxDistance = 160
	s.PlaybackSpeed = 0.95 + math.random() * 0.1
	s.PlayOnRemove = true -- still heard after the small part is gone
	s.Parent = muzzle
	task.delay(0.02, function()
		s:Destroy()
	end)
end

local function ring(at: Vector3, radius: number, color: Color3, time: number)
	local p = neon(
		Vector3.new(0.4, 2, 2),
		CFrame.new(at - Vector3.new(0, 2.4, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color,
		time + 0.1
	)
	p.Shape = Enum.PartType.Cylinder
	p.Transparency = 0.35
	TweenService:Create(p, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.2, radius * 2, radius * 2),
		Transparency = 1,
	}):Play()
end

local function punch(strength: number, time: number)
	local cam = Workspace.CurrentCamera
	local t0 = os.clock()
	local name = "SoB_TurnedPunch"
	pcall(RunService.UnbindFromRenderStep, RunService, name)
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 6, function()
		local a = (os.clock() - t0) / time
		if a >= 1 or cam == nil then
			RunService:UnbindFromRenderStep(name)
			return
		end
		local k = strength * (1 - a)
		cam.CFrame *= CFrame.Angles(
			math.rad((math.random() - 0.5) * k),
			math.rad((math.random() - 0.5) * k),
			math.rad((math.random() - 0.5) * k)
		)
	end)
end

local FX: { [string]: (at: Vector3) -> () } = {
	land = function(at)
		ring(at, C.POWERS.leap.radius, Color3.fromRGB(255, 90, 50), 0.5)
		MusicController.sfx("slam", 0.8, 0.7)
		punch(5, 0.5)
	end,
	scream = function(at)
		for i = 0, 2 do
			task.delay(i * 0.12, ring, at, C.POWERS.scream.radius, Color3.fromRGB(255, 40, 40), 0.6)
		end
		MusicController.sfx("roar", 1, 1.15)
		punch(4, 0.8)
	end,
	heart = function(at)
		local b = neon(Vector3.one * 4, CFrame.new(at), Color3.fromRGB(120, 0, 8), 1.4)
		b.Shape = Enum.PartType.Ball
		b.Transparency = 0.2
		TweenService:Create(
			b,
			TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.one * C.POWERS.heart.radius * 2, Transparency = 1 }
		):Play()
		ring(at, C.POWERS.heart.radius, Color3.fromRGB(255, 20, 20), 1.2)
		MusicController.sfx("riser", 0.5, 1.6)
		MusicController.sfx("boom", 1, 0.5)
		punch(8, 1.2)
	end,
	fell = function(_at)
		MusicController.sfx("sting", 0.8, 0.8)
		MusicController.sfx("whisper", 0.8)
	end,
}

------------------------------------------------------------------------------------------------ acting

local function swipe()
	local now = os.clock()
	if not L.clawed(state) or busy() or now - swipeAt < MeleeConfig.COOLDOWN then
		return
	end
	swipeAt = now
	swipeSide = -swipeSide
	stabSent = false
end

local function use(id: string)
	local now = os.clock()
	local folder = ReplicatedStorage:FindFirstChild(C.FOLDER)
	if folder == nil or folder:GetAttribute("Active") ~= true then
		return
	end
	if state ~= "boss" or busy() or not L.ready(id, now, lastPower[id]) then
		return
	end
	lastPower[id] = now
	if power then
		power:FireServer(id)
	end
	if id == "leap" then
		local r = rootPart()
		local cam = Workspace.CurrentCamera
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if r and cam and h then
			local look = cam.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			flat = if flat.Magnitude > 0.05 then flat.Unit else r.CFrame.LookVector
			h:ChangeState(Enum.HumanoidStateType.Freefall)
			r.AssemblyLinearVelocity = flat * C.LEAP_FORWARD + Vector3.new(0, C.LEAP_UP, 0)
			MusicController.sfx("roar", 0.6, 1.4)
		end
	end
end

local function onState()
	local v = player:GetAttribute(C.ATTRIBUTE)
	state = if type(v) == "string" then v else nil
	dropHands()
	holding = false
	table.clear(lastPower)
	local clawed = L.clawed(state)
	ViewmodelHide.set("turned", clawed)
	if clawed then
		findHud()
		for _, side in { -1, 1 } do
			table.insert(hands, buildHand(side, state == "boss"))
		end
	else
		hideGuns(false)
	end
end

function TurnedController.start()
	if started then
		return
	end
	started = true
	local folder = ReplicatedStorage:WaitForChild(C.FOLDER, 120)
	if folder == nil then
		return
	end
	local p = folder:WaitForChild("Power", 30)
	power = if p and p:IsA("RemoteEvent") then p else nil
	local e = folder:WaitForChild("Fx", 30)
	local melee = ReplicatedStorage:WaitForChild(MeleeConfig.REMOTES_FOLDER, 30)
	local s = melee and melee:WaitForChild(MeleeConfig.STAB_REMOTE, 30)
	stab = if s and s:IsA("RemoteEvent") then s else nil
	buildGui(use, swipe)

	if e and e:IsA("RemoteEvent") then
		e.OnClientEvent:Connect(function(kind: any, a: any, b: any, c: any)
			if kind == "shot" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
				shot(a, b, c == true)
			elseif type(kind) == "string" and FX[kind] and typeof(a) == "Vector3" then
				FX[kind](a)
			end
		end)
	end

	UserInputService.InputBegan:Connect(function(input: InputObject)
		if not L.clawed(state) then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			holding = true
			swipe()
		else
			local id = KEYS[input.KeyCode]
			if id then
				use(id)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			holding = false
		end
	end)

	player:GetAttributeChangedSignal(C.ATTRIBUTE):Connect(onState)
	onState()

	RunService:BindToRenderStep("SoB_Turned", Enum.RenderPriority.Camera.Value + 4, function()
		local now = os.clock()
		tickGrade(now)
		tickGui(now, folder)
		if not L.clawed(state) then
			return
		end
		hideGuns(true)
		moveHands(now)
		if holding then
			swipe()
		end
		local cam = Workspace.CurrentCamera
		if not stabSent and now - swipeAt >= MeleeConfig.HIT_AT and cam then
			stabSent = true
			local head = player.Character and player.Character:FindFirstChild("Head")
			if stab and head and head:IsA("BasePart") then
				stab:FireServer(head.Position, cam.CFrame.LookVector, false)
			end
		end
	end)
end

return TurnedController
