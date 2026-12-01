--!strict
-- BenchAI: the central AI tick for the NPC benchmark (architecture/npc-benchmark.md §3, D-009; D-003 central loop).
-- One tick (called by Bench at AiTickHz from a single Heartbeat connection) does, per NPC:
--   1. Retarget: nearest target by straight-line distance (mirrors BO3 get_closest_valid_player,
--      [DECOMP] STRONGLY SUPPORTED, research/ai/zombie-ai.md; no ignore list / points of interest).
--   2. Melee stop: within MELEE_STOP_STUDS -> driver.stop() + face target (no damage).
--   3. Waypoint following; with no path (or the path ran out) steer straight at the target and
--      count a "no-path tick".
--   4. Stuck tracking (moved < STUCK_DISTANCE in STUCK_WINDOW while out of melee range).
-- then starts the path recomputes allowed by RepathScheduler, handles respawns, spawning and churn.
-- No per-NPC threads or loops; each ComputeAsync runs in its own task (PathWorker) because it yields.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.NpcBenchShared
local BenchTunables = require(Shared.BenchTunables)
local RepathScheduler = require(Shared.RepathScheduler)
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
	tickSeconds: { number },
	queueSamples: { number },
	pathStarts: number,
	pathLatencies: { number },
	pathSuccess: number,
	pathNoPath: number,
	pathErrors: number,
	staleResults: number,
	blockedEvents: number,
	npcTicks: number,
	noPathTicks: number,
	stuckEvents: number,
	respawnsStuck: number,
	respawnsFell: number,
	churns: number,
	ownershipChecks: number,
	ownershipViolations: number,
	npcSeconds: number,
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
	maxStartsPerTick: number,
	destroy: () -> (),
}

local function newMetrics(): Metrics
	return {
		tickSeconds = {},
		queueSamples = {},
		pathStarts = 0,
		pathLatencies = {},
		pathSuccess = 0,
		pathNoPath = 0,
		pathErrors = 0,
		staleResults = 0,
		blockedEvents = 0,
		npcTicks = 0,
		noPathTicks = 0,
		stuckEvents = 0,
		respawnsStuck = 0,
		respawnsFell = 0,
		churns = 0,
		ownershipChecks = 0,
		ownershipViolations = 0,
		npcSeconds = 0,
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
	local destroyed = false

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
				scheduler:requestNow(id)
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

	local function tick(now: number, dt: number)
		if destroyed then
			return
		end
		local t0 = os.clock()
		debug.profilebegin("Bench.AITick")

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

			debug.profilebegin("Bench.Retarget")
			local target, dist = nearest(targets, pos)
			debug.profileend()
			state.targetPosition = target

			debug.profilebegin("Bench.Drive")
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
				if state.hasPath and index <= #waypoints then
					driver.setGoal(waypoints[index], speed)
				else
					if state.hasPath then
						-- waypoint list ran out while the target is not in range
						scheduler:requestNow(state.id)
					end
					driver.setGoal(target, speed)
					if measuring then
						metrics.noPathTicks += 1
					end
				end
			end
			debug.profileend()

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

		debug.profilebegin("Bench.PathStart")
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
		debug.profileend()

		for _, state in toRespawn do
			if byId[state.id] then
				respawn(state)
			end
		end

		-- spawning (initial population + respawns), SPAWN_PER_TICK per tick
		local spawned = 0
		while spawned < tunables.SPAWN_PER_TICK and #spawnQueue > 0 do
			local staggerIndex = table.remove(spawnQueue, 1) :: number
			spawnOne(now, staggerIndex)
			spawned += 1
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
			nextOwnershipCheck = now + tunables.OWNERSHIP_CHECK_SECONDS
			if measuring then
				checkOwnership()
			end
		end

		debug.profileend()
		if measuring then
			table.insert(metrics.tickSeconds, os.clock() - t0)
			table.insert(metrics.queueSamples, scheduler:queueLength())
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
		maxStartsPerTick = maxStartsPerTick,
		destroy = destroy,
	}
end

return BenchAI
