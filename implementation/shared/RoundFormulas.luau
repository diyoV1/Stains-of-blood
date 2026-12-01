--!strict
-- RoundFormulas: pure per-round formulas (zombie count, health, spawn delay, movement-speed roll).
-- Spec: architecture/game-systems.md (D-003, APPROVED); go-ahead D-010. Oracle: tests/reference-model/bo3_formulas.py.
-- No Roblox APIs, no randomness of its own: callers inject tunables (normally the shared Config) and, for the
-- speed roll, a random-integer function. This keeps the module testable under Lune and lets a map override values.
--
-- BO3 integer behaviour: GSC int() truncates toward zero. Every truncated value here is >= 0, so math.floor is
-- identical. Floating-point expressions are evaluated in the same order as the reference model so results are
-- bit-identical (e.g. the zombie-count multiplier, UQ-002).
--
-- Usage:
--   local Formulas = RoundFormulas.new(Config)
--   Formulas.zombieHealth(10) --> 1045

export type SpeedTier = "walk" | "run" | "sprint"

-- The subset of Config this module reads. Config satisfies it structurally.
export type Tunables = {
	MIN_PLAYERS: number,
	MAX_PLAYERS: number,
	ZOMBIE_HEALTH_START: number,
	ZOMBIE_HEALTH_INCREASE: number,
	ZOMBIE_HEALTH_MULTIPLIER: number,
	ZOMBIE_HEALTH_MULTIPLIER_START_ROUND: number,
	ZOMBIE_HEALTH_OVERFLOW_LIMIT: number,
	ZOMBIE_MAX_AI: number,
	ZOMBIE_AI_PER_PLAYER: number,
	ZOMBIE_COUNT_SOLO_FACTOR: number,
	ZOMBIE_COUNT_ROUND_DIVISOR: number,
	ZOMBIE_COUNT_LATE_ROUND_START: number,
	ZOMBIE_COUNT_LATE_ROUND_FACTOR: number,
	ZOMBIE_COUNT_EARLY_ROUND_SCALE: { number },
	ZOMBIE_SPAWN_DELAY_BASE: { number },
	ZOMBIE_SPAWN_DELAY_DECAY: number,
	ZOMBIE_SPAWN_DELAY_MIN: number,
	ZOMBIE_SPAWN_DELAY_ROUND_CAP: number,
	ZOMBIE_MOVE_SPEED_MULT: number,
	ZOMBIE_MOVE_SPEED_ROLL_SPAN: number,
	ZOMBIE_MOVE_SPEED_ROUND_ONE: number,
	ZOMBIE_SPEED_WALK_MAX: number,
	ZOMBIE_SPEED_RUN_MAX: number,
	ZOMBIE_LAST_SPRINT_MIN_ROUND: number,
	ZOMBIE_LAST_SPRINT_MAX_ROUND: number,
}

-- Returns an integer in [min, max] INCLUSIVE (same contract as Roblox Random:NextInteger).
export type RandomInteger = (min: number, max: number) -> number

export type Formulas = {
	zombieHealth: (round: number) -> number,
	zombieCount: (round: number, players: number) -> number,
	spawnDelay: (round: number, players: number) -> number,
	moveSpeedRollRange: (roundCompleted: number) -> (number, number),
	moveSpeedRollRangeForRound: (round: number) -> (number, number),
	classifySpeed: (roll: number) -> SpeedTier,
	rollSpeedTier: (round: number, randomInteger: RandomInteger) -> SpeedTier,
	isLastZombieSprintRound: (round: number) -> boolean,
}

local RoundFormulas = {}

