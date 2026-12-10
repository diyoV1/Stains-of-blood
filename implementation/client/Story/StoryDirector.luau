--!strict
-- StoryDirector (client, D-130): everything that makes a STORY mission feel like a story instead of a list. Listens to
-- ReplicatedStorage.Story.Event (server -> client):
--   ("act", top, name)                the big act card
--   ("say", who, text, seconds)       a spoken line at the bottom of the screen ("{squadN}" = that player or survivor)
--   ("beat", name, text?, rig?)       something happens around you: blackout, quake, whisper, apparition, lightning,
--                                     roar, heart
--   ("choice", prompt, a, b, seconds) a vote: keys 1 / 2, D-pad left / right, or tap. Sent back as Story.Choice (1 | 2)
--   ("chosen", text)                  how the vote ended
-- and to Story attribute "Music" (a MusicConfig key). Presentation only; the vote is the only thing sent.

local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cutscene = require(Shared:WaitForChild("CutsceneConfig"))
local StoryConfig = require(Shared:WaitForChild("StoryConfig"))
local ActorRig = require(script.Parent:WaitForChild("ActorRig"))
local MusicController = require(script.Parent.Parent:WaitForChild("MusicController"))

local StoryDirector = {}
local started = false
local player = Players.LocalPlayer

local RED = Color3.fromRGB(230, 50, 40)
local SQUAD_COLORS = {
	["{squad1}"] = Color3.fromRGB(150, 200, 130),
	["{squad2}"] = Color3.fromRGB(255, 130, 120),
	["{squad3}"] = Color3.fromRGB(120, 190, 255),
	["{squad4}"] = Color3.fromRGB(200, 160, 255),
}

local gui: ScreenGui
local speaker: TextLabel
local line: TextLabel
local sayToken = 0

local function names(): { string }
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

local function tween(o: Instance, t: number, props: any)
	TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad), props):Play()
end

local function text(parent: Instance, size: UDim2, pos: UDim2, font: Enum.Font, color: Color3, max: number): TextLabel
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.BackgroundTransparency = 1
	l.Size, l.Position = size, pos
	l.Font = font
	l.TextColor3 = color
	l.TextScaled, l.TextWrapped = true, true
	l.TextStrokeTransparency = 0.3
	l.Text = ""
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = max
	c.Parent = l
	l.Parent = parent
	return l
end

------------------------------------------------------------------------------------------------ spoken lines

