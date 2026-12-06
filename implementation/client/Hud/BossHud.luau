--!strict
-- BossHud (client, D-040): boss health bar (top centre) while GameState.BossActive, and the victory card + vote when
-- GameState.RoundState == "Victory". Presentation only: reads GameState attributes written by BossService / RoundService
-- and sends one intent, VictoryVote("continue" | "restart"). Original design (fire-and-blood HUD palette).
--   bar      boss name, a blood-red fill that trails a lighter "damage taken" fill, ENRAGED tag pulsing below half health
--   victory  "THE ZONE IS QUIET", rounds survived, two buttons with live vote counts and the countdown (RoundStateEnd)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HudConfig = require(script.Parent:WaitForChild("HudConfig"))
local Scoreboard = require(script.Parent:WaitForChild("Scoreboard")) -- D-101

local player = Players.LocalPlayer
local BossHud = {}
local started = false

local function label(
	parent: Instance,
	value: string,
	pos: UDim2,
	size: UDim2,
	color: Color3,
	font: Enum.Font
): TextLabel
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = pos
	l.Size = size
	l.BackgroundTransparency = 1
	l.Text = value
	l.TextScaled = true
	l.Font = font
	l.TextColor3 = color
	l.TextStrokeTransparency = 0.4
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string, pos: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = pos
	b.Size = UDim2.fromScale(0.22, 0.075)
	b.BackgroundColor3 = HudConfig.COLOR_PANEL
	b.BackgroundTransparency = 0.15
	b.AutoButtonColor = true
	b.Text = text
	b.TextScaled = true
	b.Font = Enum.Font.GothamBlack
	b.TextColor3 = HudConfig.COLOR_BONE
	b.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = b
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.2, 0)
	c.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.18, 0)
	pad.PaddingBottom = UDim.new(0.18, 0)
	pad.Parent = b
	return b
end

