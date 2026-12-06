--!strict
-- GuideHud (client, gap step 21, 2026-12-05): the "next goal" line under the round status and, for new players
-- (fewer than GuideConfig.NEW_PLAYER_GAMES saved games), one-time hints at key moments. Rules in GuideConfig.
-- Reads only replicated attributes (GameState, the player's own). Presentation only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Guide = require(Shared:WaitForChild("GuideConfig"))
local PerkLogic = require(Shared:WaitForChild("PerkLogic"))
local ShieldConfig = require(Shared:WaitForChild("ShieldConfig")).config
local Profile = require(Shared:WaitForChild("ProfileConfig")).config

local GuideHud = {}
local started = false

local SLOTS = { "Slot1Id", "Slot2Id", "Slot3Id" }

local function text(parent: Instance, y: number, h: number, size: number): TextLabel
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.fromScale(0.5, y)
	l.Size = UDim2.fromScale(0.6, h)
	l.BackgroundTransparency = 1
	l.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
	l.TextScaled = true
	l.TextColor3 = Color3.fromRGB(225, 210, 195)
	l.TextStrokeTransparency = 0.4
	l.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = l
	return l
end

function GuideHud.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Guide"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 3
	gui.Parent = player:WaitForChild("PlayerGui")
	local goal = text(gui, 0.105, 0.026, 18) -- just under RoundStatus (0.06 + 0.04)
	goal.TextTransparency = 0.15
	local hint = text(gui, 0.835, 0.034, 22) -- D-116: tips bottom-centre, off the aim point
	hint.TextColor3 = Color3.fromRGB(255, 215, 150)
	hint.TextTransparency = 1
	hint.TextStrokeTransparency = 1

	local function state(): Instance?
		return ReplicatedStorage:FindFirstChild("GameState")
	end

	local function situation(): Guide.Situation
		local s = state()
		local guns, forged = 0, false
		for _, a in SLOTS do
			local id = player:GetAttribute(a)
			if type(id) == "string" then
				guns += 1
				if string.sub(id, -7) == "_forged" then
					forged = true
				end
			end
		end
		local points = player:GetAttribute("Points")
		local power = s and s:GetAttribute("PowerOn")
		local round = s and s:GetAttribute("Round")
		local parts = s and s:GetAttribute(ShieldConfig.PARTS_ATTRIBUTE)
		local lid = player:GetAttribute(ShieldConfig.HEALTH_ATTRIBUTE)
		return {
			guns = guns,
			points = if type(points) == "number" then points else 0,
			powerKnown = type(power) == "boolean",
			powerOn = power == true,
			perks = #PerkLogic.decode(player:GetAttribute("Perks")),
			shieldParts = if type(parts) == "number" then parts else nil,
			shieldBuilt = s ~= nil and s:GetAttribute(ShieldConfig.BUILT_ATTRIBUTE) == true,
			hasShield = type(lid) == "number" and lid > 0,
			forged = forged,
			round = if type(round) == "number" then round else 0,
		}
	end

	-- hints: once each per session, new players only
	local shown: { [string]: boolean } = {}
	local token = 0
	local function newPlayer(): boolean
		local games = player:GetAttribute(Profile.ATTRIBUTE_PREFIX .. "Games")
		return type(games) ~= "number" or games < Guide.NEW_PLAYER_GAMES
	end
	local function showHint(id: string)
		if shown[id] or not newPlayer() or player:GetAttribute("MenuOpen") == true then
			return
		end
		local t = (Guide.HINTS :: any)[id]
		if type(t) ~= "string" then
			return
		end
		shown[id] = true
		token += 1
		local my = token
		hint.Text = t
		hint.TextTransparency = 0
		hint.TextStrokeTransparency = 0.4
		task.delay(Guide.HINT_TIME, function()
			if my == token then
				TweenService:Create(hint, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
		end)
	end

	task.spawn(function()
		while true do
			task.wait(0.5)
			local menu = player:GetAttribute("MenuOpen") == true
			local sit = situation()
			goal.Visible = not menu
			-- D-107 STORY mode: the story's goal replaces the generic one
			local story = ReplicatedStorage:FindFirstChild("Story")
			local storyGoal = story and story:GetAttribute("Goal")
			if type(storyGoal) == "string" and story and story:GetAttribute("Done") ~= true then
				goal.Text = "STORY: " .. storyGoal
				goal.TextColor3 = Color3.fromRGB(255, 120, 100)
			else
				goal.Text = Guide.logic.nextGoal(sit)
				goal.TextColor3 = Color3.fromRGB(225, 210, 195)
			end
			if sit.round >= 1 then
				showHint("round1")
			end
			if sit.points >= 500 and sit.guns < 2 then
				showHint("points500")
			end
			if sit.round >= 3 and sit.powerKnown and not sit.powerOn then
				showHint("round3")
			end
			if sit.round >= 4 and sit.shieldParts ~= nil and not sit.shieldBuilt then
				showHint("shield")
			end
			if sit.round >= 2 and sit.guns >= 2 and sit.points >= 950 then
				showHint("box")
			end
			if player:GetAttribute("LifeState") == "Downed" then
				showHint("downed")
			end
		end
	end)
end

return GuideHud