local function isInteger(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge and value % 1 == 0
end

local function checkInteger(name: string, value: any, min: number)
	if type(value) ~= "number" or not isInteger(value) or value < min then
		error(string.format("RoundFormulas: %s must be an integer >= %d, got %s", name, min, tostring(value)), 3)
	end
end

function RoundFormulas.new(config: Tunables): Formulas
	local function checkPlayers(players: any)
		if
			type(players) ~= "number"
			or not isInteger(players)
			or players < config.MIN_PLAYERS
			or players > config.MAX_PLAYERS
		then
			error(
				string.format(
					"RoundFormulas: players must be an integer in [%d, %d], got %s",
					config.MIN_PLAYERS,
					config.MAX_PLAYERS,
					tostring(players)
				),
				3
			)
		end
	end

	-- research/zombies/zombie-health.md; oracle zombie_health(round).
	-- R1 = start; +increase per round before the multiplier round; from then h += int(h * multiplier).
	-- If a step would exceed the overflow limit, the previous value is kept for this and every later round (UQ-003).
	local function zombieHealth(round: number): number
		checkInteger("round", round, 1)
		local health = config.ZOMBIE_HEALTH_START
		for i = 2, round do
			if i >= config.ZOMBIE_HEALTH_MULTIPLIER_START_ROUND then
				local nextHealth = health + math.floor(health * config.ZOMBIE_HEALTH_MULTIPLIER)
				if nextHealth > config.ZOMBIE_HEALTH_OVERFLOW_LIMIT then
					return health
				end
				health = nextHealth
			else
				health = math.floor(health + config.ZOMBIE_HEALTH_INCREASE)
			end
		end
		return health
	end

	-- research/zombies/round-management.md; oracle zombie_count_for_round(round, players).
	-- Expression order mirrors the oracle exactly (float results must be bit-identical, UQ-002).
	local function zombieCount(round: number, players: number): number
		checkInteger("round", round, 1)
		checkPlayers(players)
		local total = config.ZOMBIE_MAX_AI
		local multiplier = round / config.ZOMBIE_COUNT_ROUND_DIVISOR
		if multiplier < 1 then
			multiplier = 1
		end
		if round >= config.ZOMBIE_COUNT_LATE_ROUND_START then
			multiplier *= round * config.ZOMBIE_COUNT_LATE_ROUND_FACTOR
		end
		if players == 1 then
			total += math.floor(config.ZOMBIE_COUNT_SOLO_FACTOR * config.ZOMBIE_AI_PER_PLAYER * multiplier)
		else
			total += math.floor((players - 1) * config.ZOMBIE_AI_PER_PLAYER * multiplier)
		end
		-- Default max_zombie_func: early rounds take a fraction of the total (int-truncated).
		local scale = config.ZOMBIE_COUNT_EARLY_ROUND_SCALE[round]
		if scale ~= nil then
			return math.floor(total * scale)
		end
		return total
	end

	-- research/zombies/spawning-and-zones.md; oracle zombie_spawn_delay(round, players). Seconds.
	local function spawnDelay(round: number, players: number): number
		checkInteger("round", round, 1)
		checkPlayers(players)
		local effectiveRound = math.min(round, config.ZOMBIE_SPAWN_DELAY_ROUND_CAP)
		local delay = config.ZOMBIE_SPAWN_DELAY_BASE[players]
		if delay == nil then
			error(string.format("RoundFormulas: no ZOMBIE_SPAWN_DELAY_BASE entry for %d players", players), 2)
		end
		for _ = 1, effectiveRound - 1 do
			delay *= config.ZOMBIE_SPAWN_DELAY_DECAY
			if delay <= config.ZOMBIE_SPAWN_DELAY_MIN then
				return config.ZOMBIE_SPAWN_DELAY_MIN
			end
		end
		return delay
	end

	-- research/ai/zombie-ai.md; oracle move_speed_roll_range(roundCompleted).
	-- Returns (min, maxExclusive): base = roundCompleted * mult, roll in [base, base + span).
	local function moveSpeedRollRange(roundCompleted: number): (number, number)
		checkInteger("roundCompleted", roundCompleted, 0)
		local base = roundCompleted * config.ZOMBIE_MOVE_SPEED_MULT
		return base, base + config.ZOMBIE_MOVE_SPEED_ROLL_SPAN
	end

	-- Roll range used while `round` is being played. The base is set as the previous round ends, so it is
	-- moveSpeedRollRange(round - 1); round 1 uses the dedicated init value (research/ai/zombie-ai.md §7),
	-- giving [1, 36) instead of the oracle's [0, 35) for roundCompleted = 0. Both classify as all-walk.
	local function moveSpeedRollRangeForRound(round: number): (number, number)
		checkInteger("round", round, 1)
		if round == 1 then
			local base = config.ZOMBIE_MOVE_SPEED_ROUND_ONE
			return base, base + config.ZOMBIE_MOVE_SPEED_ROLL_SPAN
		end
		return moveSpeedRollRange(round - 1)
	end

	-- research/ai/zombie-ai.md; oracle classify_speed(roll).
	local function classifySpeed(roll: number): SpeedTier
		if type(roll) ~= "number" or roll ~= roll then
			error(string.format("RoundFormulas: roll must be a number, got %s", tostring(roll)), 2)
		end
		if roll <= config.ZOMBIE_SPEED_WALK_MAX then
			return "walk"
		end
		if roll <= config.ZOMBIE_SPEED_RUN_MAX then
			return "run"
		end
		return "sprint"
	end

	-- One zombie's speed tier at spawn. GSC randomintrange(min, max) excludes max, so the injected inclusive
	-- generator is called with (min, max - 1).
	local function rollSpeedTier(round: number, randomInteger: RandomInteger): SpeedTier
		local min, maxExclusive = moveSpeedRollRangeForRound(round)
		local roll = randomInteger(min, maxExclusive - 1)
		if type(roll) ~= "number" or not isInteger(roll) or roll < min or roll > maxExclusive - 1 then
			error(
				string.format(
					"RoundFormulas: randomInteger returned %s outside [%d, %d]",
					tostring(roll),
					min,
					maxExclusive - 1
				),
				2
			)
		end
		return classifySpeed(roll)
	end

	-- research/ai/zombie-ai.md: in these rounds the last remaining zombie is forced to sprint. Only the round
	-- window is modelled here; the exact trigger (last alive vs. few left to spawn) belongs to the AI/spawn spec.
	local function isLastZombieSprintRound(round: number): boolean
		checkInteger("round", round, 1)
		return round >= config.ZOMBIE_LAST_SPRINT_MIN_ROUND and round <= config.ZOMBIE_LAST_SPRINT_MAX_ROUND
	end

	local formulas: Formulas = {
		zombieHealth = zombieHealth,
		zombieCount = zombieCount,
		spawnDelay = spawnDelay,
		moveSpeedRollRange = moveSpeedRollRange,
		moveSpeedRollRangeForRound = moveSpeedRollRangeForRound,
		classifySpeed = classifySpeed,
		rollSpeedTier = rollSpeedTier,
		isLastZombieSprintRound = isLastZombieSprintRound,
	}
	return table.freeze(formulas)
end

return table.freeze(RoundFormulas)
