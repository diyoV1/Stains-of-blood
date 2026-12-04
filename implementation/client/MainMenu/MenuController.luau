--!strict
-- MenuController: owns the main menu lifecycle (client only, no server involvement).
--   start()   builds the 3D backdrop, GUIs and effects; freezes the character; takes the camera.
--   PLAY      fire-sweep transition, then everything is destroyed and the camera returns to the character.
-- Freeze approach: while the menu shows, PlayerModule controls are disabled and the character's
-- HumanoidRootPart is anchored (the camera sits 20000 studs away so the character is never seen).
-- Both are undone in teardown(). Anchoring a locally owned character replicates, so it is safe on the server too.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local MenuSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MenuSettings"))
local ButtonFx = require(script.Parent:WaitForChild("ButtonFx"))
local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))
local MenuSounds = require(script.Parent:WaitForChild("MenuSounds"))
local MenuState = require(script.Parent:WaitForChild("MenuState"))
local SceneBuilder = require(script.Parent:WaitForChild("SceneBuilder"))
local SettingsPanel = require(script.Parent:WaitForChild("SettingsPanel"))
local CreditsPanel = require(script.Parent:WaitForChild("CreditsPanel"))
local UiEmbers = require(script.Parent:WaitForChild("UiEmbers"))

local MenuController = {}

local player = Players.LocalPlayer
local FONT = Font.fromEnum(Enum.Font.Creepster)
local started = false

local function newGui(name: string, order: number, safeInsets: boolean): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = order
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- full-bleed backdrop uses no insets; the interactive layer stays inside the device safe area
	pcall(function()
		gui.ScreenInsets = if safeInsets then Enum.ScreenInsets.DeviceSafeInsets else Enum.ScreenInsets.None
	end)
	return gui
end