local function say(who: string, what: string, seconds: number)
	sayToken += 1
	local my = sayToken
	local n = names()
	speaker.Text = Cutscene.logic.speaker(who, n)
	speaker.TextColor3 = SQUAD_COLORS[who] or RED
	line.Text = Cutscene.logic.fill(what, n)
	for _, l in { speaker, line } do
		l.TextTransparency, l.TextStrokeTransparency = 0, 0.3
	end
	task.spawn(function()
		local len = utf8.len(line.Text) or #line.Text
		for i = 1, len do
			if my ~= sayToken then
				return
			end
			line.MaxVisibleGraphemes = i
			task.wait(0.02)
		end
		line.MaxVisibleGraphemes = -1
	end)
	task.delay(seconds, function()
		if my == sayToken then
			for _, l in { speaker, line } do
				tween(l, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
			end
		end
	end)
end

------------------------------------------------------------------------------------------------ act card

local function actCard(top: string, name: string)
	local bars = {}
	for _, y in { 0, 1 } do
		local b = Instance.new("Frame")
		b.BackgroundColor3 = Color3.new(0, 0, 0)
		b.BorderSizePixel = 0
		b.AnchorPoint = Vector2.new(0, y)
		b.Position = UDim2.fromScale(0, y)
		b.Size = UDim2.fromScale(1, 0)
		b.Parent = gui
		tween(b, 0.5, { Size = UDim2.fromScale(1, 0.1) })
		table.insert(bars, b)
	end
	local a = text(gui, UDim2.fromScale(0.5, 0.05), UDim2.fromScale(0.5, 0.36), Enum.Font.GothamBold, RED, 30)
	local b = text(
		gui,
		UDim2.fromScale(1.3, 0.3),
		UDim2.fromScale(0.5, 0.45),
		Enum.Font.Antique,
		Color3.fromRGB(250, 240, 230),
		96
	)
	a.Text, b.Text = top, name
	a.TextTransparency, a.TextStrokeTransparency = 1, 1
	tween(a, 0.6, { TextTransparency = 0, TextStrokeTransparency = 0.4 })
	TweenService:Create(b, TweenInfo.new(0.2, Enum.EasingStyle.Quart), { Size = UDim2.fromScale(0.8, 0.12) }):Play()
	MusicController.sfx("boom", 1, 0.7)
	MusicController.sfx("sting", 0.8)
	task.delay(3.4, function()
		for _, l in { a, b } do
			tween(l, 0.8, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end
		for _, f in bars do
			tween(f, 0.8, { Size = UDim2.fromScale(1, 0) })
		end
		task.wait(1)
		a:Destroy()
		b:Destroy()
		for _, f in bars do
			f:Destroy()
		end
	end)
end

------------------------------------------------------------------------------------------------ beats

local function shake(seconds: number, size: number)
	local untilT = os.clock() + seconds
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local cam = Workspace.CurrentCamera
		if os.clock() >= untilT or hum == nil or cam == nil then
			if conn then
				conn:Disconnect()
			end
			return
		end
		local k = size * math.clamp((untilT - os.clock()) / seconds, 0, 1)
		cam.CFrame *= CFrame.Angles(
			(math.random() - 0.5) * 0.03 * k,
			(math.random() - 0.5) * 0.03 * k,
			(math.random() - 0.5) * 0.04 * k
		)
	end)
end

local function grade(): ColorCorrectionEffect
	local g = Instance.new("ColorCorrectionEffect")
	g.Name = "SoB_StoryGrade"
	g.Parent = Lighting
	Debris:AddItem(g, 8)
	return g
end

local function scrawl(words: string)
	local l = text(
		gui,
		UDim2.fromScale(0.5, 0.12),
		UDim2.fromScale(0.3 + math.random() * 0.4, 0.25 + math.random() * 0.25),
		Enum.Font.Creepster,
		Color3.fromRGB(150, 10, 10),
		80
	)
	l.Text = words
	l.Rotation = math.random(-12, 12)
	l.TextTransparency, l.TextStrokeTransparency = 1, 1
	tween(l, 0.15, { TextTransparency = 0.25 })
	task.delay(1.3, function()
		tween(l, 1.2, { TextTransparency = 1 })
	end)
	Debris:AddItem(l, 3)
end

-- A figure stands in front of you, looking at you. Look at it long enough (or get close) and it is gone.
local function apparition(rigId: string)
	local cam = Workspace.CurrentCamera
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local rig = Cutscene.config.RIGS[rigId]
	if cam == nil or rig == nil or rig.prop or root == nil or not root:IsA("BasePart") then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char :: Instance, cam }
	local look = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
	if look.Magnitude < 0.1 then
		return
	end
	local dir = CFrame.Angles(0, math.rad(math.random(-18, 18)), 0):VectorToWorldSpace(look.Unit)
	local hit = Workspace:Raycast(cam.CFrame.Position, dir * 26, params)
	local dist = if hit then hit.Distance - 3 else 24
	if dist < 9 then
		return -- no room here
	end
	local floor = Workspace:Raycast(cam.CFrame.Position + dir * dist, Vector3.new(0, -14, 0), params)
	if floor == nil then
		return
	end
	local a = ActorRig.new(rigId, rig, nil, rig)
	local away = (root.Position - floor.Position) * Vector3.new(1, 0, 1)
	a.root = CFrame.lookAt(floor.Position, floor.Position + away)
	ActorRig.glow(a)
	a.model.Name = "SoB_Apparition"
	a.model.Parent = Workspace
	MusicController.sfx("whisper", 0.7)
	local born = os.clock()
	local seen = 0
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		a:update(now)
		local to = floor.Position + Vector3.new(0, 4, 0) - cam.CFrame.Position
		if cam.CFrame.LookVector:Dot(to.Unit) > 0.93 then
			seen += dt
		end
		if seen > 1.1 or to.Magnitude < 8 or now - born > 5 then
			if conn then
				conn:Disconnect()
			end
			if seen > 0.3 then
				MusicController.sfx("sting", 0.9)
				shake(0.3, 2)
			end
			a.model:Destroy()
		end
	end)
