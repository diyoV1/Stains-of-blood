--!strict
-- ZombieHealth: authoritative per-zombie health state (pure, no Roblox APIs).
-- Spec: architecture/game-systems.md, NPCService row "server health" (D-003, APPROVED); go-ahead D-010.
-- Research: research/zombies/zombie-health.md (max health per round comes from RoundFormulas.zombieHealth).
--
-- Rules (our design, [ROBLOX]):
--   * maxHealth must be a finite number > 0, otherwise new() errors (programmer error).
--   * applyDamage(amount) ignores invalid input (non-number, NaN, +/-inf, negative) and returns (health, false):
--     damage arrives from gameplay code that may be fed by client intent, so bad values are dropped, not thrown.
--   * Health is clamped to [0, maxHealth]; amount 0 is a valid no-op.
--   * Death is idempotent: `died` is true exactly once, on the hit that takes health to 0. Any damage after
--     death changes nothing and returns (0, false).
--
-- Usage:
--   local h = ZombieHealth.new(150)
--   local health, died = h.applyDamage(100) --> 50, false
--   health, died = h.applyDamage(999)       --> 0, true
--   health, died = h.applyDamage(10)        --> 0, false

export type Health = {
	applyDamage: (amount: number) -> (number, boolean),
	getHealth: () -> number,
	getMaxHealth: () -> number,
	isDead: () -> boolean,
}

local ZombieHealth = {}

local function isFinite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

-- True when `amount` is an acceptable damage value (finite number >= 0).
function ZombieHealth.isValidDamage(amount: any): boolean
	return type(amount) == "number" and isFinite(amount) and amount >= 0
end

function ZombieHealth.new(maxHealth: number): Health
	if type(maxHealth) ~= "number" or not isFinite(maxHealth) or maxHealth <= 0 then
		error(string.format("ZombieHealth: maxHealth must be a finite number > 0, got %s", tostring(maxHealth)), 2)
	end

	local health = maxHealth
	local dead = false

	local function applyDamage(amount: number): (number, boolean)
		if dead or not ZombieHealth.isValidDamage(amount) then
			return health, false
		end
		health = math.clamp(health - amount, 0, maxHealth)
		if health <= 0 then
			health = 0
			dead = true
			return health, true
		end
		return health, false
	end

	return table.freeze({
		applyDamage = applyDamage,
		getHealth = function(): number
			return health
		end,
		getMaxHealth = function(): number
			return maxHealth
		end,
		isDead = function(): boolean
			return dead
		end,
	})
end

return table.freeze(ZombieHealth)
