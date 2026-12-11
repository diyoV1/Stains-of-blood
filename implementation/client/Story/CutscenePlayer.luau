--!strict
-- CutscenePlayer (client, D-128): shows the STORY cutscenes CutsceneService starts (ReplicatedStorage.Cutscene: Queue,
-- StartAt). Everyone runs the same timeline from the server clock, so a party watches together.
--   * Builds the scene's set (CutsceneSets) and actors (ActorRig) at the stage origin, flies the camera along the
--     shots, plays the acts (walk, pose, glow, show / hide, face), shows subtitles (speaker + line, narration in
--     italics), letterbox bars and the effects (fades, flashes, shakes, title cards, heartbeats, the bell, alarms).
--   * While it plays: the HUD and the weapon view are hidden, the lighting is the set's, the camera is ours.
--   * Hold SPACE / B (controller) or the SKIP button for 0.8 s to vote skip; the server skips on a majority.
-- Presentation only. The only thing sent is the skip vote.

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Cutscene = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CutsceneConfig"))
local ActorRig = require(script.Parent:WaitForChild("ActorRig"))
local CutsceneSound = require(script.Parent:WaitForChild("CutsceneSound")) -- D-140
local CutsceneSets = require(script.Parent:WaitForChild("CutsceneSets"))
local MusicController = require(script.Parent.Parent:WaitForChild("MusicController")) -- D-131
local FxSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FxSettings"))
local MenuState = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("MenuState"))
local MenuSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MenuSettings"))
local SoundConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundConfig"))
local C, L = Cutscene.config, Cutscene.logic

local CutscenePlayer = {}

local player = Players.LocalPlayer
local STAGE = Vector3.new(C.STAGE[1], C.STAGE[2], C.STAGE[3])
local SKIP_HOLD = 0.8

type Live = {
	scene: Cutscene.Scene,
	set: Model?,
	actors: { [string]: ActorRig.Actor },
	nextAct: number,
	acts: { Cutscene.Act },
	firedFx: { [number]: boolean },
	shake: number,
	shakeUntil: number,
	alarmUntil: number,
	punchAt: number, -- D-130: clock of the last impact (the view kicks in)
	shooters: { { a: string, untilT: number, nextT: number } },
}

local started = false
local CLOSEST = 4.4 -- studs: the nearest a shot may be to what it looks at
local active = false
local queue: { string } = {}
local startAt = 0
local live: Live? = nil
local liveIndex = 0
local gui: ScreenGui
local ui: { [string]: any } = {}
local saved: { any } = {}
local hiddenGuis: { ScreenGui } = {}
local mutedFx: { PostEffect } = {}
local heldCamera: { Instance } = {}
local holdStart: number? = nil
local voted = false
local fxParts: { [string]: any } = {} -- D-130: the film look (colour grade, soft focus, bloom) while a scene plays

local function v3(a: { number }): Vector3
	return Vector3.new(a[1], a[2], a[3])
end

local function squadNames(): { string }
	local list = Players:GetPlayers()
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	local out = {}
	for _, p in list do
		table.insert(out, p.DisplayName)
	end
	return out
end

------------------------------------------------------------------------------------------------ screen

