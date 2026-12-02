--!strict
-- AdrenalineLogic: pure Adrenaline Shot rules (architecture/adrenaline.md, D-021). No Roblox APIs (Lune tests).
-- Times are any monotonic clock in seconds (the server uses Workspace:GetServerTimeNow()). Config injected: new(cfg).

export type State = {
	count: number,
	usedAt: number, -- time of the last use (-math.huge = never)
	lastRequest: number,
}

export type Logic = {
	initial: (count: number?) -> State,
	canUse: (s: State, now: number, alive: boolean) -> (boolean, string?),
	use: (s: State, now: number) -> State,
	phaseAt: (s: State, now: number) -> (string?, number), -- phase name or nil, and when it ends (0 when none)
	readyAt: (s: State) -> number,
	speedMult: (phase: string?) -> number,
	staminaMult: (phase: string?) -> number,
	healAmount: (health: number, maxHealth: number) -> number,
	addCount: (s: State, n: number) -> State,
}

local AdrenalineLogic = {}

function AdrenalineLogic.new(cfg: any): Logic
	local function initial(count: number?): State
		return {
			count = math.clamp(count or cfg.START_COUNT, 0, cfg.MAX_CARRIED),
			usedAt = -math.huge,
			lastRequest = -math.huge,
		}
	end

	local function phaseAt(s: State, now: number): (string?, number)
		local t = now - s.usedAt
		if t < 0 then
			return nil, 0
		end
		local injectEnd = cfg.INJECT_TIME
		local boostEnd = injectEnd + cfg.BOOST_TIME
		local crashEnd = boostEnd + cfg.CRASH_TIME
		if t < injectEnd then
			return "Inject", s.usedAt + injectEnd
		elseif t < boostEnd then
			return "Boost", s.usedAt + boostEnd
		elseif t < crashEnd then
			return "Crash", s.usedAt + crashEnd
		end
		return nil, 0
	end

	local function readyAt(s: State): number
		return s.usedAt + cfg.COOLDOWN
	end

	-- Validation in the order of architecture/adrenaline.md section 3 (after the argument / character checks).
	local function canUse(s: State, now: number, alive: boolean): (boolean, string?)
		if not alive then
			return false, "dead"
		end
		if now - s.lastRequest < cfg.USE_MIN_INTERVAL then
			return false, "rate"
		end
		if s.count <= 0 then
			return false, "empty"
		end
		if now < readyAt(s) then
			return false, "cooldown"
		end
		if phaseAt(s, now) ~= nil then
			return false, "active"
		end
		return true, nil
	end

	local function use(s: State, now: number): State
		local out = table.clone(s)
		out.count -= 1
		out.usedAt = now
		return out
	end

	local function speedMult(phase: string?): number
		if phase == "Boost" then
			return cfg.BOOST_SPEED_MULT
		elseif phase == "Crash" then
			return cfg.CRASH_SPEED_MULT
		end
		return 1
	end

	local function staminaMult(phase: string?): number
		return if phase == "Boost" then cfg.BOOST_STAMINA_MULT else 1
	end

	-- Health to add: HEAL, never above maxHealth; 0 for a dead or invalid humanoid.
	local function healAmount(health: number, maxHealth: number): number
		if health ~= health or maxHealth ~= maxHealth or health <= 0 or maxHealth <= 0 then
			return 0
		end
		return math.max(0, math.min(cfg.HEAL, maxHealth - health))
	end

	local function addCount(s: State, n: number): State
		local out = table.clone(s)
		out.count = math.clamp(s.count + n, 0, cfg.MAX_CARRIED)
		return out
	end

	return table.freeze({
		initial = initial,
		canUse = canUse,
		use = use,
		phaseAt = phaseAt,
		readyAt = readyAt,
		speedMult = speedMult,
		staminaMult = staminaMult,
		healAmount = healAmount,
		addCount = addCount,
	})
end

return table.freeze(AdrenalineLogic)
