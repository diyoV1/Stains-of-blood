--!strict
-- StatsService (D-050): per-game player stats for the player list and the game-over card.
-- Counts kills and headshot kills (DamageService.ZombieDamaged, player kills only), points earned
-- (EconomyService.Changed, positive deltas), downs and revives (hooked from Main: PlayerStateService signals).
-- Written as server-owned Player attributes Stat_<name> and as leaderstats Kills / Downs (Roblox player list).
-- Reset at the start of each game (Main: RoundService.GameStarted). Display only: nothing reads these back.
-- Gap step 20 (2026-12-05): StatsService.Changed (player, name, amount) fires on every add (ProfileService saves them).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Signal"))

local DamageService = require(script.Parent:WaitForChild("DamageService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))

local StatsService = {}

StatsService.NAMES = table.freeze({ "Kills", "Headshots", "Earned", "Downs", "Revives" })
StatsService.Changed = Signal.new() -- (player, name, amount)
local LEADERSTATS = table.freeze({ Kills = true, Downs = true }) -- shown in the player list
local PREFIX = "Stat_"

local started = false

local function setup(player: Player)
	local folder = player:FindFirstChild("leaderstats")
	if folder == nil then
		local f = Instance.new("Folder")
		f.Name = "leaderstats"
		f.Parent = player
		folder = f
	end
	for _, name in StatsService.NAMES do
		if player:GetAttribute(PREFIX .. name) == nil then
			player:SetAttribute(PREFIX .. name, 0)
		end
		if LEADERSTATS[name] and (folder :: Instance):FindFirstChild(name) == nil then
			local v = Instance.new("IntValue")
			v.Name = name
			v.Parent = folder
		end
	end
end

-- Adds `amount` to a player's stat.
function StatsService.add(player: Player, name: string, amount: number?)
	if player.Parent == nil then
		return
	end
	local current = player:GetAttribute(PREFIX .. name)
	local value = (if type(current) == "number" then current else 0) + (amount or 1)
	player:SetAttribute(PREFIX .. name, value)
	StatsService.Changed.fire(player, name, amount or 1)
	if LEADERSTATS[name] then
		local folder = player:FindFirstChild("leaderstats")
		local v = folder and folder:FindFirstChild(name)
		if v and v:IsA("IntValue") then
			v.Value = math.floor(value)
		end
	end
end

function StatsService.get(player: Player, name: string): number
	local v = player:GetAttribute(PREFIX .. name)
	return if type(v) == "number" then v else 0
end

-- New game: every stat back to 0.
function StatsService.resetGame()
	for _, player in Players:GetPlayers() do
		setup(player)
		for _, name in StatsService.NAMES do
			player:SetAttribute(PREFIX .. name, 0)
			local folder = player:FindFirstChild("leaderstats")
			local v = folder and folder:FindFirstChild(name)
			if v and v:IsA("IntValue") then
				v.Value = 0
			end
		end
	end
end

function StatsService.init() end

function StatsService.start()
	if started then
		return
	end
	started = true
	Players.PlayerAdded:Connect(setup)
	for _, player in Players:GetPlayers() do
		setup(player)
	end
	DamageService.ZombieDamaged.connect(function(info: any)
		local player = info.attacker
		if not info.killed or typeof(player) ~= "Instance" or not player:IsA("Player") then
			return
		end
		StatsService.add(player, "Kills")
		if info.hitLocation == "head" then
			StatsService.add(player, "Headshots")
		end
	end)
	EconomyService.Changed.connect(function(player: Player, _value: number, delta: number)
		if type(delta) == "number" and delta > 0 then
			StatsService.add(player, "Earned", delta)
		end
	end)
end

return StatsService
