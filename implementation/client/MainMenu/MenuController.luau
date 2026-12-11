--!strict
-- MenuController: owns the main menu lifecycle (client only, no server involvement).
--   start()   builds the 3D backdrop, GUIs and effects; freezes the character; takes the camera.
--   PLAY      fire-sweep transition, then everything is destroyed and the camera returns to the character.
-- Freeze approach: while the menu shows, PlayerModule controls are disabled and the character's
-- HumanoidRootPart is anchored (the camera sits 20000 studs away so the character is never seen).
-- Both are undone in teardown(). Anchoring a locally owned character replicates, so it is safe on the server too.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local MenuSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MenuSettings"))
local DifficultyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DifficultyConfig"))
local DeathmatchConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DeathmatchConfig")) -- D-103
local ButtonFx = require(script.Parent:WaitForChild("ButtonFx"))
local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))
local UiGlow = require(script.Parent:WaitForChild("UiGlow"))
local MenuSounds = require(script.Parent:WaitForChild("MenuSounds"))
local MenuState = require(script.Parent:WaitForChild("MenuState"))
local SceneBuilder = require(script.Parent:WaitForChild("SceneBuilder"))
local SettingsPanel = require(script.Parent:WaitForChild("SettingsPanel"))
local CreditsPanel = require(script.Parent:WaitForChild("CreditsPanel"))
local CamoPanel = require(script.Parent:WaitForChild("CamoPanel")) -- D-105
local ProfilePanel = require(script.Parent:WaitForChild("ProfilePanel")) -- D-109
local LockerPanel = require(script.Parent:WaitForChild("LockerPanel")) -- D-118
local StoryConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StoryConfig")) -- D-107
local CardPanel = require(script.Parent:WaitForChild("CardPanel"))
local GumConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GumConfig"))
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
	-- D-119: your party (or this server's players) on pads in front of the camera, with auras, main guns, plaques
	local lineupMod = script.Parent.Parent:FindFirstChild("Cosmetics")
	local lineup = if lineupMod
		then (require(lineupMod:WaitForChild("HomeLineup")) :: any).start(MenuConfig.SCENE_ORIGIN)
		else nil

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

	-- D-116: dark shade behind the left button column, and soft glows (fire, title, column, a violet haze)
	local shade = Instance.new("Frame")
	shade.Name = "ColumnShade"
	shade.Size = UDim2.fromScale(0.42, 1)
	shade.BackgroundColor3 = Color3.fromRGB(8, 3, 3)
	shade.BorderSizePixel = 0
	shade.ZIndex = 2
	shade.Parent = scaled
	local shadeFade = Instance.new("UIGradient")
	shadeFade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.65, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	shadeFade.Parent = shade
	UiGlow.add(
		scaled,
		UDim2.fromScale(0.72, 0.95),
		UDim2.fromScale(0.55, 0.7),
		Color3.fromRGB(255, 110, 30),
		0.55,
		3,
		true
	)
	UiGlow.add(
		scaled,
		UDim2.fromScale(0.25, 0.13),
		UDim2.fromScale(0.5, 0.36),
		Color3.fromRGB(220, 20, 10),
		0.5,
		3,
		true
	)
	UiGlow.add(scaled, UDim2.fromScale(0.17, 0.4), UDim2.fromScale(0.3, 0.2), Color3.fromRGB(255, 90, 30), 0.4, 3)
	UiGlow.add(scaled, UDim2.fromScale(0.68, 0.3), UDim2.fromScale(0.3, 0.42), Color3.fromRGB(120, 30, 140), 0.3, 3)

	-- title: gradient text, glow copy behind it, sparks falling off it
	local function titleLabel(name: string, zindex: number): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		-- D-116: title top-left, over the button column
		l.AnchorPoint = Vector2.new(0, 0.5)
		l.Position = UDim2.fromScale(0.035, 0.15)
		l.Size = UDim2.fromScale(0.5, 0.15)
		l.BackgroundTransparency = 1
		l.FontFace = FONT
		l.Text = MenuConfig.TITLE_TEXT
		l.TextScaled = true
		l.TextXAlignment = Enum.TextXAlignment.Left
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
	-- D-116: one column on the left: PLAY, LOADOUT, GUNSMITH, PROFILE, SETTINGS, CREDITS
	local COLUMN_X = 0.045
	local PLAY_Y = if touchOnly then 0.3 else 0.35 -- D-118: room for the 7th button (LOCKER)
	settingsSize = Vector2.new(settingsSize.X, settingsSize.Y * 0.8)
	playButton:SetAttribute("Primary", true)
	playButton.AnchorPoint = Vector2.new(0, 0.5)
	playButton.Position = UDim2.fromScale(COLUMN_X, PLAY_Y)
	local function rowY(i: number): number
		return PLAY_Y + playSize.Y / 2 + 0.02 + (i - 1) * (settingsSize.Y + 0.012) + settingsSize.Y / 2
	end
	-- 2026-12-04: LOADOUT (hexball pack) under PLAY
	local loadoutButton = ButtonFx.create(scaled, "LOADOUT", UDim2.fromScale(settingsSize.X, settingsSize.Y), 2, deps)
	loadoutButton.AnchorPoint = Vector2.new(0, 0.5)
	loadoutButton.Position = UDim2.fromScale(COLUMN_X, rowY(1))
	local settingsButton = ButtonFx.create(scaled, "SETTINGS", UDim2.fromScale(settingsSize.X, settingsSize.Y), 3, deps)
	settingsButton.AnchorPoint = Vector2.new(0, 0.5)
	settingsButton.Position = UDim2.fromScale(COLUMN_X, rowY(5))
	-- next-steps #17: credits (CC BY licences) under SETTINGS, same size
	local creditsButton = ButtonFx.create(scaled, "CREDITS", UDim2.fromScale(settingsSize.X, settingsSize.Y), 4, deps)
	creditsButton.AnchorPoint = Vector2.new(0, 0.5)
	creditsButton.Position = UDim2.fromScale(COLUMN_X, rowY(6))
	-- gap step 19 (2026-12-05): invite friends (Roblox invite prompt), top-right corner
	local inviteButton =
		ButtonFx.create(scaled, "INVITE", UDim2.fromScale(settingsSize.X * 0.75, settingsSize.Y * 0.75), 5, deps)
	inviteButton.AnchorPoint = Vector2.new(1, 0)
	inviteButton.Position = UDim2.fromScale(0.98, 0.03)
	inviteButton.Activated:Connect(function()
		if not leaving then
			local hud = script.Parent.Parent:FindFirstChild("Hud")
			local mod = hud and hud:FindFirstChild("TeamHud")
			if mod and mod:IsA("ModuleScript") then
				(require(mod) :: any).invite()
			end
		end
	end)
	-- D-140: ACHIEVEMENTS, under INVITE
	local achButton =
		ButtonFx.create(scaled, "ACHIEVEMENTS", UDim2.fromScale(settingsSize.X * 0.75, settingsSize.Y * 0.75), 9, deps)
	achButton.AnchorPoint = Vector2.new(1, 0)
	achButton.Position = UDim2.fromScale(0.98, 0.04 + settingsSize.Y * 0.75)
	-- D-105 camos (D-116: named GUNSMITH, in the left column)
	local camosButton = ButtonFx.create(scaled, "GUNSMITH", UDim2.fromScale(settingsSize.X, settingsSize.Y), 6, deps)
	camosButton.AnchorPoint = Vector2.new(0, 0.5)
	camosButton.Position = UDim2.fromScale(COLUMN_X, rowY(2))
	-- D-109: PROFILE (card + banners)
	local profileButton = ButtonFx.create(scaled, "PROFILE", UDim2.fromScale(settingsSize.X, settingsSize.Y), 7, deps)
	profileButton.AnchorPoint = Vector2.new(0, 0.5)
	profileButton.Position = UDim2.fromScale(COLUMN_X, rowY(3))
	-- D-118: LOCKER (auras, blades, titles, kill FX, emblems) under PROFILE
	local lockerButton = ButtonFx.create(scaled, "LOCKER", UDim2.fromScale(settingsSize.X, settingsSize.Y), 8, deps)
	lockerButton.AnchorPoint = Vector2.new(0, 0.5)
	lockerButton.Position = UDim2.fromScale(COLUMN_X, rowY(4))
	local mainButtons = {
		playButton,
		loadoutButton,
		settingsButton,
		creditsButton,
		inviteButton,
		camosButton,
		profileButton,
		lockerButton,
		achButton,
	}
	-- gap step 20 (2026-12-05): saved records + highest-round top 10 on the left
	local records = require(script.Parent:WaitForChild("RecordsPanel")).new(scaled)
	local function setMainSelectable(on: boolean)
		for _, b in mainButtons do
			b.Selectable = on
			b.Visible = on -- owner bug 2026-12-06: the main buttons showed over the open panel and the gun preview
		end
		records.Visible = on -- hidden while a panel (settings, credits, loadout) is open
	end

	---------------------------------------------------------------- settings panel
	local panel: SettingsPanel.Panel
	local function closeSettings()
		panel.close()
		setMainSelectable(true)
		if UserInputService.GamepadEnabled and not leaving then
			GuiService.SelectedObject = settingsButton
		end
	end
	panel = SettingsPanel.new(scaled, deps, closeSettings)
	settingsButton.Activated:Connect(function()
		if leaving then
			return
		end
		setMainSelectable(false)
		panel.open()
	end)

	local credits: CreditsPanel.Panel
	local function closeCredits()
		credits.close()
		setMainSelectable(true)
		if UserInputService.GamepadEnabled and not leaving then
			GuiService.SelectedObject = creditsButton
		end
	end
	credits = CreditsPanel.new(scaled, deps, closeCredits)
	creditsButton.Activated:Connect(function()
		if leaving or panel.isOpen() then
			return
		end
		setMainSelectable(false)
		credits.open()
	end)

	local camos: CamoPanel.Panel
	local function closeCamos()
		camos.close()
		setMainSelectable(true)
		if UserInputService.GamepadEnabled and not leaving then
			GuiService.SelectedObject = camosButton
		end
	end
	-- D-119 / D-121: the left shade, vignettes and menu title would cover a 3D preview (LOCKER, GUNSMITH): hidden
	-- while one is shown
	local previewHidden = false
	local function hidePreviewChrome(hide: boolean)
		if hide ~= previewHidden then
			previewHidden = hide
			shade.Visible = not hide
			glow.Visible = not hide
			title.Visible = not hide
			for _, name in { "VignetteLeft", "VignetteBottom" } do
				local v = backdropRoot:FindFirstChild(name)
				if v and v:IsA("GuiObject") then
					v.Visible = not hide
				end
			end
		end
	end
	camos = CamoPanel.new(scaled, deps, closeCamos, function(cf: CFrame?)
		scene.setCameraOverride(cf) -- D-108 the gunsmith view
		hidePreviewChrome(cf ~= nil) -- D-121: the gun stands in the open scene under the slot cards
	end)
	camosButton.Activated:Connect(function()
		if leaving or panel.isOpen() or credits.isOpen() then
			return
		end
		setMainSelectable(false)
		camos.open()
	end)

	local profile: ProfilePanel.Panel
	local locker: LockerPanel.Panel
	local function closeProfile()
		profile.close()
		setMainSelectable(true)
		if UserInputService.GamepadEnabled and not leaving then
			GuiService.SelectedObject = profileButton
		end
	end
	profile = ProfilePanel.new(scaled, deps, closeProfile)
	profileButton.Activated:Connect(function()
		if leaving or panel.isOpen() or credits.isOpen() or camos.isOpen() or profile.isOpen() or locker.isOpen() then
			return
		end
		setMainSelectable(false)
		profile.open()
	end)
	-- D-134: a click on a plaque in the line-up opens that player's card (HomeLineup sets ViewProfile)
	player:GetAttributeChangedSignal("ViewProfile"):Connect(function()
		local uid = player:GetAttribute("ViewProfile")
		local target = if type(uid) == "number" then Players:GetPlayerByUserId(uid) else nil
		player:SetAttribute("ViewProfile", nil)
		if target == nil or leaving or not playButton.Selectable then
			return
		end
		if panel.isOpen() or credits.isOpen() or camos.isOpen() or profile.isOpen() or locker.isOpen() then
			return
		end
		setMainSelectable(false)
		profile.open(target)
	end)
	local function closeLocker()
		locker.close()
		setMainSelectable(true)
		if UserInputService.GamepadEnabled and not leaving then
			GuiService.SelectedObject = lockerButton
		end
	end
	locker = LockerPanel.new(scaled, deps, closeLocker, function(cf: CFrame?)
		scene.setCameraOverride(cf) -- D-119 the LOCKER 3D preview
		hidePreviewChrome(cf ~= nil)
	end)
	lockerButton.Activated:Connect(function()
		if leaving or panel.isOpen() or credits.isOpen() or camos.isOpen() or profile.isOpen() or locker.isOpen() then
			return
		end
		setMainSelectable(false)
		locker.open()
	end)
	-- D-140
	local achievements: any
	achievements = require(script.Parent:WaitForChild("AchievementPanel")).new(scaled, deps, function()
		achievements.close()
		setMainSelectable(true)
		if UserInputService.GamepadEnabled and not leaving then
			GuiService.SelectedObject = achButton
		end
	end)
	achButton.Activated:Connect(function()
		if leaving or panel.isOpen() or credits.isOpen() or camos.isOpen() or profile.isOpen() or locker.isOpen() then
			return
		end
		setMainSelectable(false)
		achievements.open()
	end)

	---------------------------------------------------------------- 2026-12-04 LOADOUT: pick your hexball pack
	local pack: { string } = table.clone(GumConfig.DEFAULT_PACK) :: { string }
	local function sendPack()
		task.spawn(function()
			local folder = ReplicatedStorage:WaitForChild(GumConfig.REMOTES_FOLDER, 300)
			local remote = folder and folder:WaitForChild(GumConfig.SET_PACK_REMOTE, 10)
			if remote and remote:IsA("RemoteEvent") and #pack == GumConfig.PACK_SIZE then
				remote:FireServer(pack)
			end
		end)
	end
	local gumCards: { CardPanel.Card } = {}
	for _, g in GumConfig.GUMS do
		local tag = if g.kind == "rounds"
			then tostring(g.rounds) .. " ROUNDS"
			elseif g.kind == "until_used" then "ONE USE"
			else "INSTANT"
		table.insert(gumCards, {
			title = g.name,
			body = g.blurb,
			color = Color3.fromRGB(g.color[1], g.color[2], g.color[3]),
			tag = tag,
		})
	end
	local loadout: CardPanel.Panel
	local function refreshLoadout()
		for i, g in GumConfig.GUMS do
			loadout.setSelected(i, table.find(pack, g.id) ~= nil)
		end
		loadout.setSubtitle(
			string.format(
				"Pick %d hexballs (%d/%d). The machine gives you a random one from your pack.",
				GumConfig.PACK_SIZE,
				#pack,
				GumConfig.PACK_SIZE
			)
		)
	end
	local function closeLoadout()
		if #pack ~= GumConfig.PACK_SIZE then
			return -- a full pack is required before leaving
		end
		sendPack()
		loadout.close()
		setMainSelectable(true)
		if UserInputService.GamepadEnabled and not leaving then
			GuiService.SelectedObject = loadoutButton
		end
	end
	loadout = CardPanel.new(scaled, deps, "HEXBALL LOADOUT", gumCards, 4, function(i: number)
		local id = GumConfig.GUMS[i].id
		local at = table.find(pack, id)
		if at then
			table.remove(pack, at)
		elseif #pack < GumConfig.PACK_SIZE then
			table.insert(pack, id)
		end
		refreshLoadout()
	end, closeLoadout)
	refreshLoadout()
	loadoutButton.Activated:Connect(function()
		if leaving or panel.isOpen() or credits.isOpen() or camos.isOpen() or profile.isOpen() or locker.isOpen() then
			return
		end
		setMainSelectable(false)
		loadout.open()
	end)

	---------------------------------------------------------------- 2026-12-04 PLAY: choose a mode
	local modes: CardPanel.Panel
	local onPlay: () -> ()
	-- D-094: the difficulty goes to the server with the map choice
	local chosenDifficulty = DifficultyConfig.DEFAULT
	local difficultyPanel: CardPanel.Panel? = nil

	---------------------------------------------------------------- D-065 map step (all-maps place only)
	local function waitServerReady()
		while ReplicatedStorage:GetAttribute("ServerReady") ~= true do
			ReplicatedStorage:GetAttributeChangedSignal("ServerReady"):Wait()
		end
	end
	local mapsPanel: CardPanel.Panel? = nil
	local mapIds: { string } = {}
	local starting = false
	local function startWhenReady(text: string?)
		if starting then
			return
		end
		starting = true
		if mapsPanel and text then
			mapsPanel.setSubtitle(text)
		end
		task.spawn(function()
			local select = ReplicatedStorage:FindFirstChild("MapSelect")
			if select then -- D-134: the map vote's standings
				select:GetAttributeChangedSignal("Vote"):Connect(function()
					local vote = select:GetAttribute("Vote")
					if mapsPanel and type(vote) == "string" then
						mapsPanel.setSubtitle(vote)
					end
				end)
			end
			waitServerReady()
			if mapsPanel then
				mapsPanel.close()
			end
			onPlay()
		end)
	end
	local function openMaps()
		local select = ReplicatedStorage:FindFirstChild("MapSelect")
		if select == nil or select:GetAttribute("Pending") ~= true then
			startWhenReady(nil) -- fixed-map place, or someone already picked the map for this server
			return
		end
		if mapsPanel == nil then
			local ok, list = pcall(HttpService.JSONDecode, HttpService, select:GetAttribute("Maps") :: any)
			local cards: { CardPanel.Card } = {}
			local palette = {
				Color3.fromRGB(150, 30, 30),
				Color3.fromRGB(70, 150, 90),
				Color3.fromRGB(120, 70, 170),
				Color3.fromRGB(200, 140, 40),
			}
			if ok and type(list) == "table" then
				for i, info in list do
					if type(info) == "table" and type(info.id) == "string" and info.mode ~= "Deathmatch" then
						table.insert(mapIds, info.id)
						table.insert(cards, {
							title = tostring(info.name),
							body = tostring(info.blurb or ""),
							color = palette[(i - 1) % #palette + 1],
						})
					end
				end
			end
			if #cards == 0 then
				startWhenReady(nil)
				return
			end
			local remote = select:FindFirstChild("Choose")
			mapsPanel = CardPanel.new(scaled, deps, "CHOOSE THE MAP", cards, math.min(#cards, 3), function(i: number)
				if starting then
					return
				end
				if remote and remote:IsA("RemoteEvent") then
					remote:FireServer(mapIds[i], chosenDifficulty)
				end
				startWhenReady("Loading " .. cards[i].title .. "...")
			end, function()
				if starting then
					return
				end
				(mapsPanel :: CardPanel.Panel).close()
				setMainSelectable(true)
			end)
		end
		local panelNow = mapsPanel :: CardPanel.Panel
		panelNow.setSubtitle("You are the first one here: pick where tonight happens.")
		panelNow.open()
		-- someone else picked first: follow them in
		select:GetAttributeChangedSignal("Pending"):Connect(function()
			if select:GetAttribute("Pending") == false and not starting then
				startWhenReady("Another player picked the map. Loading...")
			end
		end)
	end
	-- D-103 Versus: pick the rules, then the PvP map loads (the first map whose mode is Deathmatch).
	local rulesPanel: CardPanel.Panel? = nil
	local versusMaps: CardPanel.Panel? = nil
	local function openVersus()
		player:SetAttribute("ChosenMode", "versus")
		local select = ReplicatedStorage:FindFirstChild("MapSelect")
		if select == nil or select:GetAttribute("Pending") ~= true then
			startWhenReady(nil) -- this server already plays a map: join it
			return
		end
		local ok, list = pcall(HttpService.JSONDecode, HttpService, select:GetAttribute("Maps") :: any)
		local pvpMaps: { any } = {}
		if ok and type(list) == "table" then
			for _, info in list do
				if type(info) == "table" and info.mode == "Deathmatch" and type(info.id) == "string" then
					table.insert(pvpMaps, info)
				end
			end
		end
		if #pvpMaps == 0 then
			modes.open()
			return
		end
		if rulesPanel == nil then
			local colors = { Color3.fromRGB(190, 30, 30), Color3.fromRGB(90, 150, 200), Color3.fromRGB(200, 140, 40) }
			local cards: { CardPanel.Card } = {}
			for k, r in DeathmatchConfig.RULES do
				table.insert(cards, { title = r.name, body = r.blurb, color = colors[k] or colors[1] })
			end
			local remote = select:FindFirstChild("Choose")
			rulesPanel = CardPanel.new(scaled, deps, "WHICH RULES?", cards, #cards, function(k: number)
				if starting then
					return
				end
				-- D-135: then which PvP map
				local rp = rulesPanel :: CardPanel.Panel
				rp.close()
				local mapCards: { CardPanel.Card } = {}
				local tints =
					{ Color3.fromRGB(190, 90, 40), Color3.fromRGB(220, 110, 30), Color3.fromRGB(80, 140, 150) }
				for n, pvpMap in pvpMaps do
					table.insert(mapCards, {
						title = string.gsub(pvpMap.name, " %(PvP%)", ""),
						body = string.gsub(pvpMap.blurb, "^Versus: ", ""),
						color = tints[n] or tints[1],
					})
				end
				if versusMaps then
					versusMaps.destroy()
				end
				versusMaps = CardPanel.new(scaled, deps, "WHERE?", mapCards, #mapCards, function(n: number)
					if starting or pvpMaps[n] == nil then
						return
					end
					if remote and remote:IsA("RemoteEvent") then
						remote:FireServer(pvpMaps[n].id, DeathmatchConfig.RULES[k].id)
					end
					startWhenReady("Loading...")
				end, function()
					if not starting then
						(versusMaps :: CardPanel.Panel).close()
						rp.open()
					end
				end)
				versusMaps.open()
			end, function()
				if starting then
					return
				end
				local rp = rulesPanel :: CardPanel.Panel
				rp.close()
				modes.open()
			end)
			rulesPanel.setSubtitle("Everyone on this server plays these rules.")
		end
		(rulesPanel :: CardPanel.Panel).open()
	end
	local storyPick = false -- D-107: the difficulty cards lead to the STORY chapter instead of the map list
	local storyFresh = false -- D-140: start the chapter over instead of continuing
	local storyChapter = 1 -- D-126: which chapter card was picked
	local openDifficulty: () -> ()
	local openStory: () -> ()
	local function closeModes()
		modes.close()
		setMainSelectable(true)
		if UserInputService.GamepadEnabled and not leaving then
			GuiService.SelectedObject = playButton
		end
	end
	modes = CardPanel.new(
		scaled,
		deps,
		"CHOOSE YOUR NIGHTMARE",
		{
			{
				title = "Solo Zombies",
				body = "You alone against the horde. Survive as many rounds as you can.",
				color = Color3.fromRGB(200, 40, 30),
			},
			{
				title = "Co-op Zombies",
				body = "Up to 4 players on this server. Revive each other, share the doors.",
				color = Color3.fromRGB(230, 140, 30),
			},
			{
				title = "Versus",
				body = "Player against player. Free-for-all, Team Deathmatch or Gun Game.",
				color = Color3.fromRGB(120, 60, 160),
			},
			{
				title = "Story",
				body = "Four chapters. Your squad, your choices, and the thing that rings the bell.",
				color = Color3.fromRGB(150, 10, 10),
			},
		},
		4,
		function(i: number)
			if i == 3 then
				modes.close()
				openVersus() -- D-103
				return
			end
			if i == 4 then
				modes.close()
				openStory() -- D-107
				return
			end
			storyPick = false
			player:SetAttribute("ChosenMode", if i == 1 then "solo" else "coop")
			modes.close()
			local select = ReplicatedStorage:FindFirstChild("MapSelect")
			if select == nil or select:GetAttribute("Pending") ~= true then
				openMaps() -- the map (and so the difficulty) is already set on this server
				return
			end
			openDifficulty()
		end,
		closeModes
	)
	-- the difficulty cards (zombie modes and STORY); afterwards the map list, or for STORY the chapter's map loads
	openDifficulty = function()
		if difficultyPanel == nil then
			local colors = {
				Color3.fromRGB(70, 150, 90),
				Color3.fromRGB(200, 140, 40),
				Color3.fromRGB(190, 30, 30),
				Color3.fromRGB(120, 70, 190),
			}
			local cards: { CardPanel.Card } = {}
			for k, preset in DifficultyConfig.PRESETS do
				table.insert(cards, { title = preset.name, body = preset.blurb, color = colors[k] or colors[2] })
			end
			difficultyPanel = CardPanel.new(scaled, deps, "HOW HARD?", cards, #cards, function(k: number)
				chosenDifficulty = DifficultyConfig.PRESETS[k].id
				local dp = difficultyPanel :: CardPanel.Panel
				if storyPick then
					-- D-107: the chapter's map in STORY mode
					if starting then
						return
					end
					local select = ReplicatedStorage:FindFirstChild("MapSelect")
					local remote = select and select:FindFirstChild("Choose")
					local chapter = StoryConfig.CHAPTERS[storyChapter] or StoryConfig.CHAPTERS[1]
					if remote and remote:IsA("RemoteEvent") then
						remote:FireServer(
							StoryConfig.logic.mapKey(chapter.number, storyFresh),
							chosenDifficulty,
							StoryConfig.MODE_ID
						)
					end
					startWhenReady(string.format("Chapter %d: %s...", chapter.number, chapter.name))
					return
				end
				dp.close()
				openMaps()
			end, function()
				(difficultyPanel :: CardPanel.Panel).close()
				modes.open()
			end)
			difficultyPanel.setSubtitle("Everyone on this server plays it. Normal is the game as designed.")
		end
		(difficultyPanel :: CardPanel.Panel).open()
	end

	-- D-107 STORY: chapter cards, then the difficulty
	local storyPanel: CardPanel.Panel? = nil
	local storyProgress = ""
	local STORY_HINT = "Follow the texts on your phone (M). Progress saves at every checkpoint, for the whole squad."
	local function inviteFriends()
		local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if ok and can then
			local options = Instance.new("ExperienceInviteOptions")
			options.PromptMessage = "Play the Stains of Blood story with me"
			pcall(SocialService.PromptGameInvite, SocialService, player, options)
		elseif storyPanel then
			storyPanel.setSubtitle("Invites are not available here.")
		end
	end
	openStory = function()
		player:SetAttribute("ChosenMode", "story")
		local select = ReplicatedStorage:FindFirstChild("MapSelect")
		if select == nil or select:GetAttribute("Pending") ~= true then
			startWhenReady(nil) -- this server already plays a map: join it
			return
		end
		-- D-139: chapters open one after another; built again when the saved progress arrives or changes
		local done = StoryConfig.logic.doneFor(player)
		local progress = ""
		for n in StoryConfig.CHAPTERS do
			progress ..= if StoryConfig.logic.unlocked(n, done) then "1" else "0"
			progress ..= ":" .. tostring(player:GetAttribute("Life_Save" .. n)) .. ";"
		end
		if storyPanel and storyProgress ~= progress then
			(storyPanel :: CardPanel.Panel).destroy()
			storyPanel = nil
			storyFresh = false
		end
		storyProgress = progress
		if storyPanel == nil then
			local cards: { CardPanel.Card } = {}
			local chapterColors = {
				Color3.fromRGB(170, 20, 20),
				Color3.fromRGB(40, 150, 60),
				Color3.fromRGB(220, 90, 30),
				Color3.fromRGB(150, 180, 220),
			}
			for n, c in StoryConfig.CHAPTERS do
				local finished = player:GetAttribute("Life_Story" .. n)
				local open = StoryConfig.logic.unlocked(n, done)
				-- the owner may play any chapter (D-111), but still sees which ones are locked for players
				local before = player:GetAttribute("Life_Story" .. (n - 1))
				-- D-140: where the squad stopped last time
				local savedStep = StoryConfig.logic.unpackSave(c, player:GetAttribute("Life_Save" .. n))
				local saved = if open and savedStep then c.steps[savedStep] else nil
				local lockedForPlayers = n > 1 and not (type(before) == "number" and before >= 1)
				table.insert(cards, {
					title = string.format("Chapter %d: %s", n, c.name),
					body = if saved
						then "Saved at: " .. saved.title
						elseif open then c.blurb
						else string.format("Finish chapter %d to open this one.", n - 1),
					disabled = not open,
					tag = if not open
						then "LOCKED"
						elseif saved then "CONTINUE"
						elseif lockedForPlayers then "LOCKED (OWNER: OPEN)"
						elseif type(finished) == "number" and finished >= 1 then "COMPLETED"
						else nil,
					color = chapterColors[n] or Color3.fromRGB(120, 30, 30),
				})
			end
			table.insert(cards, {
				title = "Invite friends",
				body = "Up to 4 of you. Everyone keeps the progress.",
				color = Color3.fromRGB(60, 120, 220),
			})
			table.insert(cards, {
				title = "Start over",
				body = "On: the chapter begins again and its save is wiped.",
				color = Color3.fromRGB(110, 100, 100),
			})
			storyPanel = CardPanel.new(scaled, deps, "STORY", cards, 3, function(k: number)
				local inviteCard = #StoryConfig.CHAPTERS + 1
				if k == inviteCard then
					task.spawn(inviteFriends)
					return
				elseif k == inviteCard + 1 then
					storyFresh = not storyFresh
					local p = storyPanel :: CardPanel.Panel
					p.setSelected(k, storyFresh)
					p.setSubtitle(if storyFresh then "START OVER: the chapter you pick begins again." else STORY_HINT)
					return
				end
				if StoryConfig.CHAPTERS[k] == nil then
					return
				end
				storyChapter = k
				storyPick = true
				local sp = storyPanel :: CardPanel.Panel
				sp.close()
				openDifficulty()
			end, function()
				(storyPanel :: CardPanel.Panel).close()
				modes.open()
			end)
			storyPanel.setSubtitle(STORY_HINT)
		end
		(storyPanel :: CardPanel.Panel).open()
	end
	modes.setSubtitle("Pick a mode. Your hexball pack goes with you.")
	playButton.Activated:Connect(function()
		if
			leaving
			or panel.isOpen()
			or credits.isOpen()
			or loadout.isOpen()
			or camos.isOpen()
			or profile.isOpen()
			or locker.isOpen()
			or achievements.isOpen()
		then
			return
		end
		-- D-117: in the Lobby place PLAY opens CREATE SERVER / JOIN A SERVER / QUICK PLAY; WALK IN LOBBY closes the menu
		if ReplicatedStorage:GetAttribute("GameMode") == "Lobby" then
			local lobby = script.Parent.Parent:FindFirstChild("Lobby")
			local mod = lobby and lobby:FindFirstChild("LobbyScreens")
			if mod and mod:IsA("ModuleScript") then
				(require(mod) :: any).open(function()
					onPlay()
				end)
				return
			end
		end
		setMainSelectable(false)
		modes.open()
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
		camos.destroy()
		locker.destroy()
		achievements.destroy()
		loadout.destroy()
		modes.destroy()
		if difficultyPanel then
			difficultyPanel.destroy()
		end
		if mapsPanel then
			mapsPanel.destroy()
		end
		if rulesPanel then
			rulesPanel.destroy()
		end
		sounds.destroy()
		if lineup then
			lineup.destroy()
		end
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
	onPlay = function()
		if leaving then
			return
		end
		leaving = true
		sendPack()
		GuiService.SelectedObject = nil
		setMainSelectable(false)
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

	backdrop.Parent = playerGui
	content.Parent = playerGui
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = playButton
	end
end

return MenuController