local function fullFrame(parent: Instance, name: string, zindex: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = zindex
	f.Parent = parent
	return f
end

local function addVignette(parent: Instance)
	local function shade(name: string, size: UDim2, position: UDim2, anchor: Vector2, rotation: number, from: number)
		local f = Instance.new("Frame")
		f.Name = name
		f.AnchorPoint = anchor
		f.Size = size
		f.Position = position
		f.BackgroundColor3 = Color3.fromRGB(4, 2, 2)
		f.BorderSizePixel = 0
		f.ZIndex = 1
		f.Parent = parent
		local g = Instance.new("UIGradient")
		g.Rotation = rotation
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = f
	end
	shade("VignetteLeft", UDim2.fromScale(0.6, 1), UDim2.fromScale(0, 0), Vector2.zero, 0, 0.1)
	-- bottom: rotation 270 runs the gradient bottom-to-top, so the dark end sits on the bottom edge
	shade("VignetteBottom", UDim2.fromScale(1, 0.55), UDim2.fromScale(0, 1), Vector2.new(0, 1), 270, 0.1)
end

function MenuController.start()
	if started then
		return
	end
	started = true
	player:SetAttribute("MenuOpen", true) -- HUD hook (HudConfig.MENU_ATTRIBUTE): HUD stays hidden while true

	local camera = Workspace.CurrentCamera :: Camera
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	local rng = Random.new()
	local connections: { RBXScriptConnection } = {}
	local leaving = false

	---------------------------------------------------------------- freeze the character and take the camera
	local function setControls(enabled: boolean)
		pcall(function()
			local scripts = player:WaitForChild("PlayerScripts", 5)
			local module = scripts and scripts:WaitForChild("PlayerModule", 5)
			if module then
				local controls = (require(module :: ModuleScript) :: any):GetControls()
				if enabled then
					controls:Enable()
				else
					controls:Disable()
				end
			end
		end)
	end
	local function setAnchored(character: Model?, on: boolean)
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			hrp.Anchored = on
		end
	end
	setControls(false)
	setAnchored(player.Character, true)
	table.insert(
		connections,
		player.CharacterAdded:Connect(function(character: Model)
			character:WaitForChild("HumanoidRootPart", 10)
			if not leaving then
				setAnchored(character, true)
			end
		end)
	)

	---------------------------------------------------------------- 3D backdrop
	local scene = SceneBuilder.build()

	---------------------------------------------------------------- GUIs
	local backdrop = newGui("MainMenuBackdrop", 100, false)
	local backdropRoot = fullFrame(backdrop, "Root", 1)
	addVignette(backdropRoot)

	local grainLayer = fullFrame(backdropRoot, "Grain", 2)
	local specks: { Frame } = {}
	for i = 1, MenuConfig.GRAIN_COUNT do
		local f = Instance.new("Frame")
		f.Name = "Speck"
		f.Size = UDim2.fromOffset(2, 2) -- thin detail
		f.BackgroundColor3 = Color3.fromRGB(230, 220, 210)
		f.BackgroundTransparency = 0.9
		f.BorderSizePixel = 0
		f.ZIndex = 2
		f.Parent = grainLayer
		specks[i] = f
	end
	local scratches: { Frame } = {}
	for i = 1, MenuConfig.SCRATCH_COUNT do
		local f = Instance.new("Frame")
		f.Name = "Scratch"
		f.Size = UDim2.new(0, 1, 0.4, 0)
		f.BackgroundColor3 = Color3.fromRGB(230, 220, 210)
		f.BackgroundTransparency = 0.88
		f.BorderSizePixel = 0
		f.ZIndex = 3
		f.Parent = grainLayer
		scratches[i] = f
	end

	local content = newGui("MainMenu", 101, true)
	local scaled = Instance.new("Frame") -- UI size setting scales this; counter-sized so it still fills the screen
	scaled.Name = "Scaled"
	scaled.AnchorPoint = Vector2.new(0.5, 0.5)
	scaled.Position = UDim2.fromScale(0.5, 0.5)
	scaled.Size = UDim2.fromScale(1, 1)
	scaled.BackgroundTransparency = 1
	scaled.ZIndex = 1
	scaled.Parent = content
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = scaled

	local emberLayer = fullFrame(scaled, "EmberLayer", 5)

	-- title: gradient text, glow copy behind it, sparks falling off it
	local function titleLabel(name: string, zindex: number): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(0.5, 0.17)
		l.Size = UDim2.fromScale(0.6, 0.17)
		l.BackgroundTransparency = 1
		l.FontFace = FONT
		l.Text = MenuConfig.TITLE_TEXT
		l.TextScaled = true
		l.ZIndex = zindex
		l.Parent = scaled
		return l
	end
	local glow = titleLabel("TitleGlow", 6)
	glow.TextColor3 = Color3.fromRGB(200, 35, 10)
	glow.TextTransparency = 0.5
	local glowStroke = Instance.new("UIStroke")
	glowStroke.Color = Color3.fromRGB(255, 80, 20)
	glowStroke.Thickness = 9
	glowStroke.Transparency = 0.65
	glowStroke.Parent = glow
	local title = titleLabel("Title", 7)
	title.TextColor3 = Color3.new(1, 1, 1)
	local titleStroke = Instance.new("UIStroke")
	titleStroke.Color = Color3.fromRGB(25, 4, 2)
	titleStroke.Thickness = 3
	titleStroke.Parent = title
	local hot = Instance.new("UIGradient")
	hot.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 12, 10)),
		ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 100, 20)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 235, 160)),
		ColorSequenceKeypoint.new(0.7, Color3.fromRGB(255, 100, 20)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 12, 10)),
	})
	hot.Offset = Vector2.new(-1, 0)
	hot.Parent = title

	local loopTweens: { Tween } = {
		TweenService:Create(
			hot,
			TweenInfo.new(3.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Offset = Vector2.new(1, 0) }
		),
		TweenService:Create(
			glowStroke,
			TweenInfo.new(1.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Transparency = 0.9 }
		),
	}
	for _, t in loopTweens do
		t:Play()
	end

	-- version label
	local version = Instance.new("TextLabel")
	version.Name = "Version"
	version.AnchorPoint = Vector2.new(1, 1)
	version.Position = UDim2.fromScale(0.99, 0.98)
	version.Size = UDim2.fromScale(0.07, 0.04)
	version.BackgroundTransparency = 1
	version.FontFace = FONT
	version.Text = MenuConfig.VERSION_TEXT
	version.TextScaled = true
	version.TextColor3 = MenuConfig.COLOR_ASH
	version.TextTransparency = 0.35
	version.TextXAlignment = Enum.TextXAlignment.Right
	version.ZIndex = 8
	version.Parent = scaled
	local vLimit = Instance.new("UITextSizeConstraint")
	vLimit.MinTextSize = 12
	vLimit.MaxTextSize = 24
	vLimit.Parent = version

	local sounds = MenuSounds.new(content)
	local embers = UiEmbers.new(emberLayer, MenuState.effectDensity)
	local deps: ButtonFx.Deps = { play = sounds.play, burst = embers.burst, container = emberLayer }

	-- buttons (bigger on touch-only devices)
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local m = if touchOnly then MenuConfig.TOUCH_BUTTON_MULTIPLIER else 1
	local playSize = MenuConfig.PLAY_SIZE * m
	local settingsSize = MenuConfig.SETTINGS_SIZE * m
	local playButton = ButtonFx.create(scaled, "PLAY", UDim2.fromScale(playSize.X, playSize.Y), 1, deps)
	playButton.AnchorPoint = Vector2.new(0.5, 0.5)
	playButton.Position = UDim2.fromScale(0.5, 0.52)
	local settingsButton = ButtonFx.create(scaled, "SETTINGS", UDim2.fromScale(settingsSize.X, settingsSize.Y), 2, deps)
	settingsButton.AnchorPoint = Vector2.new(0.5, 0.5)
	settingsButton.Position = UDim2.fromScale(0.5, 0.52 + playSize.Y / 2 + 0.03 + settingsSize.Y / 2)
	-- next-steps #17: credits (CC BY licences) under SETTINGS, same size
	local creditsButton = ButtonFx.create(scaled, "CREDITS", UDim2.fromScale(settingsSize.X, settingsSize.Y), 3, deps)
	creditsButton.AnchorPoint = Vector2.new(0.5, 0.5)
	creditsButton.Position =
		UDim2.fromScale(0.5, 0.52 + playSize.Y / 2 + 0.03 + settingsSize.Y + 0.02 + settingsSize.Y / 2)

	---------------------------------------------------------------- settings panel
	local panel: SettingsPanel.Panel
	local function closeSettings()
		panel.close()
		playButton.Selectable = true
		settingsButton.Selectable = true
		creditsButton.Selectable = true
		if UserInputService.GamepadEnabled and not leaving then
			GuiService.SelectedObject = settingsButton
		end
	end
	panel = SettingsPanel.new(scaled, deps, closeSettings)
	settingsButton.Activated:Connect(function()
		if leaving then
			return
		end
		playButton.Selectable = false
		settingsButton.Selectable = false
		creditsButton.Selectable = false
		panel.open()
	end)

	local credits: CreditsPanel.Panel
	local function closeCredits()
		credits.close()
		playButton.Selectable = true
		settingsButton.Selectable = true
		creditsButton.Selectable = true
		if UserInputService.GamepadEnabled and not leaving then
			GuiService.SelectedObject = creditsButton
		end
	end
	credits = CreditsPanel.new(scaled, deps, closeCredits)
	creditsButton.Activated:Connect(function()
		if leaving or panel.isOpen() then
			return
		end
		playButton.Selectable = false
		settingsButton.Selectable = false
		creditsButton.Selectable = false
		credits.open()
	end)

	---------------------------------------------------------------- live settings
	local function applySettings()
		local s = MenuState.get()
		local scale = MenuSettings.uiScale(s.uiSize)
		uiScale.Scale = scale
		scaled.Size = UDim2.fromScale(1 / scale, 1 / scale)
		scene.setDensity(MenuState.effectDensity())
		sounds.refreshVolume()
		local shown = math.floor(#specks * MenuState.effectDensity() + 0.5)
		for i, f in specks do
			f.Visible = i <= shown
		end
	end
	local settingsConn = MenuState.changed.connect(applySettings)
	applySettings()

	---------------------------------------------------------------- per-frame update
	local startClock = os.clock()
	local grainTimer = 0
	local function reshuffleGrain()
		for _, f in specks do
			if f.Visible then
				f.Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber())
			end
		end
		for _, f in scratches do
			f.Visible = rng:NextNumber() < 0.5 * MenuState.effectDensity() + 0.1
			f.Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber() * 0.6)
		end
	end
	table.insert(
		connections,
		RunService.RenderStepped:Connect(function(dt: number)
			scene.update(dt, os.clock() - startClock)
			embers.step(dt)
			grainTimer += dt
			if grainTimer >= MenuConfig.GRAIN_INTERVAL then
				grainTimer = 0
				reshuffleGrain()
			end
		end)
	)

	---------------------------------------------------------------- teardown
	local function teardown()
		for _, c in connections do
			c:Disconnect()
		end
		connections = {}
		settingsConn.disconnect()
		for _, t in loopTweens do
			t:Cancel()
		end
		GuiService.SelectedObject = nil
		embers.destroy()
		panel.destroy()
		credits.destroy()
		sounds.destroy()
		scene.destroy() -- restores Lighting, Atmosphere, FOV and the previous camera type
		content:Destroy()
		backdrop:Destroy()

		-- hand the camera back to the character
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
		camera.CameraType = Enum.CameraType.Custom
		setAnchored(character, false)
		setControls(true)
		player:SetAttribute("MenuOpen", false) -- HUD appears (under the fading fire sweep)
	end

	---------------------------------------------------------------- PLAY: fire sweep, then tear down
	local function onPlay()
		if leaving then
			return
		end
		leaving = true
		GuiService.SelectedObject = nil
		playButton.Selectable = false
		settingsButton.Selectable = false
		creditsButton.Selectable = false
		sounds.play("sweep")

		local overlay = newGui("MainMenuTransition", 110, false)
		local sweep = Instance.new("Frame")
		sweep.Name = "FireSweep"
		sweep.AnchorPoint = Vector2.new(1, 0)
		sweep.Position = UDim2.fromScale(0, 0)
		sweep.Size = UDim2.fromScale(2, 1)
		sweep.BackgroundColor3 = Color3.new(1, 1, 1)
		sweep.BorderSizePixel = 0
		sweep.ZIndex = 50
		sweep.Parent = overlay
		local g = Instance.new("UIGradient")
		-- body is charred black; the leading (right) edge is a hot fire front
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(6, 3, 3)),
			ColorSequenceKeypoint.new(0.8, Color3.fromRGB(40, 8, 6)),
			ColorSequenceKeypoint.new(0.9, Color3.fromRGB(230, 70, 15)),
			ColorSequenceKeypoint.new(0.96, Color3.fromRGB(255, 200, 90)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 240, 190)),
		})
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.9, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = sweep
		overlay.Parent = playerGui

		local run = TweenService:Create(
			sweep,
			TweenInfo.new(MenuConfig.SWEEP_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.fromScale(1.3, 0) } -- right edge passes the screen edge: fully covered
		)
		run.Completed:Once(function()
			teardown()
			local fade = TweenService:Create(
				sweep,
				TweenInfo.new(MenuConfig.FADE_OUT_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ BackgroundTransparency = 1 }
			)
			fade.Completed:Once(function()
				overlay:Destroy()
			end)
			fade:Play()
		end)
		run:Play()
	end
	playButton.Activated:Connect(onPlay)

	backdrop.Parent = playerGui
	content.Parent = playerGui
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = playButton
	end
end

return MenuController
