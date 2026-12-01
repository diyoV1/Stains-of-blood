--!strict
-- BenchAI: the central AI tick for the NPC benchmark (architecture/npc-benchmark.md §3, D-009; D-003 central loop).
-- One tick (called by Bench at AiTickHz from a single Heartbeat connection) does, per NPC:
--   1. Retarget: nearest target by straight-line distance (mirrors BO3 get_closest_valid_player,
--      [DECOMP] STRONGLY SUPPORTED, research/ai/zombie-ai.md; no ignore list / points of interest).
--   2. Melee stop: within MELEE_STOP_STUDS -> driver.stop() + face target (no damage).
--   3. Waypoint following (ChaseLogic.steerMode). With no path yet: steer straight at the target and
--      count a "no-path tick" (spec §6, T4). If the path ran out while the target is out of range: steer
--      straight, force a recompute and count an "exhausted tick" instead (QA-01; not a no-path tick).
--   4. Stuck tracking (moved < STUCK_DISTANCE in STUCK_WINDOW while out of melee range).
-- then starts the path recomputes allowed by RepathScheduler (counted by cause: scheduled / forced /
-- blocked). That is the AI decision part, timed as tickSeconds (T2, "Bench.AITick").
-- Housekeeping (respawns, spawning, churn, ownership sweep) runs after it and is timed separately as
-- housekeepingSeconds ("Bench.Housekeeping") so spawn cost does not inflate T2 (QA-07).
-- Both parts run under pcall: an error is counted (errorCount / tickErrors) and warned, and never
-- escapes to Bench's Heartbeat handler, so the phase machine keeps running (QA-12).
-- No per-NPC threads or loops; each ComputeAsync runs in its own task (PathWorker) because it yields.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.NpcBenchShared
local BenchTunables = require(Shared.BenchTunables)
local RepathScheduler = require(Shared.RepathScheduler)
local ChaseLogic = require(Shared.ChaseLogic)
local NpcFactory = require(script.Parent.NpcFactory)
local PathWorker = require(script.Parent.PathWorker)
local AnchoredDriver = require(script.Parent.drivers.AnchoredDriver)

type Settings = BenchTunables.Settings
type Npc = NpcFactory.Npc
type Factory = NpcFactory.Factory
type PathResult = PathWorker.PathResult

type NpcState = {
	id: number,
	npc: Npc,
	path: Path,
	blockedConnection: RBXScriptConnection,
	waypoints: { Vector3 },
	waypointIndex: number,
	hasPath: boolean,
	inFlightRequest: number?,
	targetPosition: Vector3?,
	anchorPosition: Vector3,
	anchorTime: number,
	stuckCounted: boolean,
}

export type Metrics = {
	tickSeconds: { number }, -- AI decision part only (T2)
	housekeepingSeconds: { number }, -- respawn/spawn/churn/ownership sweep (QA-07)
	queueSamples: { number }, -- queue length per tick BEFORE dispatch (QA-06)
	queueAfterSamples: { number }, -- queue length per tick after dispatch
	pathStarts: number,
	pathStartsScheduled: number,
	pathStartsForced: number,
	pathStartsBlocked: number,
	pathLatencies: { number },
	pathSuccess: number,
	pathNoPath: number,
	pathErrors: number,
	staleResults: number,
	blockedEvents: number,
	npcTicks: number,
	noPathTicks: number,
	exhaustedTicks: number,
	stuckEvents: number,
	respawnsStuck: number,
	respawnsFell: number,
	churns: number,
	ownershipChecks: number,
	ownershipViolations: number,
	npcSeconds: number,
	tickErrors: number,
}

export type Params = {
	settings: Settings,
	spawnPads: { Vector3 },
	factory: Factory,
	getTargets: () -> { Vector3 },
}

export type BenchAI = {
	tick: (now: number, dt: number) -> (),
	setMeasuring: (on: boolean) -> (),
	getMetrics: () -> Metrics,
	aliveCount: () -> number,
	-- errors caught inside tick since the bench started (warm-up included) (QA-12)
	errorCount: () -> number,
	maxStartsPerTick: number,
	destroy: () -> (),
}

local function newMetrics(): Metrics
	return {
		tickSeconds = {},
		housekeepingSeconds = {},
		queueSamples = {},
		queueAfterSamples = {},
		pathStarts = 0,
		pathStartsScheduled = 0,
		pathStartsForced = 0,
		pathStartsBlocked = 0,
		pathLatencies = {},
		pathSuccess = 0,
		pathNoPath = 0,
		pathErrors = 0,
		staleResults = 0,
		blockedEvents = 0,
		npcTicks = 0,
		noPathTicks = 0,
		exhaustedTicks = 0,
		stuckEvents = 0,
		respawnsStuck = 0,
		respawnsFell = 0,
		churns = 0,
		ownershipChecks = 0,
		ownershipViolations = 0,
		npcSeconds = 0,
		tickErrors = 0,
	}
