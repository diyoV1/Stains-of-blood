--!strict
-- ZombieAIService: central fixed-tick AI for every live zombie (basic chase + melee; no barricade tearing yet).
-- Spec: architecture/game-systems.md (ZombieAIService row, D-003 central tick, APPROVED); go-ahead D-010;
-- D-005 PROVISIONAL (R6 Humanoid, cap 24, path recompute 1.0 s, AI tick 10 Hz).
-- Research: research/ai/zombie-ai.md (closest valid player by straight-line distance, speed tiers walk/run/sprint,
-- melee range, last-zombie sprint) [DECOMP] STRONGLY SUPPORTED, with the UQ-011 / UQ-017 / UQ-027 gaps flagged in Config.
-- Barricade rules: architecture/map-markers.md section 9.1 / 9.2.
--
-- Design ([ROBLOX]):
--   * ONE Heartbeat connection runs the AI at Config.ZOMBIE_AI_TICK_HZ over all registered zombies (no per-zombie
--     loops). Every tick runs under pcall; errors are warned (first few) and counted, never escape to the engine.
--   * Target = nearest living player by straight-line distance (no ignore list / points of interest yet).
--   * Movement: Humanoid:MoveTo along PathfindingService waypoints. Paths are recomputed by the pure RepathScheduler
--     (staggered, per-tick start budget, max in flight, fixed due grid). Every path is created with
--     Costs = { Barricade = math.huge } so chase paths never go through a window (map-markers.md 9.1).
--   * When the waypoints run out, the zombie steers straight at the target. With line of sight and
--     Config.ZOMBIE_PREFER_DIRECT_WHEN_LOS it does NOT force a repath (benchmark: forced repaths were ~2x scheduled).
--   * Window spawns (SpawnService record kind == "window"): scripted entry, no pathfinding goal through the window:
--     approach a free AttackSpot (flat MoveTo), tear boards there while any is closed (BarricadeService, D-026), then
--     MoveTo the RepairPoint, then normal chase. A timeout (never while tearing) falls back to chase.
--   * Melee: within Config.ZOMBIE_MELEE_RANGE_STUDS the zombie stops, faces the target and hits after a windup, then on
--     a cooldown. Damage goes through setDamageHook (PlayerStateService.damage, D-024; plain TakeDamage when no hook)
--     and the MeleeHit signal fires. Only LifeState "Alive" players are targets. Damage amount, windup and cooldown are UNKNOWN (UQ-011/017).
--   * Stuck: no flat progress for Config.ZOMBIE_STUCK_REPATH_SECONDS forces a repath; for
--     ZOMBIE_STUCK_DESPAWN_SECONDS the zombie is despawned via NPCService (a lost zombie: SpawnService credits the budget).
--   * Last-zombie sprint (UQ-027 PROVISIONAL HYPOTHESIS): in rounds ZOMBIE_LAST_SPRINT_MIN_ROUND..MAX_ROUND, once at most
--     ZOMBIE_LAST_SPRINT_REMAINING_MAX zombies remain to spawn, every living zombie is switched to the sprint tier
--     (sticky until it dies).
--
-- Lifecycle: init() (no yield) -> start() (connects SpawnService.Spawned, NPCService.Died/Despawned, Heartbeat).
-- Requires a loaded map (SpawnService / MapMarkers).

