--!strict
-- FirstNight (client, D-136): the first game ever, taught by doing. One short instruction at a time in a box under the
-- round, with a glowing marker on the thing to use; it ticks off when you do it. Only for players with no saved game,
-- only in the zombie rounds (STORY teaches through its own goals). Reads what is already there (prompts by name and
-- player attributes), sends nothing. Presentation only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))

local FirstNight = {}
local started = false

local EMBER = Color3.fromRGB(255, 150, 60)
local SKIP_AFTER = 75 -- s stuck on one step: move on, never nag

type Step = {
	text: () -> string,
	prompt: string?, -- ProximityPrompt ActionText to point at (the nearest enabled one: "Repair", "Buy", "Open")
	done: () -> boolean,
	skip: (() -> boolean)?,
}

local function num(player: Player, name: string): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

local PROMPTS = { RepairPrompt = true, BuyPrompt = true }

local function usable(d: Instance, action: string): boolean
	return d:IsA("ProximityPrompt")
		and d.Enabled
		and PROMPTS[d.Name] == true
		and d.ActionText == action
		and not (action == "Open" and string.find(d.ObjectText, "(", 1, true)) -- "(needs power)", "(locked)"
end

local function nearest(name: string): ProximityPrompt?
	local map = Workspace:FindFirstChild("Map")
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if map == nil or root == nil or not root:IsA("BasePart") then
		return nil
	end
	local best: ProximityPrompt? = nil
	local bestD = math.huge
	for _, d in map:GetDescendants() do
		if d:IsA("ProximityPrompt") and usable(d, name) then
			local at = d.Parent
			local pos = if at and at:IsA("BasePart")
				then at.Position
				elseif at and at:IsA("Attachment") then at.WorldPosition
				else nil
			if pos and (pos - root.Position).Magnitude < bestD then
				best, bestD = d, (pos - root.Position).Magnitude
			end
		end
	end
	return best
end

local function say(mouse: string, touch: string, pad: string): string
	local input = UserInputService.PreferredInput
	return if input == Enum.PreferredInput.Touch
		then touch
		elseif input == Enum.PreferredInput.Gamepad then pad
		else mouse
end

local function guns(player: Player): number
	local n = 0
	for _, a in { "Slot1Id", "Slot2Id", "Slot3Id" } do
		if type(player:GetAttribute(a)) == "string" then
			n += 1
		end
	end
	return n
end