local function label(parent: Instance, name: string, size: UDim2, pos: UDim2, font: Enum.Font, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.Size = size
	t.Position = pos
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.BackgroundTransparency = 1
	t.Font = font
	t.TextColor3 = color
	t.TextScaled = true
	t.TextWrapped = true
	t.TextStrokeTransparency = 0.4
	t.Text = ""
	t.Parent = parent
	return t
end

local function buildGui()
	gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Cutscene"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local function bar(name: string, y: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(1, 0.12)
		f.AnchorPoint = Vector2.new(0, y)
		f.Position = UDim2.fromScale(0, y)
		f.ZIndex = 2
		f.Parent = gui
		return f
	end
	ui.top = bar("Top", 0)
	ui.bottom = bar("Bottom", 1)
	local tint = Instance.new("Frame")
	tint.Name = "Tint"
	tint.Size = UDim2.fromScale(1, 1)
	tint.BackgroundColor3 = Color3.fromRGB(200, 0, 0)
	tint.BackgroundTransparency = 1
	tint.BorderSizePixel = 0
	tint.ZIndex = 1
	tint.Parent = gui
	ui.tint = tint
	ui.speaker = label(
		gui,
		"Speaker",
		UDim2.fromScale(0.6, 0.035),
		UDim2.fromScale(0.5, 0.79),
		Enum.Font.GothamBlack,
		Color3.fromRGB(255, 80, 70)
	)
	ui.speaker.ZIndex = 4
	ui.line = label(
		gui,
		"Line",
		UDim2.fromScale(0.72, 0.075),
		UDim2.fromScale(0.5, 0.845),
		Enum.Font.GothamMedium,
		Color3.fromRGB(245, 240, 232)
	)
	ui.line.ZIndex = 4
	local maxText = Instance.new("UITextSizeConstraint")
	-- D-132 STORY TEXT size setting
	local function textSize()
		local k = MenuSettings.uiScale(MenuState.get().subtitleSize)
		maxText.MaxTextSize = math.floor(34 * k)
		ui.line.Size = UDim2.fromScale(0.72, 0.075 * k)
	end
	textSize()
	MenuState.changed.connect(textSize)
	maxText.Parent = ui.line
	ui.slam = label(
		gui,
		"Slam",
		UDim2.fromScale(0.9, 0.2),
		UDim2.fromScale(0.5, 0.5),
		Enum.Font.GothamBlack,
		Color3.fromRGB(245, 235, 225)
	)
	ui.slam.ZIndex = 6
	ui.slam.TextTransparency = 1
	ui.slam.TextStrokeTransparency = 1
	local titleBox = Instance.new("Frame")
	titleBox.Name = "Title"
	titleBox.BackgroundTransparency = 1
	titleBox.Size = UDim2.fromScale(1, 0.3)
	titleBox.Position = UDim2.fromScale(0.5, 0.45)
	titleBox.AnchorPoint = Vector2.new(0.5, 0.5)
	titleBox.ZIndex = 5
	titleBox.Parent = gui
	ui.title = titleBox
	ui.titleTop = label(
		titleBox,
		"Kicker",
		UDim2.fromScale(0.5, 0.18),
		UDim2.fromScale(0.5, 0.25),
		Enum.Font.GothamBold,
		Color3.fromRGB(220, 60, 50)
	)
	ui.titleMain = label(
		titleBox,
		"Main",
		UDim2.fromScale(0.8, 0.42),
		UDim2.fromScale(0.5, 0.62),
		Enum.Font.Antique,
		Color3.fromRGB(250, 240, 230)
	)
	ui.titleTop.ZIndex = 6
	ui.titleMain.ZIndex = 6
	local fade = Instance.new("Frame")
	fade.Name = "Fade"
	fade.Size = UDim2.fromScale(1, 1)
	fade.BackgroundColor3 = Color3.new(0, 0, 0)
	fade.BorderSizePixel = 0
	fade.BackgroundTransparency = 0
	fade.ZIndex = 7
	fade.Parent = gui
	ui.fade = fade
	local flash = fade:Clone()
	flash.Name = "Flash"
	flash.BackgroundColor3 = Color3.new(1, 0.95, 0.9)
	flash.BackgroundTransparency = 1
	flash.ZIndex = 8
	flash.Parent = gui
	ui.flash = flash
	local skip = Instance.new("TextButton")
	skip.Name = "Skip"
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.fromScale(0.98, 0.97)
	skip.Size = UDim2.fromScale(0.16, 0.05)
	skip.BackgroundColor3 = Color3.fromRGB(30, 10, 10)
	skip.BackgroundTransparency = 0.3
	skip.TextColor3 = Color3.fromRGB(240, 220, 210)
	skip.Font = Enum.Font.GothamBold
	skip.TextScaled = true
	skip.Text = "HOLD TO SKIP"
	skip.ZIndex = 9
	skip.AutoButtonColor = true
	skip.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = skip
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = Color3.fromRGB(200, 30, 30)
	fill.BackgroundTransparency = 0.3
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.ZIndex = 8
	fill.Parent = skip
	ui.skip, ui.skipFill = skip, fill
	skip.MouseButton1Down:Connect(function()
		holdStart = os.clock()
	end)
	skip.MouseButton1Up:Connect(function()
		holdStart = nil
	end)
	skip.MouseLeave:Connect(function()
		holdStart = nil
	end)
end

local function tween(obj: Instance, time: number, props: { [string]: any })
	TweenService:Create(obj, TweenInfo.new(time, Enum.EasingStyle.Quad), props):Play()
end

------------------------------------------------------------------------------------------------ take over / give back

local function takeOver()
	if active then
		return
	end
	active = true
	voted = false
	holdStart = nil
	gui.Enabled = true
	ui.fade.BackgroundTransparency = 0
	-- hide every other screen
	table.clear(hiddenGuis)
	for _, g in player:WaitForChild("PlayerGui"):GetChildren() do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
			g.Enabled = false
			table.insert(hiddenGuis, g)
		end
	end
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	end)
	-- lighting
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	saved = {
		ClockTime = Lighting.ClockTime,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		FogColor = Lighting.FogColor,
		FogEnd = Lighting.FogEnd,
		FogStart = Lighting.FogStart,
		Brightness = Lighting.Brightness,
		ExposureCompensation = Lighting.ExposureCompensation,
		atmo = atmo,
	} :: any
	if atmo then
		atmo.Parent = nil
	end
	-- the weapon view and anything else held in front of the camera
	-- the map's own colour grade is made for play: off while a film runs
	table.clear(mutedFx)
	for _, e in Lighting:GetChildren() do
		if e:IsA("PostEffect") and e.Enabled then
			e.Enabled = false
			table.insert(mutedFx, e)
		end
	end
	-- the key light: hangs over what the camera looks at, so faces read on every set
	local key = Instance.new("Part")
	key.Name = "SoB_CutKey"
	key.Anchored, key.CanCollide, key.CanQuery, key.CanTouch = true, false, false, false
	key.Transparency = 1
	key.Size = Vector3.one * 0.2
	local keyLight = Instance.new("PointLight")
	keyLight.Color = Color3.fromRGB(190, 205, 255)
	keyLight.Range, keyLight.Brightness, keyLight.Shadows = 50, 0.45, false
	keyLight.Parent = key
	key.Parent = Workspace
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "SoB_CutGrade"
	grade.Contrast, grade.Saturation = 0.14, -0.08
	grade.Parent = Lighting
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "SoB_CutFocus"
	dof.Enabled = false
	dof.InFocusRadius, dof.NearIntensity, dof.FarIntensity = 3.5, 0.25, 0.55
	dof.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "SoB_CutBloom"
	bloom.Intensity, bloom.Size, bloom.Threshold = 0.35, 20, 1.8
	bloom.Parent = Lighting
	fxParts = { grade = grade, dof = dof, bloom = bloom, key = key }
	local cam = Workspace.CurrentCamera
	table.clear(heldCamera)
	if cam then
		local hold = Instance.new("Folder")
		hold.Name = "SoB_CutsceneHold"
		hold.Parent = ReplicatedStorage
		for _, ch in cam:GetChildren() do
			if ch:IsA("Model") or ch:IsA("BasePart") then
				ch.Parent = hold
				table.insert(heldCamera, ch)
			end
		end
		cam.CameraType = Enum.CameraType.Scriptable
	end
	local char = player.Character
	if char then
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 1
			end
		end
	end
