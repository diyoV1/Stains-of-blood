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
local PowerupConfig = require(Shared:WaitForChild("PowerupConfig"))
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

-- D-133: a short slice of a long recording, 3D
local function slice3d(id: string, at: BasePart, volume: number, pitch: number, from: number, seconds: number)
	if id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = pitch
	s.TimePosition = from
	s.RollOffMaxDistance = GROAN_RANGE + 10
	s.Parent = at
	s:Play()
	task.delay(seconds, function()
		s:Destroy()
	end)
end

-- D-133: perk drinks, power-ups, the power switch and the wind under the map
local function perkCount(): number
	local raw = player:GetAttribute("Perks")
	return if type(raw) == "string" and raw ~= "" then #string.split(raw, ",") else 0
end

-- D-133: the map's own sound markers (Workspace.Map.Sounds)
local function mapSounds()
	local map = Workspace:WaitForChild("Map", 60)
	local folder = map and map:WaitForChild("Sounds", 10)
	local state = ReplicatedStorage:WaitForChild(RoundConfig.STATE_FOLDER, 60)
	if folder == nil or state == nil then
		return
	end
	for _, part in folder:GetDescendants() do
		local cue = part:IsA("BasePart") and part:GetAttribute("SoundCue")
		local def = if type(cue) == "string" then SoundConfig.CUES[cue] else nil
		if def == nil then
			continue
		end
		local s = Instance.new("Sound")
		s.SoundId = def.id
		s.PlaybackSpeed = def.pitch
		s.Volume = (part:GetAttribute("Volume") :: number?) or 0.4
		s.RollOffMaxDistance = (part:GetAttribute("Radius") :: number?) or 40
		s.RollOffMinDistance = 6
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.Parent = part
		if def.cue == "round" then
			state:GetAttributeChangedSignal("Round"):Connect(function()
				s:Play()
			end)
		elseif def.cue == "power" then
			s.Looped = true
			local function update()
				s.Playing = state:GetAttribute("PowerOn") == true
			end
			state:GetAttributeChangedSignal("PowerOn"):Connect(update)
			update()
		elseif def.every then
			local every = def.every
			task.spawn(function()
				while s.Parent do
					task.wait(every[1] + math.random() * (every[2] - every[1]))
					s:Play()
				end
			end)
		else
			s.Looped = true
			s:Play()
		end
	end
end

local function moreSounds()
	task.spawn(mapSounds)
	local perks = perkCount()
	player:GetAttributeChangedSignal("Perks"):Connect(function()
		local n = perkCount()
		if n > perks then
			play2d(M.PERK_DRINK, 0.7)
		end
		perks = n
	end)
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(PowerupConfig.REMOTES_FOLDER, 120)
		local grabbed = folder and folder:WaitForChild("Grabbed", 30)
		if grabbed and grabbed:IsA("RemoteEvent") then
			grabbed.OnClientEvent:Connect(function()
				play2d(M.POWERUP, 0.8, 1.1)
			end)
		end
	end)
	if ReplicatedStorage:GetAttribute("GameMode") ~= "Deathmatch" then
		local wind = Instance.new("Sound")
		wind.Name = "SoB_MapWind"
		wind.SoundId = M.AMBIENCE
		wind.Looped = true
		wind.Volume = 0.16
		wind.PlaybackSpeed = 0.9
		wind.Parent = SoundService
		wind:Play()
	end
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
				local root = near[math.random(1, #near)]
				local model = root.Parent
				if model and model:GetAttribute("Hound") == true then
					slice3d(M.HOUND_GROWL, root, 0.8, 0.75 + math.random() * 0.2, math.random() * 12, 2)
				else
					play3d(M.ZOMBIE_GROAN, root, 0.7, 0.7 + math.random() * 0.25)
				end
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
	moreSounds()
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
		local power = state:GetAttribute("PowerOn")
		state:GetAttributeChangedSignal("PowerOn"):Connect(function()
			local on = state:GetAttribute("PowerOn")
			if on == true and power ~= true then
				play2d(M.POWER_ON, 0.9)
			end
			power = on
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