function FirstNight.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	while player:GetAttribute("MenuOpen") ~= false do
		player:GetAttributeChangedSignal("MenuOpen"):Wait()
	end
	local state = ReplicatedStorage:WaitForChild("GameState", 30)
	if state == nil then
		return
	end
	task.wait(3)
	-- no save (Studio) counts as a first game too; a story game does not teach
	if num(player, "Life_Games") > 0 or ReplicatedStorage:GetAttribute("StoryChapter") ~= nil then
		return
	end
	while (state:GetAttribute("Round") or 0) < 1 do
		task.wait(0.5)
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_FirstNight"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 4
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Position = UDim2.fromScale(0.5, 0.145)
	box.Size = UDim2.fromScale(0.44, 0.075)
	box.BackgroundColor3 = Color3.fromRGB(16, 9, 8)
	box.BackgroundTransparency = 0.25
	box.BorderSizePixel = 0
	box.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.18, 0)
	corner.Parent = box
	local stroke = Instance.new("UIStroke")
	stroke.Color = EMBER
	stroke.Thickness = 2
	stroke.Parent = box
	local function label(x: number, w: number, y: number, h: number, color: Color3): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromScale(x, y)
		l.Size = UDim2.fromScale(w, h)
		l.Font = Enum.Font.GothamBold
		l.TextScaled = true
		l.TextColor3 = color
		l.Parent = box
		return l
	end
	local count = label(0.02, 0.96, 0.1, 0.28, EMBER)
	local text = label(0.03, 0.94, 0.42, 0.46, Color3.fromRGB(240, 230, 220))
	local marker = Instance.new("BillboardGui")
	marker.Size = UDim2.fromOffset(46, 46)
	marker.AlwaysOnTop = true
	marker.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	marker.Enabled = false
	local arrow = Instance.new("TextLabel")
	arrow.BackgroundTransparency = 1
	arrow.Size = UDim2.fromScale(1, 1)
	arrow.Font = Enum.Font.GothamBlack
	arrow.TextScaled = true
	arrow.Text = "▼"
	arrow.TextColor3 = EMBER
	arrow.TextStrokeTransparency = 0.2
	arrow.Parent = marker
	marker.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")

	local moved = 0
	local last: Vector3? = nil
	local repaired = false
	player:GetAttributeChangedSignal("Repairing"):Connect(function()
		if player:GetAttribute("Repairing") ~= nil then
			repaired = true
		end
	end)
	local doorsShut: number? = nil
	local function shutDoors(): number
		local n = 0
		local map = Workspace:FindFirstChild("Map")
		if map then
			for _, d in map:GetDescendants() do
				if usable(d, "Open") then
					n += 1
				end
			end
		end
		return n
	end
	local kills0, heads0 = num(player, "Stat_Kills"), num(player, "Stat_Headshots")
	local steps: { Step } = {
		{
			text = function()
				return say(
					string.format("Move with W A S D.  Hold %s to sprint.", KeyBind.label("sprint")),
					"Drag the left side of the screen to move.",
					"Move with the left stick.  Click it to sprint."
				)
			end,
			done = function()
				return moved > 30
			end,
		},
		{
			text = function()
				return say(
					"Hold RIGHT MOUSE to aim, LEFT MOUSE to fire.  Kill a zombie.",
					"Aim with the right side.  Tap FIRE.  Kill a zombie.",
					"LT to aim, RT to fire.  Kill a zombie."
				)
			end,
			done = function()
				return num(player, "Stat_Kills") > kills0
			end,
		},
		{
			text = function()
				return "Heads pay more Blood.  Get a HEADSHOT kill."
			end,
			done = function()
				return num(player, "Stat_Headshots") > heads0
			end,
		},
		{
			text = function()
				return say(
					"They tear the windows down.  Hold F at a broken one.",
					"They tear the windows down.  Hold the Repair button.",
					"They tear the windows down.  Hold X at a broken one."
				)
			end,
			prompt = "Repair",
			done = function()
				return repaired
			end,
		},
		{
			text = function()
				return "Spend your Blood: buy a gun off the wall."
			end,
			prompt = "Buy",
			done = function()
				return guns(player) >= 2
			end,
		},
		{
			text = function()
				return "Open a door.  New rooms hold perks and better guns."
			end,
			prompt = "Open",
			done = function()
				local now = shutDoors()
				if doorsShut == nil then
					doorsShut = now
				end
				return now < (doorsShut :: number)
			end,
			skip = function()
				return shutDoors() == 0
			end,
		},
	}
	local function tick_()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			if last and (root.Position - last).Magnitude < 30 then
				moved += (root.Position - last).Magnitude
			end
			last = root.Position
		end
	end
	for i, s in steps do
		if s.skip and s.skip() then
			continue
		end
		count.Text = string.format("FIRST NIGHT  %d / %d", i, #steps)
		count.TextColor3 = EMBER
		stroke.Color = EMBER
		local t0 = os.clock()
		while not s.done() and os.clock() - t0 < SKIP_AFTER do
			gui.Enabled = player:GetAttribute("MenuOpen") ~= true and state:GetAttribute("RoundState") ~= "GameOver"
			text.Text = s.text()
			local target = if s.prompt then nearest(s.prompt) else nil
			marker.Adornee = if target then target.Parent :: any else nil
			marker.Enabled = target ~= nil
			tick_()
			task.wait(0.35)
		end
		marker.Enabled = false
		if s.done() then
			count.Text = "✓"
			count.TextColor3 = Color3.fromRGB(140, 220, 130)
			stroke.Color = Color3.fromRGB(140, 220, 130)
			task.wait(1.1)
		end
	end
	count.Text = "YOU'RE READY"
	text.Text = "Turn on the power, drink perks, forge your gun.  Survive."
	task.wait(6)
	for _, l in { count, text } do
		TweenService:Create(l, TweenInfo.new(0.8), { TextTransparency = 1 }):Play()
	end
	TweenService:Create(box, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
	task.wait(0.9)
	gui:Destroy()
end

return FirstNight