end

local function dropLive()
	local lv = live
	live = nil
	liveIndex = 0
	if lv then
		CutsceneSound.stop()
		for _, a in lv.actors do
			a.model:Destroy()
		end
		if lv.set then
			lv.set:Destroy()
		end
	end
end

local function giveBack()
	if not active then
		return
	end
	active = false
	dropLive()
	CutsceneSound.clear()
	for _, e in fxParts do
		e:Destroy()
	end
	fxParts = {}
	for _, e in mutedFx do
		if e.Parent then
			e.Enabled = true
		end
	end
	table.clear(mutedFx)
	MusicController.set("cutscene", nil)
	ui.slam.TextTransparency, ui.slam.TextStrokeTransparency = 1, 1
	ui.flash.BackgroundTransparency = 1
	gui.Enabled = false
	for _, g in hiddenGuis do
		if g.Parent then
			g.Enabled = true
		end
	end
	table.clear(hiddenGuis)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, true)
	end)
	local s = saved :: any
	if s.ClockTime then
		Lighting.ClockTime = s.ClockTime
		Lighting.Ambient = s.Ambient
		Lighting.OutdoorAmbient = s.OutdoorAmbient
		Lighting.FogColor = s.FogColor
		Lighting.FogEnd = s.FogEnd
		Lighting.FogStart = s.FogStart
		Lighting.Brightness = s.Brightness
		Lighting.ExposureCompensation = s.ExposureCompensation
		if s.atmo then
			s.atmo.Parent = Lighting
		end
	end
	saved = {}
	local cam = Workspace.CurrentCamera
	if cam then
		for _, ch in heldCamera do
			if ch.Parent and ch.Parent.Name == "SoB_CutsceneHold" then
				ch.Parent = cam
			end
		end
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = 70
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
		end
	end
	table.clear(heldCamera)
	local hold = ReplicatedStorage:FindFirstChild("SoB_CutsceneHold")
	if hold then
		hold:Destroy()
	end
	local char = player.Character
	if char then
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 0
			end
		end
	end
