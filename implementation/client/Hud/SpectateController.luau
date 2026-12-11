--!strict
-- SpectateController (client, gap step 6; D-140 upgrade): while you are "Dead" (until the next round brings you back),
-- you watch a teammate who is still in the game (Alive first, then Downed).
--   Views (SpectateConfig): shoulder · first person · orbit (mouse / right stick turns it) · free cam (WASD / left stick,
--   Space / Ctrl up and down, mouse looks; stays near the one you watch).
--   Q / E, click / right click, L1 / R1 or the < > buttons: previous / next teammate. F, Y or the VIEW button: next view.
--   A card at the bottom shows who it is: name, health, Blood, gun.
-- Presentation only; the camera goes back to normal as soon as you are alive again.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Spectate = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SpectateConfig"))
local S, L = Spectate, Spectate.Logic

local SpectateController = {}

local BACK = 9 -- studs behind the target (shoulder view)
local UP = 3.2
local SIDE = 1.6
local SMOOTH = 0.18 -- 0..1 per frame toward the wanted camera

local started = false

local function candidates(me: Player): { Player }
	local alive, downed = {}, {}
	for _, p in Players:GetPlayers() do
		if p ~= me then
			local life = p:GetAttribute("LifeState")
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if root then
				if life == nil or life == "Alive" then
					table.insert(alive, p)
				elseif life == "Downed" then
					table.insert(downed, p)
				end
			end
		end
	end
	table.sort(alive, function(a, b)
		return a.UserId < b.UserId
	end)
	table.sort(downed, function(a, b)
		return a.UserId < b.UserId
	end)
	for _, p in downed do
		table.insert(alive, p)
	end
	return alive
end

local function text(parent: Instance, size: UDim2, pos: UDim2, bold: boolean): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size, l.Position = size, pos
	l.FontFace = Font.new(
		"rbxasset://fonts/families/GothamSSm.json",
		if bold then Enum.FontWeight.Bold else Enum.FontWeight.Medium
	)
	l.TextScaled = true
	l.TextColor3 = Color3.fromRGB(232, 222, 205)
	l.TextStrokeTransparency = 0.5
	l.Text = ""
	l.Parent = parent
	return l
end

