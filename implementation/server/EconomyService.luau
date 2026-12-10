--!strict
-- EconomyService (server): points ("Blood", D-004) per player (architecture/game-systems.md EconomyService row, D-003;
-- built D-023). Research: research/economy/points-economy.md [DECOMP] STRONGLY SUPPORTED.
--   * every player starts each game with START_POINTS (also on join)
--   * DamageService.ZombieDamaged: a non-lethal damaging hit pays HIT_POINTS; the killing hit pays the kill event instead
--     (base + location bonus), exactly like the stock zombie_damage / death split
--   * points live on the server; the Player attribute "Points" is a read-only mirror for the HUD
--   * PointsAwarded (S->C unreliable, to the earner only): (amount: number, headshot: boolean) for the +points popup
-- API: award(player, amount, reason?), trySpend(player, cost) -> boolean, penalize(player, share), getPoints(player), resetAll().
-- Only server code calls these; no client remote can add or spend points.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local EconomyLogic = require(Shared:WaitForChild("EconomyLogic"))
local Signal = require(Shared:WaitForChild("Signal"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))

-- D-094: the difficulty picked with the map (Normal when none).
local DifficultyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DifficultyConfig"))
local function difficulty(): DifficultyConfig.Preset
	return DifficultyConfig.logic.preset(ReplicatedStorage:GetAttribute(DifficultyConfig.ATTRIBUTE))
end

local logic = EconomyLogic.new(EconomyConfig)

local EconomyService = {}
-- Fired as (player, newPoints, delta, reason) after every change.
EconomyService.Changed = Signal.new()

local initialised = false
local started = false
local points: { [Player]: number } = {}
-- D-132: points of players who left this game (by user id): they get them back if they rejoin it, never more.
local leftWith: { [number]: number } = {}
local connections: { any } = {} -- RBXScriptConnection or Signal connection
local awardedRemote: UnreliableRemoteEvent

local function set(player: Player, value: number, delta: number, reason: string)
	points[player] = value
	player:SetAttribute(EconomyConfig.POINTS_ATTRIBUTE, value)
	EconomyService.Changed.fire(player, value, delta, reason)
end

function EconomyService.getPoints(player: Player): number
	return points[player] or 0
end

-- D-043: point multiplier hook (PowerupService: Bounty = x2 on every award, like BO3's zombie_point_scalar).
local pointScalar: ((player: Player) -> number)? = nil
function EconomyService.setPointScalar(fn: ((player: Player) -> number)?)
	pointScalar = fn
end

-- Adds points (positive amounts only; anything else is ignored). Returns the new total.
function EconomyService.award(player: Player, amount: number, reason: string?, headshot: boolean?): number
	if player.Parent == nil or type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return EconomyService.getPoints(player)
	end
	if pointScalar then
		local k = pointScalar(player)
		if type(k) == "number" and k == k and k > 0 and k < math.huge then
			amount = math.floor(amount * k + 0.5)
		end
	end
	local total = EconomyService.getPoints(player) + amount
	set(player, total, amount, reason or "award")
	awardedRemote:FireClient(player, amount, headshot == true)
	return total
end

-- Spends `cost` when the player can afford it. Returns true when paid.
function EconomyService.trySpend(player: Player, cost: number, reason: string?): boolean
	local current = EconomyService.getPoints(player)
	if not logic.canAfford(current, cost) then
		return false
	end
	set(player, current - cost, -cost, reason or "spend")
	return true
end

-- Takes `share` (0..1) of the player's points, rounded like player_reduce_points. Returns the amount lost.
function EconomyService.penalize(player: Player, share: number, reason: string?): number
	local current = EconomyService.getPoints(player)
	local lost = logic.penalty(current, share)
	if lost > 0 then
		set(player, current - lost, -lost, reason or "penalty")
	end
	return lost
end

-- Every player back to START_POINTS (new game).
function EconomyService.resetAll()
	table.clear(leftWith)
	for _, player in Players:GetPlayers() do
		set(player, difficulty().START_POINTS, 0, "reset")
	end
end

-- 2026-12-05 (gap step 15): kill points for kills that do not come through a gun hit (Forge rite effects).
function EconomyService.awardKill(player: Player, hitLocation: string?)
	if player.Parent == nil then
		return
	end
	EconomyService.award(player, logic.killPoints(hitLocation or "torso", false), "kill", false)
end

local function onDamaged(info: any)
	local player = info.attacker
	if typeof(player) ~= "Instance" or not player:IsA("Player") or player.Parent == nil then
		return
	end
	if type(info.amount) ~= "number" or info.amount <= 0 then
		return -- no damage, no points (stock zombie_damage)
	end
	if info.killed then
		local melee = info.damageType == "melee"
		EconomyService.award(player, logic.killPoints(info.hitLocation, melee), "kill", info.hitLocation == "head")
	else
		EconomyService.award(player, logic.hitPoints(), "hit", false)
	end
end

function EconomyService.init()
	if initialised then
		return
	end
	initialised = true
	local folder = ReplicatedStorage:FindFirstChild(EconomyConfig.REMOTES_FOLDER)
	if folder == nil then
		local f = Instance.new("Folder")
		f.Name = EconomyConfig.REMOTES_FOLDER
		f.Parent = ReplicatedStorage
		folder = f
	end
	local old = (folder :: Instance):FindFirstChild("PointsAwarded")
	if old then
		old:Destroy()
	end
	local remote = Instance.new("UnreliableRemoteEvent")
	remote.Name = "PointsAwarded"
	remote.Parent = folder
	awardedRemote = remote
end

function EconomyService.start()
	assert(initialised, "[EconomyService] start() called before init()")
	if started then
		return
	end
	started = true
	table.insert(connections, (DamageService.ZombieDamaged :: any).connect(onDamaged))
	local function join(player: Player)
		local state = ReplicatedStorage:FindFirstChild("GameState")
		local round = state and state:GetAttribute("Round")
		local start = logic.joinPoints(difficulty().START_POINTS, if type(round) == "number" then round else 0)
		set(player, leftWith[player.UserId] or start, 0, "join")
	end
	table.insert(connections, Players.PlayerAdded:Connect(join))
	for _, player in Players:GetPlayers() do
		join(player)
	end
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			leftWith[player.UserId] = points[player]
			points[player] = nil
		end)
	)
end

function EconomyService.stop()
	for _, c in connections do
		if typeof(c) == "RBXScriptConnection" then
			c:Disconnect()
		else
			(c :: any).disconnect()
		end
	end
	table.clear(connections)
	started = false
end

return EconomyService
