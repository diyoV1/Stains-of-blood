--!strict
-- SpawnScheduler: pure spawn-loop bookkeeping for one round (no Roblox APIs, no clock of its own, runs under Lune).
-- Spec: architecture/game-systems.md (SpawnService, D-003). Research: research/zombies/spawning-and-zones.md
-- [DECOMP] STRONGLY SUPPORTED: the spawner waits while alive >= cap, while the budget is empty, or while no active
-- spawn location exists; after each spawn it waits the spawn delay; zombies re-added by the failsafe ("respawned")
-- use the short respawn delay instead.
--
-- Time is injected (`now`, seconds, any monotonic clock) so tests are deterministic.
--
-- Usage:
--   local s = SpawnScheduler.new({ total = 6, delay = 2, respawnDelay = 0.1, aliveCap = 24 }, now)
--   if s.shouldSpawn(now, aliveCount, activeSpawnCount) then ... s.onSpawned(now) end
--   s.credit(1)  -- a zombie was lost: give the budget back

export type Params = {
	total: number, -- budget for the round (RoundFormulas.zombieCount)
	delay: number, -- seconds between spawns (RoundFormulas.spawnDelay)
	respawnDelay: number, -- seconds after a spawn that was paid for by a failsafe credit
	aliveCap: number,
}

export type Scheduler = {
	shouldSpawn: (now: number, alive: number, activeSpawnCount: number) -> boolean,
	onSpawned: (now: number) -> (),
	credit: (count: number) -> (),
	remaining: () -> number,
	isDone: () -> boolean,
}

export type Tracker = {
	track: (id: number) -> (),
	-- The zombie died normally (NPCService.Died). Returns false for an unknown id.
	died: (id: number) -> boolean,
	-- The zombie left play (NPCService.Despawned). Returns true when it was lost (never died): the caller must
	-- credit the budget. Returns false for zombies that died first or are not tracked.
	despawned: (id: number) -> boolean,
	trackedCount: () -> number,
	clear: () -> (),
}

local SpawnScheduler = {}

local function checkNumber(name: string, value: any, min: number)
	if type(value) ~= "number" or value ~= value or value < min or value == math.huge then
		error(
			string.format(
				"SpawnScheduler: %s must be a finite number >= %s, got %s",
				name,
				tostring(min),
				tostring(value)
			),
			3
		)
	end
end

function SpawnScheduler.new(params: Params, now: number): Scheduler
	checkNumber("total", params.total, 0)
	checkNumber("delay", params.delay, 0)
	checkNumber("respawnDelay", params.respawnDelay, 0)
	checkNumber("aliveCap", params.aliveCap, 1)
	checkNumber("now", now, -math.huge + 1)

	local left = params.total
	local nextAt = now
	local respawnCredits = 0

	local scheduler: Scheduler = {
		shouldSpawn = function(at: number, alive: number, activeSpawnCount: number): boolean
			return left > 0 and alive < params.aliveCap and activeSpawnCount > 0 and at >= nextAt
		end,
		onSpawned = function(at: number)
			left -= 1
			if respawnCredits > 0 then
				respawnCredits -= 1
				nextAt = at + params.respawnDelay
			else
				nextAt = at + params.delay
			end
		end,
		credit = function(count: number)
			checkNumber("count", count, 0)
			left += count
			respawnCredits += count
		end,
		remaining = function(): number
			return left
		end,
		isDone = function(): boolean
			return left <= 0
		end,
	}
	return scheduler
end

function SpawnScheduler.newTracker(): Tracker
	local live: { [number]: boolean } = {}
	local count = 0
	local tracker: Tracker = {
		track = function(id: number)
			if not live[id] then
				live[id] = true
				count += 1
			end
		end,
		died = function(id: number): boolean
			if live[id] then
				live[id] = nil
				count -= 1
				return true
			end
			return false
		end,
		despawned = function(id: number): boolean
			if live[id] then
				live[id] = nil
				count -= 1
				return true
			end
			return false
		end,
		trackedCount = function(): number
			return count
		end,
		clear = function()
			table.clear(live)
			count = 0
		end,
	}
	return tracker
end

return table.freeze(SpawnScheduler)