end

------------------------------------------------------------------------------------------------ scenes

local function applyLighting(setId: string)
	local s = C.SETS[setId]
	if s == nil then
		return
	end
	Lighting.ClockTime = s.clock
	-- film night, not real night: you must always see the faces
	Lighting.Ambient = Color3.fromRGB(
		math.min(s.ambient[1] * 1.9, 190),
		math.min(s.ambient[2] * 1.9, 190),
		math.min(s.ambient[3] * 1.9, 190)
	)
	Lighting.ExposureCompensation = s.exposure or 0.6
	Lighting.OutdoorAmbient = Lighting.Ambient
	Lighting.FogColor = Color3.fromRGB(s.fog[1], s.fog[2], s.fog[3])
	Lighting.FogStart = 10
	Lighting.FogEnd = s.fogEnd
	Lighting.Brightness = 2
end

local function load(index: number)
	dropLive()
	local id = queue[index]
	local scene = C.SCENES[id]
	if scene == nil then
		return
	end
	local set = CutsceneSets.build(scene.set, STAGE)
	if set then
		set.Parent = Workspace
	end
	applyLighting(scene.set)
	local actors: { [string]: ActorRig.Actor } = {}
	local squadN = 0
	-- D-130: if anybody in the squad aims in this scene, they all carry a gun
	local armed = false
	for _, act in scene.acts do
		if act.pose == "aim" and string.sub(act.a, 1, 5) == "squad" then
			armed = true
		end
	end
	for _, def in scene.actors do
		if def.rig == "squad" and def.pose == "aim" then
			armed = true
		end
	end
	if scene.music then
		MusicController.set("cutscene", scene.music)
	end
	for _, def in scene.actors do
		local idx: number? = nil
		if def.rig == "squad" then
			squadN += 1
			idx = tonumber(string.match(def.id, "%d+")) or squadN
		end
		local a = ActorRig.new(def.rig, C.RIGS[def.rig], idx, C.RIGS["survivor" .. (idx or 1)] or C.RIGS.survivor)
		ActorRig.place(a, STAGE + v3(def.at), def.yaw or 0)
		if def.pose then
			a.pose, a.poseFrom = def.pose, def.pose
		end
		if def.rig == "squad" and armed then
			ActorRig.giveProp(a, "gun")
		end
		if def.prop then
			ActorRig.giveProp(a, def.prop)
		end
		a.model.Parent = set or Workspace
		if def.hidden then
			ActorRig.setHidden(a, true)
		end
		actors[def.id] = a
	end
	local acts = table.clone(scene.acts)
	table.sort(acts, function(x, y)
		return x.t < y.t
	end)
	live = {
		scene = scene,
		set = set,
		actors = actors,
		nextAct = 1,
		acts = acts,
		firedFx = {},
		shake = 0,
		shakeUntil = 0,
		alarmUntil = 0,
		punchAt = -10,
		shooters = {},
	}
	liveIndex = index
	local before = 0
	for i = 1, index - 1 do
		before += C.SCENES[queue[i]].duration + C.GAP
	end
	CutsceneSound.begin(scene, squadNames(), startAt + before)