function SpectateController.start(gui: ScreenGui?)
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer

	local screen = gui
	if screen == nil then
		local s = Instance.new("ScreenGui")
		s.Name = "SoB_Spectate"
		s.ResetOnSpawn = false
		s.IgnoreGuiInset = true
		s.DisplayOrder = 7
		s.Parent = player:WaitForChild("PlayerGui")
		screen = s
	end
	local label = text(screen :: ScreenGui, UDim2.fromScale(0.5, 0.035), UDim2.fromScale(0.25, 0.06), true)
	label.Name = "Spectating"
	label.Visible = false

	-- the card: who you watch
	local card = Instance.new("Frame")
	card.Name = "SpectateCard"
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.fromScale(0.5, 0.95)
	card.Size = UDim2.fromScale(0.34, 0.12)
	card.BackgroundColor3 = Color3.fromRGB(14, 6, 6)
	card.BackgroundTransparency = 0.2
	card.Visible = false
	card.Parent = screen
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0, 10)
	cc.Parent = card
	local ce = Instance.new("UIStroke")
	ce.Color = Color3.fromRGB(120, 30, 24)
	ce.Parent = card
	local name = text(card, UDim2.fromScale(0.62, 0.3), UDim2.fromScale(0.19, 0.06), true)
	local view = text(card, UDim2.fromScale(0.62, 0.18), UDim2.fromScale(0.19, 0.38), false)
	view.TextColor3 = Color3.fromRGB(200, 150, 120)
	local barBack = Instance.new("Frame")
	barBack.Position = UDim2.fromScale(0.19, 0.62)
	barBack.Size = UDim2.fromScale(0.62, 0.14)
	barBack.BackgroundColor3 = Color3.fromRGB(50, 30, 28)
	barBack.BorderSizePixel = 0
	barBack.Parent = card
	local bar = Instance.new("Frame")
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = Color3.fromRGB(200, 40, 34)
	bar.Size = UDim2.fromScale(1, 1)
	bar.Parent = barBack
	local hp = text(barBack, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), true)
	hp.ZIndex = 3
	local info = text(card, UDim2.fromScale(0.62, 0.16), UDim2.fromScale(0.19, 0.8), false)
	info.TextColor3 = Color3.fromRGB(255, 210, 120)
	local function arrow(t: string, x: number): TextButton
		local b = Instance.new("TextButton")
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.fromScale(x, 0.5)
		b.Size = UDim2.fromScale(0.13, 0.7)
		b.BackgroundColor3 = Color3.fromRGB(60, 16, 14)
		b.TextColor3 = Color3.fromRGB(240, 225, 210)
		b.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
		b.TextScaled = true
		b.Text = t
		b.Parent = card
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = b
		return b
	end
	local prevB, nextB, viewB = arrow("<", 0.085), arrow(">", 0.915), arrow("VIEW", 0.5)
	viewB.AnchorPoint = Vector2.new(0.5, 1)
	viewB.Position = UDim2.fromScale(0.5, -0.08)
	viewB.Size = UDim2.fromScale(0.22, 0.42)

	local watching: Player? = nil
	local hidden: Model? = nil -- the character whose body we look out of
	local mode = "shoulder"
	local active = false
	local camCF: CFrame? = nil
	local yaw, pitch = 0, -0.25
	local freePos: Vector3? = nil
	local turned = os.clock() -- last time the player turned the view (orbit spins by itself otherwise)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.IgnoreWater = true

	local function showBody(model: Model?, on: boolean)
		if model then
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					(d :: any).LocalTransparencyModifier = if on then 0 else 1
				end
			end
		end
	end

	local function cycle(step: number)
		local list = candidates(player)
		local idx = 0
		for i, p in list do
			if p == watching then
				idx = i
			end
		end
		local n = L.cycle(idx, #list, step)
		watching = if n > 0 then list[n] else nil
		freePos = nil
	end

	local function setMode(m: string)
		mode = m
		freePos = nil
		turned = os.clock()
		UserInputService.MouseBehavior = if active and (m == "orbit" or m == "free")
			then Enum.MouseBehavior.LockCenter
			else Enum.MouseBehavior.Default
	end

	local function onAction(action: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		if action == "SoB_SpectateView" then
			setMode(L.nextMode(mode, 1))
			return Enum.ContextActionResult.Sink
		end
		local back = input.KeyCode == Enum.KeyCode.ButtonL1
			or input.KeyCode == Enum.KeyCode.Q
			or input.UserInputType == Enum.UserInputType.MouseButton2
		cycle(if back then -1 else 1)
		return Enum.ContextActionResult.Sink
	end
	prevB.Activated:Connect(function()
		cycle(-1)
	end)
	nextB.Activated:Connect(function()
		cycle(1)
	end)
	viewB.Activated:Connect(function()
		setMode(L.nextMode(mode, 1))
	end)

	UserInputService.InputChanged:Connect(function(input: InputObject)
		if not active then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch
		then
			yaw -= input.Delta.X * S.LOOK_SPEED
			pitch = L.clampPitch(pitch - input.Delta.Y * S.LOOK_SPEED)
			turned = os.clock()
		end
	end)

	local function setActive(on: boolean)
		if on == active then
			return
		end
		active = on
		local cam = Workspace.CurrentCamera
		if on then
			watching = nil
			cycle(1)
			camCF = nil
			setMode(mode)
			ContextActionService:BindActionAtPriority(
				"SoB_SpectateNext",
				onAction,
				false,
				Enum.ContextActionPriority.High.Value,
				Enum.UserInputType.MouseButton1,
				Enum.UserInputType.MouseButton2,
				Enum.KeyCode.ButtonR1,
				Enum.KeyCode.ButtonL1,
				Enum.KeyCode.Q,
				Enum.KeyCode.E
			)
			ContextActionService:BindActionAtPriority(
				"SoB_SpectateView",
				onAction,
				false,
				Enum.ContextActionPriority.High.Value,
				Enum.KeyCode.F,
				Enum.KeyCode.ButtonY
			)
			if cam then
				cam.CameraType = Enum.CameraType.Scriptable
			end
		else
			ContextActionService:UnbindAction("SoB_SpectateNext")
			ContextActionService:UnbindAction("SoB_SpectateView")
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			showBody(hidden, true)
			hidden = nil
			label.Visible = false
			card.Visible = false
			watching = nil
			if cam then
				cam.CameraType = Enum.CameraType.Custom
				local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					cam.CameraSubject = humanoid
				end
			end
		end
	end

	RunService:BindToRenderStep("SoB_Spectate", Enum.RenderPriority.Camera.Value + 20, function(dt: number)
		local dead = player:GetAttribute("LifeState") == "Dead" and player:GetAttribute("MenuOpen") ~= true
		setActive(dead)
		if not active then
			return
		end
		local cam = Workspace.CurrentCamera
		if cam == nil then
			return
		end
		cam.CameraType = Enum.CameraType.Scriptable
		local w = watching
		local wLife = w and w:GetAttribute("LifeState")
		if w == nil or w.Parent == nil or wLife == "Dead" or w.Character == nil then
			cycle(1)
			w = watching
		end
		local root = w and w.Character and w.Character:FindFirstChild("HumanoidRootPart")
		if w == nil or root == nil or not root:IsA("BasePart") then
			showBody(hidden, true)
			hidden = nil
			label.Text = "NO ONE LEFT TO WATCH"
			label.Visible = true
			card.Visible = false
			return
		end
		local char = w.Character :: Model
		-- the card
		label.Visible = false
		card.Visible = true
		name.Text = string.upper(w.DisplayName)
		view.Text = S.NAMES[mode] .. "   ·   F / Y: VIEW   ·   Q / E: PLAYER"
		local hum = char:FindFirstChildOfClass("Humanoid")
		local health, maxHealth = if hum then hum.Health else 0, if hum then hum.MaxHealth else 100
		bar.Size = UDim2.fromScale(math.clamp(health / math.max(maxHealth, 1), 0, 1), 1)
		bar.BackgroundColor3 = if wLife == "Downed" then Color3.fromRGB(230, 150, 40) else Color3.fromRGB(200, 40, 34)
		hp.Text = L.healthText(health, maxHealth, wLife :: string?)
		local points = w:GetAttribute("Points")
		local gun = w:GetAttribute("WeaponName")
		info.Text = string.format(
			"%s BLOOD   ·   %s",
			if type(points) == "number" then tostring(points) else "?",
			if type(gun) == "string" then string.upper(gun) else "-"
		)
		-- the body we look out of is hidden in first person only
		local wantHidden = if mode == "eyes" then char else nil
		if wantHidden ~= hidden then
			showBody(hidden, true)
			hidden = wantHidden
		end
		if hidden then
			showBody(hidden, false)
		end
		local focus = root.Position + Vector3.new(0, 1.8, 0)
		local ignore: { Instance } = { cam, char }
		if player.Character then
			table.insert(ignore, player.Character)
		end
		rayParams.FilterDescendantsInstances = ignore
		local function unblocked(wanted: Vector3): Vector3
			local hit = Workspace:Raycast(focus, wanted - focus, rayParams)
			return if hit then hit.Position + (focus - hit.Position).Unit * 0.6 else wanted
		end
		-- gamepad right stick turns orbit / free
		for _, s in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if s.KeyCode == Enum.KeyCode.Thumbstick2 and s.Position.Magnitude > 0.15 then
				yaw -= s.Position.X * dt * 2.5
				pitch = L.clampPitch(pitch + s.Position.Y * dt * 2)
				turned = os.clock()
			end
		end
		local target: CFrame
		if mode == "eyes" then
			local head = char:FindFirstChild("Head")
			target = if head and head:IsA("BasePart")
				then head.CFrame * CFrame.new(0, 0.2, -0.4)
				else root.CFrame * CFrame.new(0, 2, 0)
		elseif mode == "orbit" then
			if os.clock() - turned > 2 then
				yaw += S.ORBIT_SPIN * dt
			end
			local dir = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
			local wanted = focus + dir:VectorToWorldSpace(Vector3.new(0, 0, S.ORBIT_DISTANCE))
			target = CFrame.lookAt(unblocked(wanted + Vector3.new(0, S.ORBIT_HEIGHT * 0.3, 0)), focus)
		elseif mode == "free" then
			local look = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
			local move = Vector3.zero
			local function key(k: Enum.KeyCode): number
				return if UserInputService:IsKeyDown(k) then 1 else 0
			end
			move += Vector3.new(key(Enum.KeyCode.D) - key(Enum.KeyCode.A), 0, key(Enum.KeyCode.S) - key(Enum.KeyCode.W))
			for _, s in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
				if s.KeyCode == Enum.KeyCode.Thumbstick1 and s.Position.Magnitude > 0.15 then
					move += Vector3.new(s.Position.X, 0, -s.Position.Y)
				end
			end
			local up = key(Enum.KeyCode.Space) - key(Enum.KeyCode.LeftControl)
			local at = freePos or (camCF and (camCF :: CFrame).Position) or (focus + Vector3.new(0, 6, 10))
			at += (look:VectorToWorldSpace(move) + Vector3.new(0, up, 0)) * S.FREE_SPEED * dt
			local c = L.clampFree({ at.X, at.Y, at.Z }, { focus.X, focus.Y, focus.Z })
			freePos = Vector3.new(c[1], c[2], c[3])
			target = CFrame.new(freePos :: Vector3) * look
		else
			local turn = CFrame.Angles(0, select(2, root.CFrame:ToEulerAnglesYXZ()), 0)
			local wanted = root.Position + turn:VectorToWorldSpace(Vector3.new(SIDE, UP, BACK))
			target = CFrame.lookAt(unblocked(wanted), focus)
			yaw = select(2, target:ToEulerAnglesYXZ())
		end
		if mode == "eyes" or mode == "free" then
			camCF = target -- no lag: you steer these
		else
			camCF = if camCF then (camCF :: CFrame):Lerp(target, SMOOTH) else target
		end
		cam.CFrame = camCF :: CFrame
	end)
end

return SpectateController
