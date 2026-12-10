--!strict
-- EconomyLogic: pure point rules (D-023), restating tests/reference-model/bo3_formulas.py (round_up_score, _award, hit_points,
-- kill_points) from research/economy/points-economy.md [DECOMP] STRONGLY SUPPORTED. No Roblox APIs (Lune tests).
-- Config injected: new(EconomyConfig).

export type Logic = {
	roundUpScore: (score: number, value: number) -> number,
	award: (raw: number, scalar: number?) -> number,
	hitPoints: (scalar: number?) -> number,
	killPoints: (location: string?, melee: boolean?, scalar: number?) -> number,
	downPenalty: (points: number) -> number,
	penalty: (points: number, share: number) -> number,
	joinPoints: (start: number, round: number) -> number,
	canAfford: (points: number, cost: number) -> boolean,
}

local EconomyLogic = {}

-- GSC-style remainder: sign follows the dividend (like C / GSC '%', unlike Lua's '%').
local function gscRem(a: number, b: number): number
	local r = math.abs(a) % math.abs(b)
	return if a < 0 then -r else r
end

local function truncate(x: number): number
	return if x < 0 then math.ceil(x) else math.floor(x)
end

function EconomyLogic.new(cfg: any): Logic
	-- round_up_score: truncate toward zero FIRST, then raise to the next multiple of `value` (10.9 -> 10, 12 -> 20).
	local function roundUpScore(score: number, value: number): number
		local s = truncate(score)
		local new = s - gscRem(s, value)
		if new < s then
			new += value
		end
		return new
	end

	-- player_add_points order: raw -> round_up_score(raw, 10) -> x scalar -> round_up_score again (add_to_player_score).
	local function award(raw: number, scalar: number?): number
		local points = (scalar or cfg.POINT_SCALAR) * roundUpScore(raw, 10)
		return roundUpScore(points, 10)
	end

	local function hitPoints(scalar: number?): number
		return award(cfg.HIT_POINTS, scalar)
	end

	-- Kill event only (the earlier hits were paid separately): base + melee bonus or location bonus.
	local function killPoints(location: string?, melee: boolean?, scalar: number?): number
		local bonus = 0
		if melee then
			bonus = cfg.KILL_BONUS_MELEE
		elseif location then
			bonus = cfg.KILL_BONUS[location] or 0
		end
		return award(cfg.KILL_BASE + bonus, scalar)
	end

	-- D-132: someone joining a game already on `round` gets a fair start: START + JOIN_PER_ROUND for every round played,
	-- up to JOIN_MAX.
	local function joinPoints(start: number, round: number): number
		local extra = math.max(0, math.floor(round) - 1) * cfg.JOIN_PER_ROUND
		return math.max(start, math.min(start + extra, cfg.JOIN_MAX))
	end

	-- player_reduce_points: lost = round_up_to_ten(int(points x share)), never more than the player has.
	local function penalty(points: number, share: number): number
		local p = math.max(0, points)
		return math.min(p, roundUpScore(truncate(p * share), 10))
	end

	-- Going down (D-024 last stand).
	local function downPenalty(points: number): number
		return penalty(points, cfg.DOWN_PENALTY)
	end

	-- can_player_purchase: points >= cost (no free-purchase effects yet).
	local function canAfford(points: number, cost: number): boolean
		return cost == cost and cost >= 0 and points >= cost
	end

	return table.freeze({
		roundUpScore = roundUpScore,
		award = award,
		hitPoints = hitPoints,
		killPoints = killPoints,
		downPenalty = downPenalty,
		penalty = penalty,
		joinPoints = joinPoints,
		canAfford = canAfford,
	})
end

return table.freeze(EconomyLogic)