end

local function flash(color: Color3, strength: number, seconds: number)
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 1 - strength
	f.BorderSizePixel = 0
	f.ZIndex = 0
	f.Parent = gui
	tween(f, seconds, { BackgroundTransparency = 1 })
	Debris:AddItem(f, seconds + 0.2)
end

local BEATS: { [string]: (words: string?, rig: string?) -> () } = {
	blackout = function()
		local g = grade()
		MusicController.sfx("slam", 0.5, 0.6)
		tween(g, 0.15, { Brightness = -0.45, Contrast = 0.25, Saturation = -0.8 })
		task.delay(0.8, MusicController.sfx, "whisper", 0.8)
		task.delay(3.2, function()
			for _ = 1, 4 do
				g.Brightness = -0.15
				task.wait(0.06)
				g.Brightness = -0.4
				task.wait(0.09)
			end
			tween(g, 0.8, { Brightness = 0, Contrast = 0, Saturation = 0 })
		end)
	end,
	quake = function()
		MusicController.sfx("slam", 0.9, 0.5)
		MusicController.sfx("boom", 0.9, 0.5)
		shake(2.2, 1.6)
	end,
	whisper = function(words)
		MusicController.sfx("whisper", 1)
		if words then
			scrawl(words)
		end
	end,
	apparition = function(_, rig)
		apparition(rig or "monk")
	end,
	lightning = function()
		flash(Color3.fromRGB(235, 240, 255), 0.75, 0.5)
		task.delay(0.12, flash, Color3.fromRGB(235, 240, 255), 0.4, 0.6)
		task.delay(0.5, MusicController.sfx, "boom", 1, 0.5)
	end,
	roar = function()
		MusicController.sfx("roar", 1, 0.85)
		shake(0.9, 1.4)
	end,
	heart = function()
		for i = 0, 2 do
			task.delay(i * 0.9, function()
				flash(Color3.fromRGB(150, 0, 0), 0.3, 0.5)
				MusicController.sfx("boom", 0.6, 1.25)
				task.wait(0.22)
				MusicController.sfx("boom", 0.4, 1.4)
			end)
		end
	end,
}

------------------------------------------------------------------------------------------------ the choice

local closeChoice: (() -> ())? = nil

