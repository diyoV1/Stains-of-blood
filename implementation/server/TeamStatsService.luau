--!strict
-- TeamStatsService (server, gap step 19, owner go 2026-12-05): this game's numbers per player, as Player attributes the
-- team scoreboard reads (BO3 shows score, kills, downs, revives, headshots on its scoreboard [STOCK]):
--   Kills      a zombie died with this player as the source (NPCService.Died)
--   Headshots  the killing hit was a head hit (DamageService.ZombieDamaged)
--   Downs      PlayerStateService.Downed
--   Revives    PlayerStateService.Revived, counted for the reviver
-- A new game sets them all to 0. TeamStatsService.Changed fires (player, stat, by) for the saved stats (step 20).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Signal"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local PlayerStateService = require(script.Parent:WaitForChild("PlayerStateService"))

local TeamStatsService = {}
TeamStatsService.STATS = table.freeze({ "Kills", "Headshots", "Downs", "Revives" })
TeamStatsService.Changed = Signal.new() -- (player, stat, by)

local function add(player: Player, stat: string, by: number)
	if player.Parent == nil then
		return
	end
	local v = player:GetAttribute(stat)
	player:SetAttribute(stat, (if type(v) == "number" then v else 0) + by)
	TeamStatsService.Changed.fire(player, stat, by)
end

local function isPlayer(x: any): boolean
	return typeof(x) == "Instance" and x:IsA("Player")
end

function TeamStatsService.resetGame()
	for _, p in Players:GetPlayers() do
		for _, s in TeamStatsService.STATS do
			p:SetAttribute(s, 0)
		end
	end
end

function TeamStatsService.init() end

function TeamStatsService.start()
	NPCService.Died.connect(function(_id: number, source: any)
		if isPlayer(source) then
			add(source, "Kills", 1)
		end
	end)
	DamageService.ZombieDamaged.connect(function(info: any)
		if info.killed and info.hitLocation == "head" and isPlayer(info.attacker) then
			add(info.attacker, "Headshots", 1)
		end
	end)
	PlayerStateService.Downed.connect(function(player: Player)
		add(player, "Downs", 1)
	end)
	PlayerStateService.Revived.connect(function(_player: Player, reviver: any)
		if isPlayer(reviver) then
			add(reviver, "Revives", 1)
		end
	end)
	local function setup(p: Player)
		for _, s in TeamStatsService.STATS do
			if p:GetAttribute(s) == nil then
				p:SetAttribute(s, 0)
			end
		end
	end
	for _, p in Players:GetPlayers() do
		setup(p)
	end
	Players.PlayerAdded:Connect(setup)
end

return TeamStatsService