end

local function flatDistance(a: Vector3, b: Vector3): number
	local dx = a.X - b.X
	local dz = a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- 3 x 3 grid of offsets inside a spawn pad so consecutive spawns do not stack.
local SPAWN_JITTER: { Vector3 } = {}
for gx = -1, 1 do
	for gz = -1, 1 do
		table.insert(SPAWN_JITTER, Vector3.new(gx * 2.5, 0, gz * 2.5))
	end
end

local MAX_ERROR_WARNINGS = 5

local BenchAI = {}

function BenchAI.new(params: Params): BenchAI
	local settings = params.settings
	local count = settings.count
	local interval = settings.repathInterval
	local maxStartsPerTick = RepathScheduler.defaultStartsPerTick(count, interval, settings.aiTickHz)
	local scheduler = RepathScheduler.new({
		interval = interval,
		maxStartsPerTick = maxStartsPerTick,
		maxInFlight = BenchTunables.MAX_PATHS_IN_FLIGHT,
	})
	local isAnchoredRig = settings.rig == "A"

	local metrics = newMetrics()
	local measuring = false
	local byId: { [number]: NpcState } = {}
	local alive: { NpcState } = {}
	local nextNpcId = 0
	local spawnCounter = 0
	-- pending spawns: stagger index (initial population) or 0 (respawn: path due immediately)
	local spawnQueue: { number } = {}
	local pathsToDestroy: { [number]: Path } = {} -- requestId -> Path of a despawned NPC
	local churnAccumulator = 0
	local nextOwnershipCheck = 0
	local errorWarnings = 0
	local tickErrorTotal = 0
	local tickErrorWarnings = 0
	local destroyed = false

	-- Profiler labels opened through these helpers are closed again if a stage errors (QA-12), so the
	-- MicroProfiler label stack stays balanced.
	local profileDepth = 0
	local function profileBegin(label: string)
		debug.profilebegin(label)
		profileDepth += 1
	end
	local function profileEnd()
		if profileDepth > 0 then
			profileDepth -= 1
			debug.profileend()
		end
	end
	local function recordTickError(stage: string, err: any)
		while profileDepth > 0 do
			profileEnd()
		end
		tickErrorTotal += 1
		if measuring then
			metrics.tickErrors += 1
		end
		if tickErrorWarnings < MAX_ERROR_WARNINGS then
			tickErrorWarnings += 1
			warn(string.format("[NpcBench] error in AI tick (%s): %s", stage, tostring(err)))
		end
	end

	for i = 1, count do
		table.insert(spawnQueue, i)
	end

	local function onPathResult(result: PathResult)
		local fresh = scheduler:complete(result.requestId)
		local orphan = pathsToDestroy[result.requestId]
		if orphan then
			pathsToDestroy[result.requestId] = nil
			orphan:Destroy()
		end
		local state = byId[result.npcId]
		if state and state.inFlightRequest == result.requestId then
			state.inFlightRequest = nil
		end
		if measuring then
			table.insert(metrics.pathLatencies, result.latency)
			if result.status == "Success" then
				metrics.pathSuccess += 1
			elseif result.status == "NoPath" then
				metrics.pathNoPath += 1
			else
				metrics.pathErrors += 1
			end
		end
		if result.status == "Error" and errorWarnings < MAX_ERROR_WARNINGS then
			errorWarnings += 1
			warn("[NpcBench] ComputeAsync error: " .. tostring(result.errorMessage))
		end
		if destroyed or not fresh or state == nil then
			if measuring then
				metrics.staleResults += 1
			end
			return
		end
		-- NoPath / Error: keep the old path (spec §3)
		if result.status == "Success" then
			state.waypoints = result.waypoints
			state.waypointIndex = 1
			state.hasPath = true
		end
	end

	local function spawnOne(now: number, staggerIndex: number)
		spawnCounter += 1
		local pads = params.spawnPads
		local pad = pads[(spawnCounter - 1) % #pads + 1]
		local jitterIndex = math.floor((spawnCounter - 1) / #pads) % #SPAWN_JITTER + 1
		local jitter = SPAWN_JITTER[jitterIndex]
		local position = pad + jitter
		local npc = params.factory.spawn(position, -position)

		nextNpcId += 1
		local id = nextNpcId
		local path = PathWorker.createPath()
		local state: NpcState
		local blockedConnection = path.Blocked:Connect(function(blockedIndex: number)
			-- only blocks AHEAD of the agent trigger a recompute (Creator pathfinding guide pattern)
			if state and state.hasPath and blockedIndex >= state.waypointIndex then
				scheduler:requestNow(id, "blocked")
				if measuring then
					metrics.blockedEvents += 1
				end
			end
		end)
		state = {
			id = id,
			npc = npc,
			path = path,
			blockedConnection = blockedConnection,
			waypoints = {},
			waypointIndex = 1,
			hasPath = false,
			inFlightRequest = nil,
			targetPosition = nil,
			anchorPosition = npc.driver.getPosition(),
			anchorTime = now,
			stuckCounted = false,
		}
		byId[id] = state
		table.insert(alive, state)
		local firstDue = now
		if staggerIndex > 0 then
			firstDue = now + RepathScheduler.staggerOffset(staggerIndex, count, interval)
		end
		scheduler:add(id, firstDue)
	end

	local function despawn(state: NpcState)
		byId[state.id] = nil
		local index = table.find(alive, state)
		if index then
			alive[index] = alive[#alive]
			alive[#alive] = nil
		end
		scheduler:remove(state.id)
		state.blockedConnection:Disconnect()
		state.npc.driver.destroy()
		state.npc.model:Destroy()
		local inFlight = state.inFlightRequest
		if inFlight then
			-- ComputeAsync still running on this Path: destroy it when the call returns
			pathsToDestroy[inFlight] = state.path
		else
			state.path:Destroy()
		end
	end

	-- spec: "destroyed and immediately respawned": the replacement is spawned later in the same
	-- tick (subject to SPAWN_PER_TICK) and its first path is due immediately
	local function respawn(state: NpcState)
		despawn(state)
		table.insert(spawnQueue, 0)
	end

	local function nearest(targets: { Vector3 }, pos: Vector3): (Vector3?, number)
		local best: Vector3? = nil
		local bestDist = math.huge
		for _, target in targets do
			local d = (target - pos).Magnitude
			if d < bestDist then
				bestDist = d
				best = target
			end
		end
		return best, bestDist
	end

	local function checkOwnership()
		for _, state in alive do
			if state.npc.unanchored then
				local root = state.npc.root
				if root:IsDescendantOf(Workspace) then
					metrics.ownershipChecks += 1
					if root:GetNetworkOwner() ~= nil then
						metrics.ownershipViolations += 1
					end
				end
			end
		end
	end

	-- AI decision part (T2): steering for every NPC, then the path starts. Returns NPCs to respawn.
	local function aiStep(now: number): { NpcState }
		profileBegin("Bench.AITick")
		local targets = params.getTargets()
		local toRespawn: { NpcState } = {}
		local tunables = BenchTunables
		local melee = tunables.MELEE_STOP_STUDS
		local reached = tunables.WAYPOINT_REACHED_STUDS
		local speed = tunables.BENCH_SPEED

		for _, state in alive do
			local driver = state.npc.driver
			local pos = driver.getPosition()
			if pos.Y < tunables.KILL_Y then
				table.insert(toRespawn, state)
				if measuring then
					metrics.respawnsFell += 1
				end
				continue
			end

			profileBegin("Bench.Retarget")
			local target, dist = nearest(targets, pos)
			profileEnd()
			state.targetPosition = target

			profileBegin("Bench.Drive")
			local inMelee = false
			if target == nil then
				driver.stop()
			elseif dist <= melee then
				inMelee = true
				driver.stop()
				driver.face(target)
			else
				if measuring then
					metrics.npcTicks += 1
				end
				local waypoints = state.waypoints
				local index = state.waypointIndex
				while index <= #waypoints and flatDistance(pos, waypoints[index]) <= reached do
					index += 1
				end
				state.waypointIndex = index
				local mode = ChaseLogic.steerMode(state.hasPath, index, #waypoints)
				if mode == "follow" then
					driver.setGoal(waypoints[index], speed)
				else
					driver.setGoal(target, speed)
					if mode == "exhausted" then
						-- waypoint list ran out while the target is not in range (QA-01: not a no-path tick)
						scheduler:requestNow(state.id, "forced")
						if measuring then
							metrics.exhaustedTicks += 1
						end
					elseif measuring then
						metrics.noPathTicks += 1
					end
				end
			end
			profileEnd()

			-- stuck tracking (spec Metrics "Stuck events")
			if inMelee or target == nil or flatDistance(pos, state.anchorPosition) >= tunables.STUCK_DISTANCE then
				state.anchorPosition = pos
				state.anchorTime = now
				state.stuckCounted = false
			else
				local still = now - state.anchorTime
				if still >= tunables.STUCK_WINDOW and not state.stuckCounted then
					state.stuckCounted = true
					if measuring then
						metrics.stuckEvents += 1
					end
				end
				if still >= tunables.STUCK_DESPAWN_SECONDS then
					table.insert(toRespawn, state)
					if measuring then
						metrics.respawnsStuck += 1
					end
				end
			end
		end

		if isAnchoredRig then
			AnchoredDriver.flush()
		end

		profileBegin("Bench.PathStart")
		local starts = scheduler:tick(now)
		for _, start in starts do
			local state = byId[start.npcId]
			local target = state and state.targetPosition
			if state == nil or target == nil then
				-- nothing to path to this tick: release the slot; the NPC is re-queued after `interval`
				scheduler:complete(start.requestId)
				continue
			end
			state.inFlightRequest = start.requestId
			if measuring then
				metrics.pathStarts += 1
				if start.kind == "scheduled" then
					metrics.pathStartsScheduled += 1
				elseif start.kind == "forced" then
					metrics.pathStartsForced += 1
				else
					metrics.pathStartsBlocked += 1
				end
			end
			PathWorker.start(
				state.path,
				state.npc.driver.getPosition(),
				target,
				start.npcId,
				start.requestId,
				onPathResult
			)
		end
		profileEnd()

		profileEnd() -- Bench.AITick
		return toRespawn
	end

	-- Housekeeping (QA-07: timed apart from the AI decision part): respawns, spawning, churn, ownership.
	local function housekeeping(now: number, dt: number, toRespawn: { NpcState })
		profileBegin("Bench.Housekeeping")
		for _, state in toRespawn do
			if byId[state.id] then
				respawn(state)
			end
		end

		-- spawning (initial population + respawns), SPAWN_PER_TICK per tick
		local spawned = 0
		while spawned < BenchTunables.SPAWN_PER_TICK and #spawnQueue > 0 do
			local staggerIndex = table.remove(spawnQueue, 1) :: number
			spawned += 1
			spawnOne(now, staggerIndex)
		end

		-- optional churn (imitates kills)
		if settings.churnPerSecond > 0 and #alive > 0 then
			churnAccumulator += settings.churnPerSecond * dt
			while churnAccumulator >= 1 and #alive > 0 do
				churnAccumulator -= 1
				local victim = alive[math.random(1, #alive)]
				despawn(victim)
				table.insert(spawnQueue, 0)
				if measuring then
					metrics.churns += 1
				end
			end
		end

		if now >= nextOwnershipCheck then
			nextOwnershipCheck = now + BenchTunables.OWNERSHIP_CHECK_SECONDS
			if measuring then
				checkOwnership()
			end
		end
		profileEnd()
	end

	local function tick(now: number, dt: number)
		if destroyed then
			return
		end
		local t0 = os.clock()
		local aiOk, aiResult = pcall(aiStep, now)
		local aiSeconds = os.clock() - t0
		local toRespawn: { NpcState } = {}
		if aiOk then
			toRespawn = aiResult
		else
			recordTickError("ai", aiResult)
		end

		local t1 = os.clock()
		local hkOk, hkErr = pcall(housekeeping, now, dt, toRespawn)
		local hkSeconds = os.clock() - t1
		if not hkOk then
			recordTickError("housekeeping", hkErr)
		end

		if measuring then
			table.insert(metrics.tickSeconds, aiSeconds)
			table.insert(metrics.housekeepingSeconds, hkSeconds)
			table.insert(metrics.queueSamples, scheduler.queueBeforeDispatch)
			table.insert(metrics.queueAfterSamples, scheduler:queueLength())
			metrics.npcSeconds += #alive * dt
		end
	end

	local function setMeasuring(on: boolean)
		if on and not measuring then
			metrics = newMetrics()
		end
		measuring = on
	end

	local function destroy()
		destroyed = true
		for _, state in table.clone(alive) do
			despawn(state)
		end
	end

	return {
		tick = tick,
		setMeasuring = setMeasuring,
		getMetrics = function(): Metrics
			return metrics
		end,
		aliveCount = function(): number
			return #alive
		end,
		errorCount = function(): number
			return tickErrorTotal
		end,
		maxStartsPerTick = maxStartsPerTick,
		destroy = destroy,
	}
end

return BenchAI