end

local function runAct(lv: Live, act: Cutscene.Act, now: number, late: boolean)
	local a = lv.actors[act.a]
	if a == nil then
		return
	end
	if act.act == "walk" and act.to then
		ActorRig.walk(a, STAGE + v3(act.to), if late then 0.05 else (act.d or 1), now)
	elseif act.act == "pose" and act.pose then
		if not late and act.pose ~= a.pose then
			CutsceneSound.pose(a, act.pose)
		end
		ActorRig.setPose(a, act.pose, if late then now - 1 else now)
	elseif act.act == "glow" then
		ActorRig.glow(a)
	elseif act.act == "show" then
		ActorRig.setHidden(a, false)
	elseif act.act == "hide" then
		ActorRig.setHidden(a, true)
	elseif act.act == "face" and act.yaw then
		ActorRig.face(a, act.yaw)
	end
end

-- D-130 ------------------------------------------------------------------------------------------ hits and gunfire

-- A short burst of dust and sparks at a point.
local function burst(at: Vector3, parent: Instance)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(2, 3, 2)
	p.Position = at
	p.Parent = parent
	for _, look in { { Color3.fromRGB(70, 40, 34), 1.8, 14 }, { Color3.fromRGB(255, 120, 50), 0.35, 30 } } do
		local e = Instance.new("ParticleEmitter")
		e.Texture = if look[2] :: number > 1
			then "rbxasset://textures/particles/smoke_main.dds"
			else "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(look[1] :: Color3)
		e.Size = NumberSequence.new(look[2] :: number, 0)
		e.Lifetime = NumberRange.new(0.4, 1.1)
		e.Speed = NumberRange.new(8, look[3] :: number)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = Vector3.new(0, -26, 0)
		e.Rate = 0
		e.Parent = p
		e:Emit(26)
	end
	task.delay(1.5, function()
		p:Destroy()
	end)
end

local function gunshot(lv: Live, a: ActorRig.Actor)
	local at = ActorRig.muzzle(a)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * (0.6 + math.random() * 0.5)
	p.Color = Color3.fromRGB(255, 220, 140)
	p.Material = Enum.Material.Neon
	p.CFrame = at
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness = p.Color, 18, 4
	l.Parent = p
	p.Parent = lv.set or Workspace
	task.delay(0.05, function()
		p:Destroy()
	end)
	local s = Instance.new("Sound")
	s.SoundId = SoundConfig.WEAPON_SETS.rifle.FIRE
	s.Volume = 0.45
	s.PlaybackSpeed = 0.95 + math.random() * 0.1
	s.Parent = gui
	s:Play()
	task.delay(2, function()
		s:Destroy()
	end)
	lv.shake = math.max(lv.shake, 0.25)
	lv.shakeUntil = math.max(lv.shakeUntil, os.clock() + 0.08)
end