local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local RepathScheduler = require(Shared:WaitForChild("RepathScheduler"))
local RoundFormulas = require(Shared:WaitForChild("RoundFormulas"))
local Signal = require(Shared:WaitForChild("Signal"))
local Logic = require(Shared:WaitForChild("ZombieAILogic"))
local Lure = require(Shared:WaitForChild("LureConfig"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local BarricadeConfig =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("BarricadeConfig"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local SpawnService = require(script.Parent:WaitForChild("SpawnService"))

-- D-094: the difficulty picked with the map (Normal when none).
local DifficultyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DifficultyConfig"))
local function difficulty(): DifficultyConfig.Preset
	return DifficultyConfig.logic.preset(ReplicatedStorage:GetAttribute(DifficultyConfig.ATTRIBUTE))
end

type EntryState = {
	stage: Logic.EntryStage,
	barricadeId: string,
	spot: number?,
	startedAt: number,
	reachAt: number?, -- D-133: the swing through the window lands at this time
	nextTearAt: number?, -- D-026: next board pull while in the "tear" stage
}

type ZombieState = {
	id: number,
	handle: NPCService.ZombieHandle,
	rolledTier: Logic.Tier,
	forcedSprint: boolean,
	speed: number,
	entry: EntryState?,
	-- chase
	path: Path,
	blockedConnection: RBXScriptConnection,
	waypoints: { Vector3 },
	jumps: { boolean },
	waypointIndex: number,
	hasPath: boolean,
	inFlight: number?,
	targetPosition: Vector3?,
	stuck: Logic.Stuck,
	meleeReadyAt: number?,
	stunUntil: number?, -- 2026-12-05 knife stun: no attack before this time
	swingSignalledFor: number?, -- meleeReadyAt value whose windup was already announced
}

type BarricadeInfo = { spots: { Attachment }, repair: Attachment }

export type Stats = {
	ticks: number,
	tickErrors: number,
	pathStartsScheduled: number,
	pathStartsForced: number,
	pathStartsBlocked: number,
	pathSuccess: number,
	pathNoPath: number,
	pathErrors: number,
	stalePaths: number,
	directTicks: number,
	exhaustedTicks: number,
	exhaustedForced: number,
	meleeHits: number,
	stuckRepaths: number,
	stuckDespawns: number,
	entriesFinished: number,
	entriesTimedOut: number,
	forcedSprints: number,
}

local MAX_ERROR_WARNINGS = 5

local ZombieAIService = {}

-- Fired as (zombieId: number, player: Player, damage: number) for every melee hit that was applied.
ZombieAIService.MeleeHit = Signal.new()
-- Fired as (zombieId: number) once per attack cycle when its windup starts (presentation hook: NPCService plays the
-- attack animation from it). Does not affect timing or damage.
ZombieAIService.MeleeWindup = Signal.new()

local initialised = false
local started = false
local formulas: RoundFormulas.Formulas? = nil
local rng = Random.new()
local scheduler: RepathScheduler.Scheduler? = nil
local heartbeat: RBXScriptConnection? = nil
local connections: { { disconnect: () -> () } } = {}
local states: { [number]: ZombieState } = {}
local orphanPaths: { [number]: Path } = {} -- requestId -> Path of a removed zombie still computing
local barricades: { [string]: BarricadeInfo } = {}
local spotOwners: { [string]: { [number]: number } } = {} -- barricadeId -> spot index -> zombie id
local rayParams = RaycastParams.new()
local accumulator = 0
local registered = 0
local errorWarnings = 0

local stats: Stats = {
	ticks = 0,
	tickErrors = 0,
	pathStartsScheduled = 0,
	pathStartsForced = 0,
	pathStartsBlocked = 0,
	pathSuccess = 0,
	pathNoPath = 0,
	pathErrors = 0,
	stalePaths = 0,
	directTicks = 0,
	exhaustedTicks = 0,
	exhaustedForced = 0,
	meleeHits = 0,
	stuckRepaths = 0,
	stuckDespawns = 0,
	entriesFinished = 0,
	entriesTimedOut = 0,
	forcedSprints = 0,
}

local sprintParams: Logic.SprintParams = {
	minRound = Config.ZOMBIE_LAST_SPRINT_MIN_ROUND,
	maxRound = Config.ZOMBIE_LAST_SPRINT_MAX_ROUND,
	remainingMax = Config.ZOMBIE_LAST_SPRINT_REMAINING_MAX,
}
local meleeParams: Logic.MeleeParams = {
	range = Config.ZOMBIE_MELEE_RANGE_STUDS,
	windup = Config.ZOMBIE_MELEE_WINDUP,
	cooldown = Config.ZOMBIE_MELEE_COOLDOWN,
}
local stuckParams: Logic.StuckParams = {
	distance = Config.ZOMBIE_STUCK_DISTANCE,
	repathAfter = Config.ZOMBIE_STUCK_REPATH_SECONDS,
	despawnAfter = Config.ZOMBIE_STUCK_DESPAWN_SECONDS,
}

local SPEEDS: { [Logic.Tier]: number } = {
	walk = Config.ZOMBIE_WALK_SPEED,
	run = Config.ZOMBIE_RUN_SPEED,
	sprint = Config.ZOMBIE_SPRINT_SPEED,
}

local function sched(): RepathScheduler.Scheduler
	return assert(scheduler, "[ZombieAIService] used before init()")
end

local function flatDistance(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

local function stopMoving(state: ZombieState)
	state.handle.humanoid:MoveTo(state.handle.root.Position)
end

local function attrNumber(state: ZombieState, name: string, default: number): number
	local v = state.handle.model:GetAttribute(name)
	return if type(v) == "number" and v == v then v else default
end

local function applySpeed(state: ZombieState)
	-- D-040: SpeedMult attribute (the boss walks slower, faster when enraged)
	local speed = SPEEDS[Logic.effectiveTier(state.rolledTier, state.forcedSprint)] * attrNumber(state, "SpeedMult", 1)
	state.speed = speed
	state.handle.humanoid.WalkSpeed = speed
end

local damageHook: ((player: Player, amount: number) -> ())? = nil
-- D-026: BarricadeService (set by Main.server). Without it windows have no boards (old behaviour).
type BarricadeHooks = { closedCount: (barricadeId: string) -> number, tear: (barricadeId: string) -> () }
local barricadeHooks: BarricadeHooks? = nil

-- Targets ------------------------------------------------------------------------------------------------------

type Target = { player: Player, character: Model, humanoid: Humanoid, position: Vector3 }

-- Living players with a character whose LifeState is Alive (PlayerStateService, D-024).
local function gatherTargets(): ({ Target }, { Logic.Candidate })
	local targets: { Target } = {}
	local candidates: { Logic.Candidate } = {}
	for _, player in game:GetService("Players"):GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local life = player:GetAttribute("LifeState")
		local standing = life == nil or life == "Alive" -- D-024: Downed / Dead players are never targets
		if standing and character and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			local p = root.Position
			table.insert(targets, { player = player, character = character, humanoid = humanoid, position = p })
			table.insert(candidates, { x = p.X, y = p.Y, z = p.Z })
		end
	end
	return targets, candidates
end

-- Gap step 8 (2026-12-05): wailing lures (points of interest, GrenadeService through Main). A zombie within
-- LureConfig.ATTRACT_RADIUS of one goes to the nearest instead of a player and does not attack while it does (BO3:
-- a point of interest overrides the target and blocks melee — [DECOMP] STRONGLY SUPPORTED).
local lureKeys: { number } = {}
local lurePoints: { Lure.LurePoint } = {}

function ZombieAIService.addLure(key: number, position: Vector3)
	table.insert(lureKeys, key)
	table.insert(lurePoints, { x = position.X, y = position.Y, z = position.Z })
end

function ZombieAIService.removeLure(key: number)
	local i = table.find(lureKeys, key)
	if i then
		table.remove(lureKeys, i)
		table.remove(lurePoints, i)
	end
end

local function hasLineOfSight(from: Vector3, target: Target): boolean
	local hit = Workspace:Raycast(from, target.position - from, rayParams)
	return hit == nil or hit.Instance:IsDescendantOf(target.character)
end

-- Barricade / entry ----------------------------------------------------------------------------------------------

local function claimSpot(barricadeId: string, id: number): number?
	local owners = spotOwners[barricadeId]
	if owners == nil then
		owners = {}
		spotOwners[barricadeId] = owners
	end
	for i = 1, Config.BARRICADE_ATTACK_SPOTS do
		if owners[i] == nil then
			owners[i] = id
			return i
		end
	end
	return nil
end

local function releaseSpot(entry: EntryState, id: number)
	local owners = spotOwners[entry.barricadeId]
	if entry.spot ~= nil and owners ~= nil and owners[entry.spot] == id then
		owners[entry.spot] = nil
	end
	entry.spot = nil
end

-- Path scheduling --------------------------------------------------------------------------------------------------

local function addToScheduler(state: ZombieState, now: number)
	registered += 1
	local offset = RepathScheduler.staggerOffset(
		(registered - 1) % Config.ZOMBIE_AI_LIMIT + 1,
		Config.ZOMBIE_AI_LIMIT,
		Config.ZOMBIE_PATH_INTERVAL
	)
	sched().add(state.id, now + offset)
end

local function removeState(id: number)
	local state = states[id]
	if state == nil then
		return
	end
	states[id] = nil
	sched().remove(id)
	state.blockedConnection:Disconnect()
	if state.entry then
		releaseSpot(state.entry, id)
	end
	local requestId = state.inFlight
	if requestId ~= nil then
		-- ComputeAsync still running on this Path: destroy it when the call returns
		orphanPaths[requestId] = state.path
	else
		state.path:Destroy()
	end
end

local function onPathResult(
	id: number,
	requestId: number,
	status: "Success" | "NoPath" | "Error",
	waypoints: { Vector3 },
	jumps: { boolean }
)
	local fresh = sched().complete(requestId)
	local orphan = orphanPaths[requestId]
	if orphan then
		orphanPaths[requestId] = nil
		orphan:Destroy()
	end
	local state = states[id]
	if state and state.inFlight == requestId then
		state.inFlight = nil
	end
	if status == "Success" then
		stats.pathSuccess += 1
	elseif status == "NoPath" then
		stats.pathNoPath += 1
	else
		stats.pathErrors += 1
	end
	if not fresh or state == nil then
		stats.stalePaths += 1
		return
	end
	-- NoPath / Error: keep the old path
	if status == "Success" then
		state.waypoints = waypoints
		state.jumps = jumps
		state.waypointIndex = 1
		state.hasPath = true
	end
end

local function startPath(state: ZombieState, requestId: number, from: Vector3, to: Vector3)
	local path = state.path
	local id = state.id
	state.inFlight = requestId
	task.spawn(function()
		local ok, err = pcall(function()
			path:ComputeAsync(from, to)
		end)
		local status: "Success" | "NoPath" | "Error" = "Error"
		local waypoints: { Vector3 } = {}
		local jumps: { boolean } = {}
		if ok then
			if path.Status == Enum.PathStatus.Success then
				status = "Success"
				for _, wp in path:GetWaypoints() do
					table.insert(waypoints, wp.Position)
					table.insert(jumps, wp.Action == Enum.PathWaypointAction.Jump)
				end
			else
				status = "NoPath"
			end
		elseif errorWarnings < MAX_ERROR_WARNINGS then
			errorWarnings += 1
			warn("[ZombieAIService] ComputeAsync error: " .. tostring(err))
		end
		onPathResult(id, requestId, status, waypoints, jumps)
	end)
end

-- Per-zombie behaviours ----------------------------------------------------------------------------------------------

-- Returns the verdict of the stuck detector and acts on it. true when the zombie was despawned.
local function applyStuck(state: ZombieState, pos: Vector3, now: number): boolean
	if state.handle.root.Anchored then
		-- D-138: held still on purpose (a cutscene), not lost: it used to be despawned after 12 s
		Logic.resetStuck(state.stuck, pos.X, pos.Z, now)
		return false
	end
	local status = Logic.stepStuck(state.stuck, pos.X, pos.Z, now, stuckParams)
	if status == "repath" then
		stats.stuckRepaths += 1
		sched().requestNow(state.id, "forced")
	elseif status == "despawn" then
		stats.stuckDespawns += 1
		warn(
			string.format(
				"[ZombieAIService] zombie %d stuck for %.0f s: despawning",
				state.id,
				stuckParams.despawnAfter
			)
		)
		NPCService.despawn(state.id)
		return true
	end
	return false
end

local function finishEntry(state: ZombieState, now: number, timedOut: boolean)
	local entry = state.entry
	if entry then
		releaseSpot(entry, state.id)
	end
	state.entry = nil
	if timedOut then
		stats.entriesTimedOut += 1
	else
		stats.entriesFinished += 1
	end
	Logic.resetStuck(state.stuck, state.handle.root.Position.X, state.handle.root.Position.Z, now)
	addToScheduler(state, now)
end

local function faceTarget(root: BasePart, target: Vector3)
	local pos = root.Position
	local flat = Vector3.new(target.X, pos.Y, target.Z)
	if (flat - pos).Magnitude > 0.05 then
		root.CFrame = CFrame.lookAt(pos, flat)
	end
end

-- One zombie hit on a player.
local function strike(state: ZombieState, target: Target)
	local damage = Config.ZOMBIE_MELEE_DAMAGE * attrNumber(state, "DamageMult", 1) -- D-040
	-- UI pass 2026-12-04: the client HitDirection arc points at the attacker
	target.player:SetAttribute("HitFrom", state.handle.root.Position)
	target.player:SetAttribute("HitFromCount", ((target.player:GetAttribute("HitFromCount") :: number?) or 0) + 1)
	if damageHook then
		damageHook(target.player, damage) -- PlayerStateService.damage: a fatal hit downs the player (D-024)
	else
		target.humanoid:TakeDamage(damage)
	end
	stats.meleeHits += 1
	ZombieAIService.MeleeHit.fire(state.id, target.player, damage)
end

-- D-133: a player standing right at a boarded window (inside), close to the zombie: the one it can reach.
local function reachable(pos: Vector3, repair: Vector3, targets: { Target }, candidates: { Logic.Candidate }): Target?
	local index, distance = Logic.nearestTarget(pos.X, pos.Y, pos.Z, candidates)
	local target = if index then targets[index] else nil
	if target == nil or distance == nil or distance > BarricadeConfig.REACH_RANGE then
		return nil
	end
	return if (target.position - repair).Magnitude <= BarricadeConfig.REACH_WINDOW then target else nil
end

local function tickEntry(
	state: ZombieState,
	entry: EntryState,
	now: number,
	targets: { Target },
	candidates: { Logic.Candidate }
)
	local root = state.handle.root
	local pos = root.Position
	-- Map pass 2026-12-04 (stuck-zombie fix): once through the window, a player standing at the repair point blocked the
	-- zombie (it had to reach that point before it could attack) and it was despawned after 12 s. Now the climb-in ends
	-- as soon as a player is within melee range, so the zombie attacks.
	if entry.stage == "through" then
		local index, distance = Logic.nearestTarget(pos.X, pos.Y, pos.Z, candidates)
		if index and distance and distance <= Config.ZOMBIE_MELEE_RANGE_STUDS + 1 then
			finishEntry(state, now, false)
			return
		end
	end
	if now - entry.startedAt > Config.ZOMBIE_ENTRY_TIMEOUT then
		finishEntry(state, now, true)
		return
	end
	local info = barricades[entry.barricadeId]
	local boardsLeft = if barricadeHooks then barricadeHooks.closedCount(entry.barricadeId) else 0
	if entry.stage == "tear" then
		if Logic.advanceEntry("tear", 0, 0, boardsLeft) == "tear" then
			-- D-026: stand at the spot and pull one board every TEAR_INTERVAL; tearing counts as progress (no timeout)
			stopMoving(state)
			faceTarget(root, info.repair.WorldPosition)
			Logic.resetStuck(state.stuck, pos.X, pos.Z, now)
			entry.startedAt = now
			-- D-133: reach through the boards at someone standing in the window (BO3: 50 % per check)
			local stunned = state.stunUntil ~= nil and now < state.stunUntil
			if entry.reachAt and now >= entry.reachAt then
				entry.reachAt = nil
				local victim = reachable(pos, info.repair.WorldPosition, targets, candidates)
				if victim and not stunned then
					strike(state, victim)
				end
			end
			if now >= (entry.nextTearAt or 0) then
				entry.nextTearAt = now + BarricadeConfig.TEAR_INTERVAL
				if
					not stunned
					and reachable(pos, info.repair.WorldPosition, targets, candidates)
					and math.random() < BarricadeConfig.REACH_CHANCE
				then
					entry.reachAt = now + Config.ZOMBIE_MELEE_WINDUP
					ZombieAIService.MeleeWindup.fire(state.id)
					return
				end
				if barricadeHooks then
					barricadeHooks.tear(entry.barricadeId)
				end
			end
			return
		end
		entry.stage = "through"
		releaseSpot(entry, state.id)
	end
	local goal: Vector3
	if entry.stage == "approach" then
		if entry.spot == nil then
			entry.spot = claimSpot(entry.barricadeId, state.id)
		end
		if entry.spot == nil then
			-- every attack spot taken: wait where we are (waiting in line is not a timeout: keep the entry timer fresh)
			stopMoving(state)
			Logic.resetStuck(state.stuck, pos.X, pos.Z, now)
			entry.startedAt = now
			return
		end
		goal = info.spots[entry.spot].WorldPosition
	else
		goal = info.repair.WorldPosition
	end
	local next = Logic.advanceEntry(entry.stage, flatDistance(pos, goal), Config.ZOMBIE_ENTRY_REACHED_STUDS, boardsLeft)
	if next ~= entry.stage then
		entry.stage = next
		if next == "tear" then
			-- the first board comes off one interval after arriving (the grab)
			entry.nextTearAt = now + BarricadeConfig.TEAR_INTERVAL
			stopMoving(state)
			return
		elseif next == "through" then
			releaseSpot(entry, state.id)
			goal = info.repair.WorldPosition
		elseif next == "done" then
			finishEntry(state, now, false)
			return
		end
	end
	state.handle.humanoid:MoveTo(goal)
	applyStuck(state, pos, now)
end

-- Walks the zombie toward `goal` along its path (direct when it has none). `target` (a player) allows the
-- line-of-sight repath check when the path ran out; nil for a lure.
local function followGoal(state: ZombieState, pos: Vector3, goal: Vector3, target: Target?, now: number)
	local humanoid = state.handle.humanoid
	-- advance past reached waypoints
	local waypoints = state.waypoints
	local waypointIndex = state.waypointIndex
	while
		waypointIndex <= #waypoints
		and flatDistance(pos, waypoints[waypointIndex]) <= Config.ZOMBIE_WAYPOINT_REACHED_STUDS
	do
		waypointIndex += 1
	end
	state.waypointIndex = waypointIndex

	local mode = Logic.steerMode(state.hasPath, waypointIndex, #waypoints)
	if mode == "follow" then
		humanoid:MoveTo(waypoints[waypointIndex])
		if state.jumps[waypointIndex] then
			humanoid.Jump = true
		end
	else
		humanoid:MoveTo(goal)
		stats.directTicks += 1
		if mode == "exhausted" then
			stats.exhaustedTicks += 1
			local sees = if target then hasLineOfSight(pos, target) else true
			if Logic.exhaustedNeedsRepath(sees, Config.ZOMBIE_PREFER_DIRECT_WHEN_LOS) then
				stats.exhaustedForced += 1
				sched().requestNow(state.id, "forced")
			end
		end
	end

	applyStuck(state, pos, now)
end

local function tickChase(state: ZombieState, now: number, targets: { Target }, candidates: { Logic.Candidate })
	local handle = state.handle
	local root = handle.root
	local pos = root.Position

	local lureIndex = if #lurePoints > 0
		then Lure.logic.pick(pos.X, pos.Y, pos.Z, lurePoints, Lure.config.ATTRACT_RADIUS)
		else nil
	if lureIndex then
		local l = lurePoints[lureIndex]
		local goal = Vector3.new(l.x, l.y, l.z)
		state.targetPosition = goal
		state.meleeReadyAt = nil
		if flatDistance(pos, goal) <= Lure.config.ARRIVE_DISTANCE then
			stopMoving(state)
			faceTarget(root, goal)
			Logic.resetStuck(state.stuck, pos.X, pos.Z, now)
			return
		end
		followGoal(state, pos, goal, nil, now)
		return
	end

	local index, distance = Logic.nearestTarget(pos.X, pos.Y, pos.Z, candidates)
	local target = if index then targets[index] else nil
	if target == nil then
		state.targetPosition = nil
		state.meleeReadyAt = nil
		stopMoving(state)
		Logic.resetStuck(state.stuck, pos.X, pos.Z, now)
		return
	end
	state.targetPosition = target.position

	local inRange = distance <= meleeParams.range + attrNumber(state, "ReachBonus", 0) -- D-040: big boss reach
	local fire, readyAt = Logic.meleeStep(inRange, now, state.meleeReadyAt, meleeParams)
	-- knife stun (owner 2026-12-05): a cut zombie cannot hit you until the knife is put away; then a full wind-up
	if state.stunUntil and now < state.stunUntil then
		fire = false
		readyAt = if inRange then state.stunUntil + meleeParams.windup else nil
	end
	state.meleeReadyAt = readyAt
	if readyAt ~= nil and state.swingSignalledFor ~= readyAt and readyAt - now <= meleeParams.windup + 1e-6 then
		state.swingSignalledFor = readyAt
		ZombieAIService.MeleeWindup.fire(state.id)
	end
	if inRange then
		stopMoving(state)
		faceTarget(root, target.position)
		Logic.resetStuck(state.stuck, pos.X, pos.Z, now)
		if fire then
			strike(state, target)
		end
		return
	end

	followGoal(state, pos, target.position, target, now)
end

-- Tick ---------------------------------------------------------------------------------------------------------------

local function runTick()
	local now = os.clock()
	stats.ticks += 1

	local aliveCount = 0
	for id in states do
		if NPCService.isAlive(id) then
			aliveCount += 1
		end
	end
	local forceSprint = SpawnService.isRoundActive()
		and Logic.shouldForceSprint(SpawnService.getRound(), SpawnService.getRemaining(), sprintParams, aliveCount)
	local targets, candidates = gatherTargets()

	for id, state in states do
		local handle = state.handle
		if handle.root.Parent == nil or not NPCService.isAlive(id) then
			removeState(id)
			continue
		end
		if forceSprint and not state.forcedSprint then
			state.forcedSprint = true
			stats.forcedSprints += 1
			applySpeed(state)
		end
		local entry = state.entry
		if entry then
			tickEntry(state, entry, now, targets, candidates)
		else
			tickChase(state, now, targets, candidates)
		end
	end

	-- path starts allowed by the budget
	local s = sched()
	for _, start in s.tick(now) do
		local state = states[start.id]
		local targetPosition = state and state.targetPosition
		if state == nil or targetPosition == nil then
			-- nothing to path to: release the slot; the zombie is re-queued after one interval
			s.complete(start.requestId)
		else
			if start.kind == "scheduled" then
				stats.pathStartsScheduled += 1
			elseif start.kind == "forced" then
				stats.pathStartsForced += 1
			else
				stats.pathStartsBlocked += 1
			end
			startPath(state, start.requestId, state.handle.root.Position, targetPosition)
		end
	end
end

local function onHeartbeat(dt: number)
	accumulator += dt
	local period = 1 / Config.ZOMBIE_AI_TICK_HZ
	if accumulator < period then
		return
	end
	accumulator -= period
	if accumulator > period then
		accumulator = 0 -- long frame: do not run catch-up ticks
	end
	local ok, err = pcall(runTick)
	if not ok then
		stats.tickErrors += 1
		if errorWarnings < MAX_ERROR_WARNINGS then
			errorWarnings += 1
			warn("[ZombieAIService] error in AI tick: " .. tostring(err))
		end
	end
end

-- Registration -----------------------------------------------------------------------------------------------------------

local function register(handle: NPCService.ZombieHandle, spawn: any)
	local id = handle.id
	if states[id] ~= nil then
		return
	end
	local now = os.clock()
	local f = assert(formulas, "[ZombieAIService] used before init()")
	local tier = f.rollSpeedTier(
		DifficultyConfig.logic.speedRound(handle.round, difficulty()),
		function(min: number, max: number): number
			return rng:NextInteger(min, max)
		end
	)

	local path = PathfindingService:CreatePath({
		AgentRadius = Config.ZOMBIE_PATH_AGENT_RADIUS,
		AgentHeight = Config.ZOMBIE_PATH_AGENT_HEIGHT,
		AgentCanJump = true,
		Costs = { Barricade = math.huge },
	})
	local pos = handle.root.Position
	local state: ZombieState
	state = {
		id = id,
		handle = handle,
		rolledTier = tier,
		forcedSprint = handle.model:GetAttribute("ForceSprint") == true, -- D-044 Sprinter (set by VariantService)
		speed = 0,
		entry = nil,
		path = path,
		blockedConnection = path.Blocked:Connect(function(blockedIndex: number)
			-- only blocks AHEAD of the agent trigger a recompute
			if state.hasPath and blockedIndex >= state.waypointIndex then
				sched().requestNow(id, "blocked")
			end
		end),
		waypoints = {},
		jumps = {},
		waypointIndex = 1,
		hasPath = false,
		inFlight = nil,
		targetPosition = nil,
		stuck = Logic.newStuck(pos.X, pos.Z, now),
		meleeReadyAt = nil,
		stunUntil = nil,
		swingSignalledFor = nil,
	}
	applySpeed(state)
	states[id] = state

	local barricadeId = if spawn and spawn.kind == "window" then spawn.barricadeId else nil
	if barricadeId ~= nil and barricades[barricadeId] ~= nil then
		state.entry = { stage = "approach", barricadeId = barricadeId, spot = nil, startedAt = now }
	else
		addToScheduler(state, now)
	end
end

-- Lifecycle ------------------------------------------------------------------------------------------------------------

-- D-024: the server routes zombie melee damage through PlayerStateService (set by Main.server).
-- D-026: board state for window entries (BarricadeService, set by Main.server).
function ZombieAIService.setBarricadeHooks(hooks: BarricadeHooks?)
	barricadeHooks = hooks
end

function ZombieAIService.setDamageHook(fn: ((player: Player, amount: number) -> ())?)
	damageHook = fn
end

function ZombieAIService.init()
	if initialised then
		return
	end
	initialised = true
	assert(MapMarkers.hasMap(), "[ZombieAIService] init() requires a loaded map")
	formulas = RoundFormulas.new(Config)
	scheduler = RepathScheduler.new({
		interval = Config.ZOMBIE_PATH_INTERVAL,
		maxStartsPerTick = Config.ZOMBIE_PATH_MAX_STARTS_PER_TICK,
		maxInFlight = Config.ZOMBIE_PATH_MAX_IN_FLIGHT,
	})
	for _, b in MapMarkers.getBarricades() do
		local frame = (b.ref :: Model).PrimaryPart
		local repair = frame and frame:FindFirstChild("RepairPoint")
		local spots: { Attachment } = {}
		for i = 1, Config.BARRICADE_ATTACK_SPOTS do
			local spot = frame and frame:FindFirstChild("AttackSpot" .. tostring(i))
			if spot and spot:IsA("Attachment") then
				table.insert(spots, spot)
			end
		end
		if frame and repair and repair:IsA("Attachment") and #spots == Config.BARRICADE_ATTACK_SPOTS then
			barricades[b.barricadeId] = { spots = spots, repair = repair }
		else
			warn(
				"[ZombieAIService] barricade "
					.. b.barricadeId
					.. " has no usable RepairPoint/AttackSpots: window entry disabled"
			)
		end
	end
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local zombies = Workspace:FindFirstChild("Zombies")
	rayParams.FilterDescendantsInstances = if zombies then { zombies } else {}
end

function ZombieAIService.start()
	assert(initialised, "[ZombieAIService] start() called before init()")
	if started then
		return
	end
	started = true
	table.insert(connections, SpawnService.Spawned.connect(register))
	table.insert(connections, ZombieAIService.MeleeWindup.connect(NPCService.playAttack))
	table.insert(
		connections,
		NPCService.Died.connect(function(id: number)
			removeState(id)
		end)
	)
	table.insert(
		connections,
		NPCService.Despawned.connect(function(id: number)
			removeState(id)
		end)
	)
	heartbeat = RunService.Heartbeat:Connect(onHeartbeat)
end

-- Stops the AI and drops all zombie state (zombies stay in play; NPCService owns them).
function ZombieAIService.stop()
	if heartbeat then
		heartbeat:Disconnect()
		heartbeat = nil
	end
	for _, c in connections do
		c.disconnect()
	end
	table.clear(connections)
	for id in states do
		removeState(id)
	end
	started = false
end

-- Diagnostics ------------------------------------------------------------------------------------------------------------

function ZombieAIService.count(): number
	local n = 0
	for _ in states do
		n += 1
	end
	return n
end

-- "entry:<stage>" or "chase" for a zombie under AI control, else nil.
function ZombieAIService.getMode(id: number): string?
	local state = states[id]
	if state == nil then
		return nil
	end
	return if state.entry then "entry:" .. state.entry.stage else "chase"
end

-- Current WalkSpeed tier name and speed (after the last-zombie sprint rule), else nil.
function ZombieAIService.getSpeed(id: number): (string?, number?)
	local state = states[id]
	if state == nil then
		return nil, nil
	end
	return Logic.effectiveTier(state.rolledTier, state.forcedSprint), state.speed
end

-- Headshot stagger (D-020): the zombie moves at speed x mult for `seconds`, then its normal speed returns (unless its speed
-- tier changed meanwhile, which re-applies the speed anyway). No-op for ids not under AI control.
function ZombieAIService.stagger(id: number, seconds: number, mult: number)
	local state = states[id]
	if state == nil or seconds <= 0 then
		return
	end
	state.handle.humanoid.WalkSpeed = state.speed * mult
	task.delay(seconds, function()
		if states[id] == state and state.handle.humanoid.Parent then
			state.handle.humanoid.WalkSpeed = state.speed
		end
	end)
end

-- Knife stun (owner 2026-12-05): no attack for `seconds`, and the next one needs a full wind-up after it; the zombie
-- also slows (flinch). No-op for ids not under AI control.
function ZombieAIService.stun(id: number, seconds: number, speedMult: number)
	local state = states[id]
	if state == nil or seconds <= 0 then
		return
	end
	local untilT = os.clock() + seconds
	state.stunUntil = math.max(state.stunUntil or 0, untilT)
	state.meleeReadyAt = nil
	ZombieAIService.stagger(id, seconds, speedMult)
end

-- D-040: re-reads the SpeedMult attribute now (the boss enrages mid-fight).
-- D-092: stop driving this zombie (the ritual boss is moved by RitualService). It stays alive in NPCService.
function ZombieAIService.release(id: number)
	removeState(id)
end

function ZombieAIService.refreshSpeed(id: number)
	local state = states[id]
	if state then
		applySpeed(state)
	end
end

function ZombieAIService.getStats(): Stats
	return table.clone(stats)
end

return ZombieAIService
