--!strict
-- RoundStatus (client): one centred line under the top edge showing the round state from ReplicatedStorage.GameState (D-022):
--   Starting      "FIRST ROUND IN 4"
--   Active        "ZOMBIES LEFT 17"
--   Intermission  "NEXT ROUND IN 7"
--   GameOver      "GAME OVER - YOU SURVIVED 5 ROUNDS"
-- Hidden while the main menu is open. Presentation only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RoundConfig = require(Shared:WaitForChild("RoundConfig"))
local DifficultyConfig = require(Shared:WaitForChild("DifficultyConfig"))

local player = Players.LocalPlayer
local RoundStatus = {}
local started = false

local function text(folder: Instance): string
	local state = folder:GetAttribute("RoundState")
	local endsAt = folder:GetAttribute("RoundStateEnd")
	local left = if type(endsAt) == "number" and endsAt > 0
		then math.max(0, math.ceil(endsAt - Workspace:GetServerTimeNow()))
		else 0
	if state == "Starting" then
		return string.format("FIRST ROUND IN %d", left)
	elseif state == "Active" then
		if ReplicatedStorage:GetAttribute("StoryQuiet") == true then
			return "" -- D-139: there is nothing left to count
		end
		local zombies = folder:GetAttribute("ZombiesLeft")
		return if type(zombies) == "number" then string.format("ZOMBIES LEFT %d", zombies) else ""
	elseif state == "Intermission" then
		return string.format("NEXT ROUND IN %d", left)
	elseif state == "GameOver" then
		local reached = folder:GetAttribute("GameOverRound")
		local n = if type(reached) == "number" then reached else 0
		return string.format("GAME OVER - YOU SURVIVED %d ROUND%s", n, if n == 1 then "" else "S")
	end
	return ""
end

function RoundStatus.start()
	if started then
		return
	end
	started = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "RoundStatus"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, 0.06)
	label.Size = UDim2.fromScale(0.5, 0.04)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(230, 215, 200)
	label.TextStrokeTransparency = 0.4
	label.Text = ""
	label.Parent = gui
	-- D-094: a small difficulty tag above it (only when not Normal)
	local tag = Instance.new("TextLabel")
	tag.AnchorPoint = Vector2.new(0.5, 0)
	tag.Position = UDim2.fromScale(0.5, 0.035)
	tag.Size = UDim2.fromScale(0.2, 0.022)
	tag.BackgroundTransparency = 1
	tag.Font = Enum.Font.GothamBlack
	tag.TextScaled = true
	tag.TextStrokeTransparency = 0.4
	tag.Visible = false
	tag.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	local function showDifficulty()
		local preset = DifficultyConfig.logic.preset(ReplicatedStorage:GetAttribute(DifficultyConfig.ATTRIBUTE))
		tag.Text = string.upper(preset.name)
		tag.TextColor3 = if preset.id == "hard" then Color3.fromRGB(220, 40, 30) else Color3.fromRGB(110, 190, 120)
		tag.Visible = preset.id ~= "normal" and player:GetAttribute("MenuOpen") ~= true
	end
	showDifficulty()
	ReplicatedStorage:GetAttributeChangedSignal(DifficultyConfig.ATTRIBUTE):Connect(showDifficulty)
	player:GetAttributeChangedSignal("MenuOpen"):Connect(showDifficulty)

	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(RoundConfig.STATE_FOLDER, 30)
		if folder == nil then
			return
		end
		RunService.Heartbeat:Connect(function()
			local menuOpen = player:GetAttribute("MenuOpen") == true
			local t = if menuOpen then "" else text(folder :: Instance)
			label.Text = t
			label.Visible = t ~= ""
			label.TextColor3 = if folder:GetAttribute("RoundState") == "GameOver"
				then Color3.fromRGB(220, 40, 40)
				else Color3.fromRGB(230, 215, 200)
		end)
	end)
end

return RoundStatus