local function runFx(lv: Live, f: Cutscene.Fx, now: number, late: boolean)
	local d = f.d or 0.5
	if f.fx == "fade_in" then
		ui.fade.BackgroundTransparency = 0
		tween(ui.fade, if late then 0.2 else d, { BackgroundTransparency = 1 })
	elseif f.fx == "fade_out" then
		tween(ui.fade, if late then 0.2 else d, { BackgroundTransparency = 0 })
	elseif late then
		return -- a late joiner skips the one-shot effects
	elseif f.fx == "flash" then
		ui.flash.BackgroundTransparency = 0.05
		tween(ui.flash, 0.6, { BackgroundTransparency = 1 })
	elseif f.fx == "shake" then
		CutsceneSound.fx("shake")
		lv.shake = 0.6
		lv.shakeUntil = now + d
	elseif f.fx == "heart" then
		lv.shake = math.max(lv.shake, 0.15)
		lv.shakeUntil = math.max(lv.shakeUntil, now + 0.25)
		ui.tint.BackgroundTransparency = 0.7
		tween(ui.tint, 0.5, { BackgroundTransparency = 1 })
		MusicController.sfx("boom", 0.6, 1.25)
		task.delay(0.22, MusicController.sfx, "boom", 0.4, 1.4)
	elseif f.fx == "bell" then
		MusicController.sfx("bell", 0.9)
	elseif f.fx == "ring" then
		CutsceneSound.fx("ring")
	elseif f.fx == "impact" then
		ui.flash.BackgroundTransparency = 0.1
		tween(ui.flash, 0.35, { BackgroundTransparency = 1 })
		lv.punchAt = now
		lv.shake = 1.1
		lv.shakeUntil = math.max(lv.shakeUntil, now + 0.4)
		if fxParts.grade then
			fxParts.grade.Contrast, fxParts.grade.Saturation = 0.9, -1
			tween(fxParts.grade, 0.5, { Contrast = 0.14, Saturation = -0.08 })
		end
		CutsceneSound.fx("impact")
		MusicController.sfx("slam", 1)
		MusicController.sfx("boom", 1, 0.7)
	elseif f.fx == "slam" and f.text then
		-- the word hits the screen: huge, snaps down to size, holds, fades
		local w = ui.slam
		w.Text = f.text
		w.TextTransparency, w.TextStrokeTransparency = 0, 0.2
		w.Size = UDim2.fromScale(1.6, 0.5)
		TweenService:Create(
			w,
			TweenInfo.new(0.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
			{ Size = UDim2.fromScale(0.86, 0.17) }
		):Play()
		task.delay(math.max(0.4, d - 0.5), tween, w, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
	elseif f.fx == "shoot" and f.a then
		table.insert(lv.shooters, { a = f.a, untilT = now + d, nextT = now })
	elseif f.fx == "burst" and f.a then
		local a = lv.actors[f.a]
		if a then
			CutsceneSound.fx("burst")
			burst(ActorRig.chest(a), lv.set or Workspace)
		end
	elseif f.fx == "riser" or f.fx == "whisper" or f.fx == "roar" or f.fx == "sting" then
		MusicController.sfx(f.fx, if f.fx == "whisper" then 1 else 0.8)
	elseif f.fx == "black" then
		ui.fade.BackgroundTransparency = 0
		task.delay(d, function()
			if live == lv then
				ui.fade.BackgroundTransparency = 1
			end
		end)
	elseif f.fx == "music" and f.text then
		MusicController.set("cutscene", f.text)
	elseif f.fx == "alarm" then
		CutsceneSound.fx("alarm")
		lv.alarmUntil = now + d
	elseif f.fx == "title" and f.text then
		local top, main = string.match(f.text, "^(.-)|(.*)$")
		ui.titleTop.Text = top or ""
		ui.titleMain.Text = main or f.text
		ui.titleTop.TextTransparency, ui.titleMain.TextTransparency = 1, 1
		ui.titleTop.TextStrokeTransparency, ui.titleMain.TextStrokeTransparency = 1, 1
		tween(ui.titleTop, 0.8, { TextTransparency = 0, TextStrokeTransparency = 0.5 })
		tween(ui.titleMain, 1.2, { TextTransparency = 0, TextStrokeTransparency = 0.5 })
		task.delay(math.max(0.5, d - 0.8), function()
			tween(ui.titleTop, 0.8, { TextTransparency = 1, TextStrokeTransparency = 1 })
			tween(ui.titleMain, 0.8, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end)
	end
end

local function frame(dt: number)
	if not active then
		return
	end
	local t = Workspace:GetServerTimeNow() - startAt
	local cam = Workspace.CurrentCamera
	if cam == nil then
		return
	end
	cam.CameraType = Enum.CameraType.Scriptable
	-- skip hold
	if not voted and holdStart then
		local k = (os.clock() - (holdStart :: number)) / SKIP_HOLD
		ui.skipFill.Size = UDim2.fromScale(math.clamp(k, 0, 1), 1)
		if k >= 1 then
			voted = true
			holdStart = nil
			local f = ReplicatedStorage:FindFirstChild(C.FOLDER)
			local r = f and f:FindFirstChild(C.SKIP_REMOTE)
			if r and r:IsA("RemoteEvent") then
				r:FireServer()
			end
		end
	elseif not voted then
		ui.skipFill.Size = UDim2.fromScale(0, 1)
	end
	local f = ReplicatedStorage:FindFirstChild(C.FOLDER)
	local votes = (f and f:GetAttribute("Votes") :: number?) or 0
	local need = (f and f:GetAttribute("Need") :: number?) or 1
	ui.skip.Text = if voted
		then string.format("SKIP %d/%d", votes, need)
		elseif votes > 0 then string.format("HOLD TO SKIP (%d/%d)", votes, need)
		else "HOLD TO SKIP"
	if t < 0 then
		ui.fade.BackgroundTransparency = 0
		return
	end
	local index, local_t = L.queueAt(queue, t)
	if index == nil then
		ui.fade.BackgroundTransparency = 0
		return
	end
	if index ~= liveIndex then
		local late = local_t > 0.5
		load(index)
		local lv = live
		if lv and late then
			-- dropped in mid-scene: apply what already happened
			local now = os.clock()
			while lv.nextAct <= #lv.acts and lv.acts[lv.nextAct].t <= local_t do
				runAct(lv, lv.acts[lv.nextAct], now, true)
				lv.nextAct += 1
			end
			for i, fx in lv.scene.fx do
				if fx.t <= local_t then
					lv.firedFx[i] = true
					runFx(lv, fx, now, true)
				end
			end
			if local_t > 1.5 then
				ui.fade.BackgroundTransparency = 1
			end
		end
	end
	local lv = live
	if lv == nil then
		return
	end
	local now = os.clock()
	while lv.nextAct <= #lv.acts and lv.acts[lv.nextAct].t <= local_t do
		runAct(lv, lv.acts[lv.nextAct], now, false)
		lv.nextAct += 1
	end
	for i, fx in lv.scene.fx do
		if not lv.firedFx[i] and fx.t <= local_t then
			lv.firedFx[i] = true
			runFx(lv, fx, now, false)
		end
	end
	for _, a in lv.actors do
		a:update(now)
	end
	for _, sh in lv.shooters do
		local a = lv.actors[sh.a]
		if a and now < sh.untilT and now >= sh.nextT then
			sh.nextT = now + 0.1 + math.random() * 0.04
			gunshot(lv, a)
		end
	end
	-- camera
	local si, alpha = L.shotAt(lv.scene, local_t)
	local shot = lv.scene.shots[si]
	local k = if shot.snap then 1 - (1 - alpha) ^ 3 else L.ease(alpha)
	local pos = v3(shot.from.pos):Lerp(v3(shot.to.pos), k)
	local look = v3(shot.from.look):Lerp(v3(shot.to.look), k)
	-- D-138: a close-up never goes nearer than this, or a raised hand covers the whole face
	local gap = pos - look
	if gap.Magnitude < CLOSEST and gap.Magnitude > 0.01 then
		pos = look + gap.Unit * CLOSEST
	end
	local cf = CFrame.lookAt(STAGE + pos, STAGE + look)
	-- a slow handheld drift, plus shakes
	local hand = shot.hand or 1
	if hand > 1 then
		cf *= CFrame.new(math.noise(now * 2.6, 1) * 0.07 * hand, math.noise(now * 3.1, 2) * 0.09 * hand, 0) * CFrame.Angles(
			math.noise(now * 3, 3) * 0.012 * hand,
			math.noise(now * 2.4, 4) * 0.012 * hand,
			math.noise(now * 2, 5) * 0.012 * hand
		)
	end
	cf *= CFrame.Angles(math.sin(now * 0.7) * 0.004, math.sin(now * 0.5) * 0.006, math.rad(shot.roll or 0))
	if now < lv.shakeUntil then
		local s = lv.shake * FxSettings.motion()
		cf *= CFrame.new((math.random() - 0.5) * s, (math.random() - 0.5) * s, 0) * CFrame.Angles(
			0,
			0,
			(math.random() - 0.5) * s * 0.05
		)
	end
	cam.CFrame = cf
	if fxParts.key then
		fxParts.key.Position = STAGE + look:Lerp(pos, 0.45) + Vector3.new(2, 5, 0)
		-- soft on close-ups, strong on wide shots
		local kl = fxParts.key:FindFirstChildOfClass("PointLight")
		if kl then
			kl.Brightness = math.clamp((look - pos).Magnitude / 10, 0.2, 2)
		end
	end
	-- some HUD cards switch themselves back on every frame
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
			g.Enabled = false
			if not table.find(hiddenGuis, g) then
				table.insert(hiddenGuis, g)
			end
		end
	end
	local fov = shot.fov or 62
	fov += ((shot.fov2 or fov) - fov) * k
	-- an impact kicks the view in and lets it go
	cam.FieldOfView = math.clamp(fov - 12 * math.max(0, 1 - (now - lv.punchAt) / 0.35), 15, 100)
	if fxParts.dof then
		fxParts.dof.Enabled = shot.dof ~= nil
		fxParts.dof.FocusDistance = (look - pos).Magnitude
	end
	-- alarm: red pulse
	if now < lv.alarmUntil then
		ui.tint.BackgroundTransparency = 0.75 + 0.2 * math.cos(now * 6)
		if lv.set then
			for _, p in lv.set:GetChildren() do
				if p.Name == "AlarmLamp" then
					local l = p:FindFirstChildOfClass("PointLight")
					if l then
						l.Brightness = 2 + 2 * math.sin(now * 6)
					end
				end
			end
		end
	end
	-- subtitle
	local line = L.lineAt(lv.scene, local_t)
	CutsceneSound.update(lv.scene, lv.actors, line, squadNames())
	if line then
		local who = L.speaker(line.who, squadNames())
		ui.speaker.Text = who
		ui.line.Text = L.fill(line.text, squadNames())
		ui.line.MaxVisibleGraphemes = math.floor((local_t - line.t) * 48) + 1
		ui.line.Font = if who == "" then Enum.Font.SourceSansItalic else Enum.Font.GothamMedium
		ui.speaker.TextColor3 = if string.find(line.who, "{squad", 1, true)
			then Color3.fromRGB(120, 200, 255)
			else Color3.fromRGB(255, 90, 80)
	else
		ui.speaker.Text = ""
		ui.line.Text = ""
	end
	local _ = dt
end

local function sync()
	local f = ReplicatedStorage:FindFirstChild(C.FOLDER)
	if f == nil then
		return
	end
	local q = L.parseQueue(f:GetAttribute("Queue"))
	local at = f:GetAttribute("StartAt")
	if #q > 0 and type(at) == "number" then
		local changed = table.concat(q, ",") ~= table.concat(queue, ",") or at ~= startAt
		queue = q
		startAt = at
		if changed then
			dropLive()
		end
		takeOver()
	else
		queue = {}
		giveBack()
	end
end

function CutscenePlayer.start()
	if started then
		return
	end
	started = true
	buildGui()
	local f = ReplicatedStorage:WaitForChild(C.FOLDER, 60)
	if f == nil then
		return
	end
	f:GetAttributeChangedSignal("Queue"):Connect(sync)
	f:GetAttributeChangedSignal("StartAt"):Connect(sync)
	sync()
	RunService:BindToRenderStep("SoB_Cutscene", Enum.RenderPriority.Last.Value, frame)
	ContextActionService:BindAction("SoB_CutsceneSkip", function(_, state: Enum.UserInputState)
		if not active then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			holdStart = os.clock()
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			holdStart = nil
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.Space, Enum.KeyCode.ButtonB)
end

return CutscenePlayer