function BossHud.start()
	if started then
		return
	end
	started = true
	local state = ReplicatedStorage:WaitForChild("GameState", 30)
	if state == nil then
		return
	end
	local gs = state :: Instance

	-- health bar
	local barGui = Instance.new("ScreenGui")
	barGui.Name = "BossHud"
	barGui.ResetOnSpawn = false
	barGui.DisplayOrder = 4
	barGui.Enabled = false
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.fromScale(0.5, 0.07)
	frame.Size = UDim2.fromScale(0.42, 0.075)
	frame.BackgroundTransparency = 1
	frame.Parent = barGui
	local name = label(
		frame,
		"",
		UDim2.fromScale(0.5, 0.22),
		UDim2.fromScale(1, 0.44),
		HudConfig.COLOR_BONE,
		Enum.Font.GothamBlack
	)
	local back = Instance.new("Frame")
	back.AnchorPoint = Vector2.new(0.5, 0)
	back.Position = UDim2.fromScale(0.5, 0.5)
	back.Size = UDim2.fromScale(1, 0.26)
	back.BackgroundColor3 = HudConfig.COLOR_PANEL
	back.BackgroundTransparency = 0.2
	back.BorderSizePixel = 0
	back.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = HudConfig.COLOR_EMBER
	stroke.Thickness = 1.5
	stroke.Parent = back
	local trail = Instance.new("Frame")
	trail.Size = UDim2.fromScale(1, 1)
	trail.BackgroundColor3 = HudConfig.COLOR_GOLD
	trail.BorderSizePixel = 0
	trail.Parent = back
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = HudConfig.COLOR_BLOOD
	fill.BorderSizePixel = 0
	fill.Parent = back
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(HudConfig.COLOR_BLOOD, HudConfig.COLOR_BLOOD_BRIGHT)
	grad.Parent = fill
	local rage = label(
		frame,
		"ENRAGED",
		UDim2.fromScale(0.5, 0.92),
		UDim2.fromScale(0.3, 0.22),
		HudConfig.COLOR_FIRE,
		Enum.Font.GothamBold
	)
	barGui.Parent = player:WaitForChild("PlayerGui")

	-- victory card
	local winGui = Instance.new("ScreenGui")
	winGui.Name = "VictoryScreen"
	winGui.ResetOnSpawn = false
	winGui.IgnoreGuiInset = true
	winGui.DisplayOrder = 30
	winGui.Enabled = false
	local shade = Instance.new("Frame")
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.fromRGB(6, 10, 8)
	shade.BackgroundTransparency = 0.25
	shade.BorderSizePixel = 0
	shade.Parent = winGui
	local glow = Instance.new("UIGradient")
	glow.Color = ColorSequence.new(HudConfig.COLOR_RAD_DIM, Color3.fromRGB(6, 10, 8))
	glow.Rotation = 90
	glow.Parent = shade
	label(
		shade,
		"THE ZONE IS QUIET",
		UDim2.fromScale(0.5, 0.3),
		UDim2.fromScale(0.7, 0.11),
		HudConfig.COLOR_RAD,
		Enum.Font.GothamBlack
	)
	local sub = label(
		shade,
		"",
		UDim2.fromScale(0.5, 0.41),
		UDim2.fromScale(0.6, 0.05),
		HudConfig.COLOR_BONE,
		Enum.Font.GothamBold
	)
	local keep = button(shade, "KEEP GOING", UDim2.fromScale(0.37, 0.58), HudConfig.COLOR_RAD)
	local again = button(shade, "NEW GAME", UDim2.fromScale(0.63, 0.58), HudConfig.COLOR_EMBER)
	local timer =
		label(shade, "", UDim2.fromScale(0.5, 0.68), UDim2.fromScale(0.5, 0.04), HudConfig.COLOR_ASH, Enum.Font.Gotham)
	local board = Scoreboard.create(shade, UDim2.fromScale(0.5, 0.73), UDim2.fromScale(0.66, 0.24)) -- D-101
	local wasVictory = false
	winGui.Parent = player:WaitForChild("PlayerGui")

	local vote = gs:WaitForChild("VictoryVote", 10)
	local myVote: string? = nil
	local function send(choice: string)
		myVote = choice
		if vote and vote:IsA("RemoteEvent") then
			vote:FireServer(choice)
		end
	end
	keep.Activated:Connect(function()
		send("continue")
	end)
	again.Activated:Connect(function()
		send("restart")
	end)

	local shown = 1
	RunService.RenderStepped:Connect(function(dt: number)
		-- bar
		local active = gs:GetAttribute("BossActive") == true and player:GetAttribute("MenuOpen") ~= true
		barGui.Enabled = active
		if active then
			local hp = gs:GetAttribute("BossHealth")
			local max = gs:GetAttribute("BossMaxHealth")
			local frac = if type(hp) == "number"
					and type(max) == "number"
					and max > 0
				then math.clamp(hp / max, 0, 1)
				else 1
			fill.Size = UDim2.fromScale(frac, 1)
			shown = if shown < frac then frac else shown + (frac - shown) * math.min(1, dt * 3)
			trail.Size = UDim2.fromScale(shown, 1)
			local n = gs:GetAttribute("BossName")
			name.Text = if type(n) == "string" then n else "BOSS"
			local enraged = gs:GetAttribute("BossEnraged") == true
			rage.Visible = enraged
			rage.TextTransparency = if enraged then 0.3 + 0.3 * math.sin(os.clock() * 6) else 1
		else
			shown = 1
		end
		-- victory
		local victory = gs:GetAttribute("RoundState") == "Victory"
		winGui.Enabled = victory
		if victory and not wasVictory then
			board.refresh()
		end
		wasVictory = victory
		if not victory then
			myVote = nil
			return
		end
		local r = gs:GetAttribute("VictoryRound")
		sub.Text = string.format("You held the line for %s rounds.", tostring(r or "?"))
		local c, x = gs:GetAttribute("VoteContinue") or 0, gs:GetAttribute("VoteRestart") or 0
		keep.Text = string.format("KEEP GOING  (%d)%s", c, if myVote == "continue" then "  <" else "")
		again.Text = string.format("NEW GAME  (%d)%s", x, if myVote == "restart" then "  <" else "")
		local endsAt = gs:GetAttribute("RoundStateEnd")
		local left = if type(endsAt) == "number" then math.max(0, endsAt - Workspace:GetServerTimeNow()) else 0
		timer.Text = string.format("Vote: %d s  ·  a tie keeps the game going", math.ceil(left))
	end)
end

return BossHud
