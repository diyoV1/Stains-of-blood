--!strict
-- SpawnService: the zombie spawn loop for one round (alive cap, spawn delay, active spawn list, failsafe credit).
-- Spec: architecture/game-systems.md (SpawnService row, D-003, APPROVED); go-ahead D-010.
-- Research: research/zombies/spawning-and-zones.md [DECOMP] STRONGLY SUPPORTED (loop waits while alive >= cap, budget
-- empty or no active spawn; waits the spawn delay after each spawn; failsafe-respawned zombies use the 0.1 s delay).
-- Budget = RoundFormulas.zombieCount(round, players); delay = RoundFormulas.spawnDelay(round, players).
--
-- Scope of this step:
--   * RoundService does not exist yet: a round is started with startRound(round, players) and stopped with
--     stopRound(). Round end detection (all dead) is RoundService's job (step 5).
--   * Spawn choice among the active list is uniform random (UQ-007: the stock choice rule is UNKNOWN). [HYPOTHESIS]
--   * "window" spawns just spawn at their marker: no barricade logic yet (BarricadeService is a later step).
--   * Failsafe: only the "lost zombie" rule: a zombie that leaves play (NPCService.Despawned) without having died
--     (NPCService.Died) gives its budget back. The stock periodic below-world / not-moved sweep (every 30 s,
--     spawning-and-zones.md) is NOT implemented yet.
--   * Zombies are put in the "Zombies" collision group here (architecture/map-markers.md section 9.1 assigns this to
--     NPCService; done here for now because NPCService is already delivered). The group is registered by MapMarkers.
--
-- Lifecycle: init() (no yield) -> start() (connects NPCService signals). The loop runs only between startRound and
-- stopRound; it is one task per round (no per-zombie loops), polling every Config.SPAWN_LOOP_STEP.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local RoundFormulas = require(Shared:WaitForChild("RoundFormulas"))
local RoundConfig = require(Shared:WaitForChild("RoundConfig"))
local Signal = require(Shared:WaitForChild("Signal"))
local SpawnScheduler = require(Shared:WaitForChild("SpawnScheduler"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

-- D-094: the difficulty picked with the map (Normal when none).
local DifficultyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DifficultyConfig"))
local function difficulty(): DifficultyConfig.Preset
	return DifficultyConfig.logic.preset(ReplicatedStorage:GetAttribute(DifficultyConfig.ATTRIBUTE))
end

local SpawnService = {}

-- Fired as (handle: NPCService.ZombieHandle, spawn: ZombieSpawn record) after each successful spawn.
SpawnService.Spawned = Signal.new()
-- Fired as (round: number) when the round's budget reaches zero (may fire again after a failsafe credit).
SpawnService.BudgetEmpty = Signal.new()

local initialised = false
local started = false
local formulas: RoundFormulas.Formulas? = nil
local rng = Random.new()
local roundToken = 0
local roundActive = false
local currentRound = 0
local scheduler: SpawnScheduler.Scheduler? = nil
local tracker = SpawnScheduler.newTracker()

local function setZombieCollisionGroup(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			-- run item 2: heads and hitboxes never collide with players (nothing to stand on); see MapMarkers
			local noStand = d.Name == "Head" or d:GetAttribute("Hitbox") == true
			d.CollisionGroup = if noStand
				then MapMarkers.COLLISION_GROUPS.ZombieHeads
				else MapMarkers.COLLISION_GROUPS.Zombies
		end
	end
end

-- Feet position on the floor under the marker, facing the marker's front face (NPCService spawn contract).
local function spawnCFrame(marker: BasePart): CFrame
	return marker.CFrame * CFrame.new(0, -marker.Size.Y / 2, 0)
end

-- D-044: called for every regular horde spawn (not spawnSpecial) before Spawned fires (VariantService, set by Main).
local decorator: ((handle: NPCService.ZombieHandle) -> ())? = nil
function SpawnService.setSpawnDecorator(fn: ((handle: NPCService.ZombieHandle) -> ())?)
	decorator = fn
end

local function trySpawn(round: number): boolean
	local list = ZoneService.getActiveSpawns()
	if #list == 0 then
		return false
	end
	local choice = list[rng:NextInteger(1, #list)]
	local handle = NPCService.spawn(spawnCFrame(choice.ref :: BasePart), round)
	if handle == nil then
		return false -- NPCService alive cap reached; budget untouched
	end
	setZombieCollisionGroup(handle.model)
	tracker.track(handle.id)
	if decorator then
		decorator(handle) -- D-044: special zombie types, before the AI registers it through Spawned
	end
	SpawnService.Spawned.fire(handle, choice)
	return true
end

function SpawnService.init()
	if initialised then
		return
	end
	initialised = true
	formulas = RoundFormulas.new(Config)
end

function SpawnService.start()
	assert(initialised, "[SpawnService] start() called before init()")
	if started then
		return
	end
	started = true
	NPCService.Died.connect(function(id: number)
		tracker.died(id)
	end)
	NPCService.Despawned.connect(function(id: number)
		if tracker.despawned(id) and roundActive and scheduler ~= nil then
			warn(string.format("[SpawnService] zombie %d was lost (despawned without dying): budget credited", id))
			scheduler.credit(1)
		end
	end)
end

-- Starts the spawn loop for `round` with `players` (1..Config.MAX_PLAYERS). Stops any round already running.
-- D-040: `budgetShare` (0..1, default 1) shrinks the round's budget (the boss round keeps a smaller horde).
-- D-114: while paused (a Soul Seal trial pulls everyone off the map) the round's loop spawns nothing.
local paused = false

function SpawnService.startRound(round: number, players: number, budgetShare: number?)
	assert(started, "[SpawnService] startRound() called before start()")
	local f = assert(formulas, "[SpawnService] used before init()")
	local total = f.zombieCount(round, players) -- errors on invalid arguments
	-- owner tuning (RoundConfig.COUNT_MULT / COUNT_PER_ROUND): more zombies every round than stock BO3
	total = math.floor(total * RoundConfig.COUNT_MULT) + RoundConfig.COUNT_PER_ROUND * round
	if budgetShare and budgetShare >= 0 and budgetShare < 1 then
		total = math.max(1, math.floor(total * budgetShare + 0.5))
	end
	total = DifficultyConfig.logic.count(total, difficulty()) -- D-094
	local delay = f.spawnDelay(round, players)

	SpawnService.stopRound()
	local sched = SpawnScheduler.new({
		total = total,
		delay = delay,
		respawnDelay = Config.ZOMBIE_RESPAWN_DELAY,
		aliveCap = Config.ZOMBIE_AI_LIMIT,
	}, os.clock())
	scheduler = sched
	currentRound = round
	roundActive = true
	roundToken += 1
	local token = roundToken
	print(string.format("[SpawnService] round %d, %d player(s): budget %d, delay %.3f s", round, players, total, delay))

	task.spawn(function()
		local reportedEmpty = false
		while roundToken == token do
			local now = os.clock()
			if not paused and sched.shouldSpawn(now, NPCService.aliveCount(), #ZoneService.getActiveSpawns()) then
				if trySpawn(round) then
					sched.onSpawned(now)
				end
			end
			if sched.isDone() then
				if not reportedEmpty then
					reportedEmpty = true
					SpawnService.BudgetEmpty.fire(round)
				end
			else
				reportedEmpty = false
			end
			task.wait(Config.SPAWN_LOOP_STEP)
		end
	end)
end

-- Stops the loop. Zombies already spawned stay in play (RoundService decides what to do with them).
-- D-040: one zombie at a random active spawn, outside the round budget (the boss). The AI picks it up through Spawned.
function SpawnService.spawnSpecial(round: number): NPCService.ZombieHandle?
	assert(started, "[SpawnService] spawnSpecial() called before start()")
	local list = ZoneService.getActiveSpawns()
	if #list == 0 then
		return nil
	end
	local choice = list[rng:NextInteger(1, #list)]
	local handle = NPCService.spawn(spawnCFrame(choice.ref :: BasePart), round)
	if handle == nil then
		return nil
	end
	setZombieCollisionGroup(handle.model)
	SpawnService.Spawned.fire(handle, choice)
	return handle
end

-- Gap step 7 (2026-12-05): one zombie at `cframe` (feet position), outside any round budget and not through a window
-- (hounds). `prepare` runs before the AI registers it (so the attributes it sets are read on registration).
function SpawnService.spawnAt(
	cframe: CFrame,
	round: number,
	prepare: ((handle: NPCService.ZombieHandle) -> ())?
): NPCService.ZombieHandle?
	assert(started, "[SpawnService] spawnAt() called before start()")
	local handle = NPCService.spawn(cframe, round)
	if handle == nil then
		return nil
	end
	setZombieCollisionGroup(handle.model)
	if prepare then
		prepare(handle)
	end
	SpawnService.Spawned.fire(handle, nil)
	return handle
end

function SpawnService.setPaused(on: boolean)
	paused = on
end

function SpawnService.stopRound()
	roundToken += 1
	roundActive = false
	scheduler = nil
	tracker.clear()
end

-- Zombies still to be spawned this round (0 when no round is running).
function SpawnService.getRemaining(): number
	return if scheduler then scheduler.remaining() else 0
end

function SpawnService.isRoundActive(): boolean
	return roundActive
end

function SpawnService.getRound(): number
	return currentRound
end

return SpawnService
