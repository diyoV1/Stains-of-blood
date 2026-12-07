--!strict
-- ZombieVariantLogic (D-044): pure special-zombie rules (Lune-tested). VariantService applies them.

local ZombieVariantLogic = {}

-- Chance (0..1) that a zombie spawned on `round` is special.
function ZombieVariantLogic.chance(round: number, cfg: any): number
	if round < cfg.START_ROUND then
		return 0
	end
	return math.min(cfg.MAX_CHANCE, cfg.BASE_CHANCE + (round - cfg.START_ROUND) * cfg.PER_ROUND)
end

-- Picks a variant id for a zombie on `round`, or nil for a normal zombie. `roll1` decides special or not, `roll2` which
-- one (both in [0, 1)). Only variants with minRound <= round can be picked, weighted by `weight`. D-127: a variant with
-- a `map` only appears on that map (`map` = the current MapSelect id; nil = map-only variants never appear).
local function allowed(def: any, round: number, map: string?): boolean
	return def.minRound <= round and (def.map == nil or def.map == map)
end

-- Loot a hit can steal: STEAL_POINTS, never more than the player has, never negative.
function ZombieVariantLogic.steal(points: number, cfg: any): number
	return math.max(0, math.min(cfg.STEAL_POINTS, math.floor(points)))
end

function ZombieVariantLogic.pick(round: number, cfg: any, roll1: number, roll2: number, map: string?): string?
	if roll1 >= ZombieVariantLogic.chance(round, cfg) then
		return nil
	end
	local total = 0
	for _, id in cfg.ORDER do
		local def = cfg.VARIANTS[id]
		if allowed(def, round, map) then
			total += def.weight
		end
	end
	if total <= 0 then
		return nil
	end
	local r = roll2 * total
	for _, id in cfg.ORDER do
		local def = cfg.VARIANTS[id]
		if allowed(def, round, map) then
			if r < def.weight then
				return id
			end
			r -= def.weight
		end
	end
	return nil
end

-- Bloater burst damage to a player `dist` studs from the centre (0 outside the radius).
function ZombieVariantLogic.burstDamage(dist: number, cfg: any): number
	if dist ~= dist or dist > cfg.BURST_RADIUS then
		return 0
	end
	local t = math.clamp(dist / cfg.BURST_RADIUS, 0, 1)
	local mult = 1 + (cfg.BURST_MIN_MULT - 1) * t
	return math.floor(cfg.BURST_PLAYER_DAMAGE * mult + 0.5)
end

-- D-095 Spitter: may it spit now? `dist` to the target, `sight` = clear line, `since` = s since its last glob.
function ZombieVariantLogic.canSpit(dist: number, sight: boolean, since: number, cfg: any): boolean
	return sight and dist >= cfg.SPIT_MIN and dist <= cfg.SPIT_MAX and since >= cfg.SPIT_COOLDOWN
end

-- D-095: flight time of a glob over `dist` studs (at least 0.5 s).
function ZombieVariantLogic.spitFlight(dist: number, cfg: any): number
	return math.max(0.5, dist / cfg.SPIT_SPEED)
end

return table.freeze(ZombieVariantLogic)
