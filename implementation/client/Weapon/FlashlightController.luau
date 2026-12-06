--!strict
-- FlashlightController (client, 2026-12-04; 2026-12-05 owner: "the hand is floating... how can you hold a weapon with
-- two hands and a flashlight with a third"): the light is now a TACTICAL LIGHT clamped under the gun's barrel. It rides
-- the viewmodel muzzle every frame (recoil, sway, reload all move it) and shines where the gun points. With no gun in
-- view (holstered) it becomes a chest light (invisible body, same beam). Key: SETTINGS > KEY BINDS "Flashlight"
-- (default V), gamepad DPadDown. The server copy (FlashlightService, chest-mounted) is hidden for you and seen by
-- everyone else. Turns off by itself in menus and when you go down.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))
-- D-112: tap = on / off, HOLD = buy the next tier (FlashlightConfig)
local FlashlightConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FlashlightConfig"))

local FlashlightController = {}

local started = false
local CHEST = CFrame.new(0.25, -0.55, -0.3) -- fallback mount when no gun is in view (holstered)

function FlashlightController.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local on = false
	local remote: RemoteEvent? = nil
	local upgradeRemote: RemoteEvent? = nil
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("FlashlightRemotes", 86400) -- the game services start only after the map pick: wait as long as the menu stays open
		local r = folder and folder:WaitForChild("Toggle", 10)
		if r and r:IsA("RemoteEvent") then
			remote = r
		end
		local u = folder and folder:WaitForChild(FlashlightConfig.REMOTE, 10)
		if u and u:IsA("RemoteEvent") then
			upgradeRemote = u
		end
	end)

	-- local first-person torch
	local model = Instance.new("Model")
	model.Name = "LocalFlashlight"
	local function piece(name: string, size: Vector3, color: Color3, material: Enum.Material, at: CFrame): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p:SetAttribute("Offset", at)
		p.Parent = model
		return p
	end
	-- under-barrel light: clamp ring, tube, bezel, lens (offsets are along the barrel, -Z = forward)
	local clamp = piece(
		"Clamp",
		Vector3.new(0.13, 0.1, 0.16),
		Color3.fromRGB(22, 22, 24),
		Enum.Material.Metal,
		CFrame.new(0, 0.07, 0.05)
	)
	local tube =
		piece("Tube", Vector3.new(0.1, 0.1, 0.34), Color3.fromRGB(30, 30, 33), Enum.Material.Metal, CFrame.new())
	local bezel = piece(
		"Bezel",
		Vector3.new(0.14, 0.14, 0.07),
		Color3.fromRGB(40, 40, 44),
		Enum.Material.Metal,
		CFrame.new(0, 0, -0.19)
	)
	local lens = piece(
		"Lens",
		Vector3.new(0.11, 0.11, 0.02),
		Color3.fromRGB(255, 246, 220),
		Enum.Material.Neon,
		CFrame.new(0, 0, -0.23)
	)
	local beam = Instance.new("SpotLight")
	beam.Face = Enum.NormalId.Front
	beam.Angle = 48
	beam.Range = 50
	beam.Brightness = 3.2
	beam.Color = Color3.fromRGB(255, 244, 220)
	beam.Shadows = true
	beam.Parent = lens
	local glow = Instance.new("PointLight")
	glow.Range = 3
	glow.Brightness = 0.6
	glow.Color = Color3.fromRGB(255, 240, 210)
	glow.Parent = lens
	local parts = { clamp, tube, bezel, lens }
	model.Parent = nil
	-- D-112: the glow around you (stronger tiers light the dark next to you, not only where you aim)
	local aura = Instance.new("PointLight")
	aura.Color = Color3.fromRGB(255, 236, 205)
	aura.Shadows = false
	aura.Enabled = false
	aura.Parent = lens -- rides with the light (and survives respawns)
	local function applyTier()
		local t = FlashlightConfig.tier(player:GetAttribute(FlashlightConfig.ATTRIBUTE))
		beam.Range = t.range
		beam.Brightness = t.brightness
		beam.Angle = t.angle
		aura.Range = t.aura
		aura.Brightness = t.auraBrightness
		aura.Enabled = on and t.aura > 0
	end
	player:GetAttributeChangedSignal(FlashlightConfig.ATTRIBUTE):Connect(applyTier)
	applyTier()

	local current: CFrame? = nil

	local function hideServerTorch()
		local character = player.Character
		local torch = character and character:FindFirstChild("Torch")
		if torch and torch:IsA("BasePart") then
			torch.LocalTransparencyModifier = 1
			local b = torch:FindFirstChild("Beam")
			if b and b:IsA("SpotLight") then
				b.Enabled = false -- local only: our own beam comes from the view torch
			end
		end
	end

	local function setOn(v: boolean)
		if v == on then
			return
		end
		on = v
		model.Parent = if on then Workspace.CurrentCamera else nil
		aura.Enabled = on and aura.Range > 0
		current = nil
		if remote then
			remote:FireServer(on)
		end
	end

	RunService:BindToRenderStep("SoB_Flashlight", Enum.RenderPriority.Camera.Value + 3, function(_dt: number)
		if not on then
			return
		end
		local downed = player:GetAttribute("LifeState") ~= nil and player:GetAttribute("LifeState") ~= "Alive"
		if player:GetAttribute("MenuOpen") == true or downed then
			setOn(false)
			return
		end
		hideServerTorch()
		local cam = Workspace.CurrentCamera
		if cam == nil then
			return
		end
		local muzzle: Attachment? = nil
		local vmModel = cam:FindFirstChild("Viewmodel")
		if vmModel then
			local m = vmModel:FindFirstChild("Muzzle", true)
			if m and m:IsA("Attachment") then
				muzzle = m
			end
		end
		local look = cam.CFrame.LookVector
		local target: CFrame
		local visible = muzzle ~= nil
		if muzzle then
			-- under the barrel, a little behind the muzzle; aimed like the gun (the camera look, which the gun follows)
			local at = muzzle.WorldPosition - look * 0.32 - cam.CFrame.UpVector * 0.1
			target = CFrame.lookAt(at, at + look, cam.CFrame.UpVector)
		else
			target = cam.CFrame * CHEST
		end
		current = target -- rigid with the gun: no lag (that was the floating feel)
		for _, p in parts do
			p.LocalTransparencyModifier = if visible then 0 else 1
		end
		for _, p in parts do
			local off = p:GetAttribute("Offset")
			p.CFrame = (current :: CFrame) * (if typeof(off) == "CFrame" then off else CFrame.new())
		end
	end)

	-- 2026-12-05 (owner: "i need the button to activate the flashlight"): a LIGHT card beside the item cards (bottom
	-- right) shows the key and the state and toggles on click. Touch devices use TouchLayout's "Light" button instead.
	local UserInputService = game:GetService("UserInputService")
	local padDownAt = 0
	local card: TextButton? = nil
	local holdBar: Frame? = nil
	local holdFrom: number? = nil -- os.clock() when the key / card press began (nil = not held)
	local upgradedThisHold = false
	local function refreshCard()
		local c = card
		if c == nil then
			return
		end
		local keyName = KeyBind.key("flashlight").Name
		local nextTier = FlashlightConfig.next(player:GetAttribute(FlashlightConfig.ATTRIBUTE))
		c.Text = keyName
			.. "\nLIGHT "
			.. (if on then "ON" else "OFF")
			.. (if nextTier then string.format("\nHOLD %d", nextTier.cost) else "\nMAX")
		local stroke = c:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if on then Color3.fromRGB(255, 214, 120) else Color3.fromRGB(120, 30, 26)
		end
		c.TextColor3 = if on then Color3.fromRGB(255, 230, 170) else Color3.fromRGB(200, 185, 175)
	end
	if not (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) then
		local gui = Instance.new("ScreenGui")
		gui.Name = "SoB_LightCard"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 3
		local b = Instance.new("TextButton")
		b.Name = "Light"
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.fromScale(0.832, 0.765)
		b.Size = UDim2.fromScale(0.1, 0.1)
		b.BackgroundColor3 = Color3.fromRGB(18, 10, 10)
		b.BackgroundTransparency = 0.35
		b.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
		b.TextScaled = true
		b.AutoButtonColor = false
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = 1
		ratio.Parent = b
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.12, 0)
		corner.Parent = b
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Thickness = 2
		stroke.Parent = b
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0.1, 0)
		pad.PaddingRight = UDim.new(0.1, 0)
		pad.PaddingTop = UDim.new(0.12, 0)
		pad.PaddingBottom = UDim.new(0.12, 0)
		pad.Parent = b
		-- D-112: hold progress along the bottom of the card (outside the padding)
		local bar = Instance.new("Frame")
		bar.Name = "Hold"
		bar.AnchorPoint = Vector2.new(0, 1)
		bar.Position = UDim2.fromScale(0, 1)
		bar.Size = UDim2.fromScale(0, 0.06)
		bar.BackgroundColor3 = Color3.fromRGB(255, 214, 120)
		bar.BorderSizePixel = 0
		bar.ZIndex = 2
		bar.Parent = gui
		holdBar = bar
		b.Parent = gui
		gui.Parent = player:WaitForChild("PlayerGui")
		card = b
		-- tap the card = on / off; hold it = upgrade (same as the key)
		b.MouseButton1Down:Connect(function()
			if player:GetAttribute("MenuOpen") ~= true then
				holdFrom = os.clock()
				upgradedThisHold = false
			end
		end)
		b.MouseButton1Up:Connect(function()
			if holdFrom and not upgradedThisHold then
				setOn(not on)
			end
			holdFrom = nil
		end)
		task.spawn(function()
			while gui.Parent do
				gui.Enabled = player:GetAttribute("MenuOpen") ~= true
				refreshCard()
				task.wait(0.25)
			end
		end)
	end

	KeyBind.bind(
		"SoB_Flashlight",
		"flashlight",
		function(_n: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
			-- D-091: on a gamepad D-pad down is shared with the Grave Charge: a TAP toggles the light (on release),
			-- a hold of MineController.HOLD s plants a mine instead.
			if input and input.KeyCode == Enum.KeyCode.DPadDown then
				if state == Enum.UserInputState.Begin then
					padDownAt = os.clock()
					return Enum.ContextActionResult.Sink
				elseif state ~= Enum.UserInputState.End or os.clock() - padDownAt >= 0.35 then
					return Enum.ContextActionResult.Pass
				end
			else
				-- keyboard: Begin starts the hold; End = a tap (toggle) unless the hold already bought a tier
				if player:GetAttribute("MenuOpen") == true then
					holdFrom = nil
					return Enum.ContextActionResult.Pass
				end
				if state == Enum.UserInputState.Begin then
					holdFrom = os.clock()
					upgradedThisHold = false
					return Enum.ContextActionResult.Sink
				elseif state == Enum.UserInputState.End then
					if holdFrom and not upgradedThisHold then
						setOn(not on)
					end
					holdFrom = nil
					return Enum.ContextActionResult.Sink
				end
				return Enum.ContextActionResult.Pass
			end
			if player:GetAttribute("MenuOpen") == true then
				return Enum.ContextActionResult.Pass
			end
			setOn(not on)
			return Enum.ContextActionResult.Sink
		end,
		false,
		{ Enum.KeyCode.DPadDown }
	)
	-- D-112: the hold timer (key or card): fills the bar under the card, buys the next tier at HOLD_TIME (light on)
	RunService.Heartbeat:Connect(function()
		local from = holdFrom
		local share = 0
		if from and not upgradedThisHold and FlashlightConfig.next(player:GetAttribute(FlashlightConfig.ATTRIBUTE)) then
			share = math.clamp((os.clock() - from) / FlashlightConfig.HOLD_TIME, 0, 1)
			if share >= 1 then
				upgradedThisHold = true
				share = 0
				if upgradeRemote then
					upgradeRemote:FireServer()
				end
				setOn(true)
			end
		end
		local bar = holdBar
		local c = card
		if bar and c then
			bar.Position = UDim2.fromOffset(c.AbsolutePosition.X, c.AbsolutePosition.Y + c.AbsoluteSize.Y + 3)
			bar.Size = UDim2.fromOffset(c.AbsoluteSize.X * share, 5)
		end
	end)

	-- a new character (PLAY, respawn) gets a fresh server torch: keep the light on and tell the server again
	player.CharacterAdded:Connect(function(character: Model)
		current = nil
		if on then
			character:WaitForChild("Torso", 10)
			if on and remote then
				remote:FireServer(true)
			end
		end
	end)
end

return FlashlightController
