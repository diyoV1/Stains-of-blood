--!strict
-- GameSounds (client, 2026-12-06): the one-shot game sounds that only need what is already replicated (SoundConfig.MISC).
--   groans      every GROAN_MIN..GROAN_MAX s a random zombie within GROAN_RANGE groans (3D, lowered pitch)
--   hurt        the local character loses HURT_MIN+ health
--   purchase    the local Points attribute drops (a buy)
--   round       GameState.Round changes to a new round number: a bell
--   game over   GameState.GameOverRound is set; victory: GameState.VictoryRound
--   UI clicks   any in-game GuiButton outside the main menu (the menu has its own sounds)
-- Box, forge and zombie attack sounds are played by the server (ArmoryService, NPCService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local RoundConfig = require(Shared:WaitForChild("RoundConfig"))

local GameSounds = {}

local GROAN_MIN, GROAN_MAX = 2.5, 6
local GROAN_RANGE = 70
local HURT_MIN = 5
local HURT_GAP = 0.35

local player = Players.LocalPlayer
local M = SoundConfig.MISC

local function play2d(id: string, volume: number, pitch: number?)
	if id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = pitch or 1
	s.TimePosition = SoundConfig.startOf(id)
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
	task.delay(15, function()
		s:Destroy()
	end)
end

local function play3d(id: string, at: BasePart, volume: number, pitch: number)
	if id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = pitch
	s.RollOffMaxDistance = GROAN_RANGE + 10
	s.Parent = at
	s:Play()
	task.delay(6, function()
		s:Destroy()
	end)
end

local function groans()
	while true do
		task.wait(GROAN_MIN + math.random() * (GROAN_MAX - GROAN_MIN))
		local folder = Workspace:FindFirstChild("Zombies")
		local character = player.Character
		local me = character and character:FindFirstChild("HumanoidRootPart")
		if folder and me and me:IsA("BasePart") then
			local near: { BasePart } = {}
			for _, m in folder:GetChildren() do
				local root = m:FindFirstChild("HumanoidRootPart")
				if
					root
					and root:IsA("BasePart")
					and m:GetAttribute("Health") ~= 0
					and (root.Position - me.Position).Magnitude <= GROAN_RANGE
				then
					table.insert(near, root)
				end
			end
			if #near > 0 then
				play3d(M.ZOMBIE_GROAN, near[math.random(1, #near)], 0.7, 0.7 + math.random() * 0.25)
			end
		end
	end
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if humanoid == nil then
		return
	end
	local last = humanoid.Health
	local lastAt = 0
	humanoid.HealthChanged:Connect(function(h: number)
		if last - h >= HURT_MIN and os.clock() - lastAt >= HURT_GAP and h > 0 then
			lastAt = os.clock()
			play2d(M.PLAYER_HURT, 0.6, 0.95 + math.random() * 0.1)
		end
		last = h
	end)
end

function GameSounds.start()
	task.spawn(groans)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
	player.CharacterAdded:Connect(watchCharacter)

	local points = player:GetAttribute("Points")
	player:GetAttributeChangedSignal("Points"):Connect(function()
		local now = player:GetAttribute("Points")
		if type(now) == "number" and type(points) == "number" and now < points then
			play2d(M.UI_PURCHASE, 0.5)
		end
		points = now
	end)

	task.spawn(function()
		local state = ReplicatedStorage:WaitForChild(RoundConfig.STATE_FOLDER, 86400)
		if state == nil then
			return
		end
		local round = state:GetAttribute("Round")
		state:GetAttributeChangedSignal("Round"):Connect(function()
			local r = state:GetAttribute("Round")
			if type(r) == "number" and r ~= round then
				play2d(M.ROUND_START, 0.8)
			end
			round = r
		end)
		state:GetAttributeChangedSignal("GameOverRound"):Connect(function()
			if state:GetAttribute("GameOverRound") ~= nil then
				play2d(M.GAME_OVER, 0.9)
			end
		end)
		state:GetAttributeChangedSignal("VictoryRound"):Connect(function()
			if state:GetAttribute("VictoryRound") ~= nil then
				play2d(M.VICTORY, 0.9)
			end
		end)
	end)

	-- UI clicks on in-game buttons (not the main menu: MenuSounds covers it)
	local gui = player:WaitForChild("PlayerGui")
	local function hook(d: Instance)
		if d:IsA("GuiButton") and not d:FindFirstAncestor("MainMenu") then
			d.Activated:Connect(function()
				play2d(M.UI_CLICK, 0.4)
			end)
		end
	end
	for _, d in gui:GetDescendants() do
		hook(d)
	end
	gui.DescendantAdded:Connect(hook)
end

return GameSounds