local function choice(remote: RemoteEvent, prompt: string, a: string, b: string, seconds: number)
	if closeChoice then
		closeChoice()
	end
	local frame = Instance.new("Frame")
	frame.Name = "Choice"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.36)
	frame.Size = UDim2.fromScale(0.6, 0.28)
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	local q = text(
		frame,
		UDim2.fromScale(1, 0.34),
		UDim2.fromScale(0.5, 0.17),
		Enum.Font.Antique,
		Color3.fromRGB(250, 240, 230),
		36
	)
	q.Text = prompt
	local cards: { TextButton } = {}
	local picked = 0
	local function pick(i: number)
		picked = i
		remote:FireServer(i)
		for k, card in cards do
			card.BackgroundTransparency = if k == i then 0.05 else 0.6
		end
	end
	for i, label in { a, b } do
		local card = Instance.new("TextButton")
		card.AnchorPoint = Vector2.new(0.5, 0)
		card.Position = UDim2.fromScale(if i == 1 then 0.26 else 0.74, 0.42)
		card.Size = UDim2.fromScale(0.44, 0.4)
		card.BackgroundColor3 = if i == 1 then Color3.fromRGB(70, 14, 14) else Color3.fromRGB(26, 26, 34)
		card.BackgroundTransparency = 0.25
		card.BorderSizePixel = 0
		card.Font = Enum.Font.GothamBlack
		card.TextScaled = true
		card.TextColor3 = Color3.fromRGB(250, 235, 225)
		card.Text = string.format("[%d]  %s", i, label)
		local cons = Instance.new("UITextSizeConstraint")
		cons.MaxTextSize = 30
		cons.Parent = card
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = card
		local stroke = Instance.new("UIStroke")
		stroke.Color = RED
		stroke.Thickness = 2
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = card
		card.Parent = frame
		card.Activated:Connect(function()
			pick(i)
		end)
		table.insert(cards, card)
	end
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = RED
	bar.BorderSizePixel = 0
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.fromScale(0.5, 1)
	bar.Size = UDim2.fromScale(0.92, 0.03)
	bar.Parent = frame
	TweenService:Create(bar, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 0.03) })
		:Play()
	MusicController.sfx("sting", 0.7)
	ContextActionService:BindActionAtPriority(
		"SoB_StoryChoice",
		function(_, state: Enum.UserInputState, input: InputObject)
			if state == Enum.UserInputState.Begin then
				local one = input.KeyCode == Enum.KeyCode.One or input.KeyCode == Enum.KeyCode.DPadLeft
				pick(if one then 1 else 2)
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		3000,
		Enum.KeyCode.One,
		Enum.KeyCode.Two,
		Enum.KeyCode.DPadLeft,
		Enum.KeyCode.DPadRight
	)
	local function close()
		ContextActionService:UnbindAction("SoB_StoryChoice")
		frame:Destroy()
		closeChoice = nil
		local _ = picked
	end
	closeChoice = close
	task.delay(seconds + 1, function()
		if closeChoice == close then
			close()
		end
	end)
end

------------------------------------------------------------------------------------------------ start

function StoryDirector.start()
	if started then
		return
	end
	started = true
	local folder = ReplicatedStorage:WaitForChild(StoryConfig.FOLDER, 30)
	local event = folder and folder:WaitForChild("Event", 10)
	local remote = folder and folder:WaitForChild(StoryConfig.CHOICE_REMOTE, 10)
	if folder == nil or event == nil or not event:IsA("RemoteEvent") then
		return
	end
	gui = Instance.new("ScreenGui")
	gui.Name = "SoB_StoryDirector"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 8
	gui.Parent = player:WaitForChild("PlayerGui")
	speaker = text(gui, UDim2.fromScale(0.5, 0.03), UDim2.fromScale(0.5, 0.735), Enum.Font.GothamBlack, RED, 22)
	line = text(
		gui,
		UDim2.fromScale(0.5, 0.06),
		UDim2.fromScale(0.5, 0.782),
		Enum.Font.GothamMedium,
		Color3.fromRGB(245, 240, 232),
		26
	)
	for _, l in { speaker, line } do
		l.TextTransparency, l.TextStrokeTransparency = 1, 1
	end

	local function music()
		local m = folder:GetAttribute("Music")
		MusicController.set("story", if type(m) == "string" then m else nil)
	end
	folder:GetAttributeChangedSignal("Music"):Connect(music)
	music()

	event.OnClientEvent:Connect(function(kind: any, a: any, b: any, c: any, d: any)
		if kind == "act" and type(a) == "string" and type(b) == "string" then
			actCard(a, b)
		elseif kind == "say" and type(a) == "string" and type(b) == "string" then
			say(a, b, if type(c) == "number" then c else 3)
		elseif kind == "beat" and type(a) == "string" and BEATS[a] then
			BEATS[a](if type(b) == "string" then b else nil, if type(c) == "string" then c else nil)
		elseif kind == "choice" and type(a) == "string" and type(b) == "string" and type(c) == "string" then
			if remote and remote:IsA("RemoteEvent") then
				choice(remote, a, b, c, if type(d) == "number" then d else 20)
			end
		elseif kind == "chosen" then
			if closeChoice then
				closeChoice()
			end
			MusicController.sfx("boom", 1, 0.7)
			if type(a) == "string" then
				say("", "The squad chose: " .. a, 2.5)
			end
		end
	end)
end

return StoryDirector
