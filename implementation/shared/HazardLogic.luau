--!strict
-- HazardLogic: pure per-player hazard timing (D-029). No Roblox APIs (Lune tests).
-- A player state remembers when they entered, when they last were inside, and when the next tick is due.

export type PlayerHazard = { kind: string?, enteredAt: number?, lastInside: number, nextTick: number }

local HazardLogic = {}

function HazardLogic.new(): PlayerHazard
	return { kind = nil, enteredAt = nil, lastInside = -math.huge, nextTick = 0 }
end

-- One step. insideKind: the hazard kind the player stands in now (nil = outside).
-- Returns the damage FRACTION of max health to apply now (0 for none) and the kind that is active (for the HUD).
function HazardLogic.step(s: PlayerHazard, insideKind: string?, now: number, cfg: any): (number, string?)
	if insideKind then
		if s.enteredAt == nil or s.kind ~= insideKind then
			s.enteredAt = now
			s.nextTick = now + cfg.ENTRY_GRACE
		end
		s.kind = insideKind
		s.lastInside = now
	end
	if s.kind == nil then
		return 0, nil
	end
	local spec = cfg.KINDS[s.kind]
	if spec == nil then
		s.kind = nil
		return 0, nil
	end
	if insideKind == nil then
		s.enteredAt = nil
		if now - s.lastInside > spec.linger then
			s.kind = nil
			return 0, nil
		end
	end
	if now >= s.nextTick then
		s.nextTick = now + cfg.TICK
		return spec.damageFraction, s.kind
	end
	return 0, s.kind
end

-- Damage that respects the floor: never below minFraction x max (returns 0 when already at / under it).
function HazardLogic.clampDamage(health: number, maxHealth: number, fraction: number, minFraction: number): number
	local floor = maxHealth * minFraction
	return math.max(0, math.min(fraction * maxHealth, health - floor))
end

return table.freeze(HazardLogic)
