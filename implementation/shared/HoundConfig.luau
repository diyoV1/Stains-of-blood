--!strict
-- HoundConfig (gap step 7, owner go 2026-12-05): "Hound Night", a special round of fast four-legged hounds every few
-- rounds. Our own theme and names (no dog-round branding). Research: research/zombies/dog-rounds.md, all rules from
-- S01 `_zm_ai_dogs.gsc` — [DECOMP] STRONGLY SUPPORTED unless marked. Pure data + pure logic, no Roblox APIs.

local HoundConfig = table.freeze({
	ENABLED = true, -- BO3 is opt-in per map; every Stains of Blood map has it for now — [ROBLOX]
	-- first hound round = start round + 4..6 (rounds 5-7), then + 4..5 — `dog_round_tracker`
	FIRST_MIN = 4,
	FIRST_MAX = 6,
	NEXT_MIN = 4,
	NEXT_MAX = 5,
	-- hounds per player: x6 for hound rounds 1-2, x8 after — `dog_round_spawning`
	PER_PLAYER_EARLY = 6,
	PER_PLAYER_LATE = 8,
	ALIVE_PER_PLAYER = 2, -- at most 2 alive per standing player — `dog_round_spawning`
	ALIVE_HARD_CAP = 24,
	PRE_DELAY = 7, -- s of build-up before the first hound (1 s + 6 s)
	SPAWN_WAITS = table.freeze({ 3, 2.5, 2, 1.5 }), -- base wait by hound-round number (4+ = last) — `waiting_for_next_dog_spawn`
	MIN_WAIT = 0.05,
	-- health by hound-round number, capped — `dog_health_increase`. BO3 may multiply by 4 (UQ-034): not applied.
	HEALTH = table.freeze({ 400, 900, 1300, 1600 }),
	-- [ROBLOX] HYPOTHESIS feel values (BO3 dog speed / bite damage are asset data, UNKNOWN)
	SPEED_MULT = 1.3, -- on top of a forced sprint
	DAMAGE_MULT = 0.6, -- of a zombie hit
	SCALE = 0.62, -- the invisible humanoid rig is shrunk so its hit area matches the hound
	AFTERMATH = 4, -- s after the last hound before the normal break
	REWARD = "full_ammo", -- the last hound drops a Resupply — `dog_round_aftermath`
	BANNER = "HOUND NIGHT",
	NAME = "Cinder Hound",
})

local Logic = {}

-- Round of the first hound night for a game starting at `startRound`; r01 in [0, 1).
function Logic.firstRound(startRound: number, r01: number): number
	local span = HoundConfig.FIRST_MAX - HoundConfig.FIRST_MIN + 1
	return startRound + HoundConfig.FIRST_MIN + math.min(span - 1, math.floor(r01 * span))
end

-- Round of the next hound night after one on `round`.
function Logic.nextRound(round: number, r01: number): number
	local span = HoundConfig.NEXT_MAX - HoundConfig.NEXT_MIN + 1
	return round + HoundConfig.NEXT_MIN + math.min(span - 1, math.floor(r01 * span))
end

-- Hounds in hound night number `index` (1 = first) for `players`.
function Logic.budget(index: number, players: number): number
	local per = if index <= 2 then HoundConfig.PER_PLAYER_EARLY else HoundConfig.PER_PLAYER_LATE
	return math.max(1, players) * per
end

function Logic.health(index: number): number
	local h = HoundConfig.HEALTH
	return h[math.clamp(index, 1, #h)]
end

-- Seconds before the next hound: base(index) - spawned / budget, never below MIN_WAIT.
function Logic.spawnWait(index: number, spawned: number, budget: number): number
	local w = HoundConfig.SPAWN_WAITS
	local base = w[math.clamp(index, 1, #w)]
	return math.max(HoundConfig.MIN_WAIT, base - spawned / math.max(1, budget))
end

-- May another hound come out now?
function Logic.canSpawn(aliveHounds: number, standingPlayers: number): boolean
	return aliveHounds
		< math.min(HoundConfig.ALIVE_HARD_CAP, HoundConfig.ALIVE_PER_PLAYER * math.max(1, standingPlayers))
end

return {
	config = HoundConfig,
	logic = table.freeze(Logic),
}
