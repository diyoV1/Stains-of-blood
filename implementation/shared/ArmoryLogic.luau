--!strict
-- ArmoryLogic (D-041): pure rules for the Reliquary box and the Blood Forge (Lune-tested).

local ArmoryLogic = {}

export type Candidate = { id: string, rarity: string }

-- Weighted pick: every candidate not in `owned` weighs weights[rarity] (unknown rarity = 0). `rand01` returns [0, 1).
-- Returns nil when nothing can be rolled.
function ArmoryLogic.rollWeapon(
	candidates: { Candidate },
	weights: { [string]: number },
	owned: { [string]: boolean },
	rand01: () -> number
): string?
	local pool: { Candidate } = {}
	local total = 0
	for _, c in candidates do
		local w = weights[c.rarity] or 0
		if w > 0 and not owned[c.id] then
			table.insert(pool, c)
			total += w
		end
	end
	if total <= 0 then
		return nil
	end
	local r = math.clamp(rand01(), 0, 0.999999) * total
	for _, c in pool do
		r -= weights[c.rarity]
		if r < 0 then
			return c.id
		end
	end
	return pool[#pool].id
end

-- Does this roll make the box leave? Never before minRolls rolls at the current spot.
function ArmoryLogic.shouldMove(rollsHere: number, minRolls: number, chance: number, rand01: () -> number): boolean
	if rollsHere < minRolls then
		return false
	end
	return rand01() < chance
end

-- Next box spot: any index other than `current` (1..count); current when there is only one.
function ArmoryLogic.nextSpot(current: number, count: number, rand01: () -> number): number
	if count <= 1 then
		return 1
	end
	local pick = math.floor(math.clamp(rand01(), 0, 0.999999) * (count - 1)) + 1
	return if pick >= current then pick + 1 else pick
end

-- Seconds between gun swaps while the box spins: fast at first, slowing to a stop at the end (t = 0..1).
function ArmoryLogic.cycleInterval(t: number): number
	local a = math.clamp(t, 0, 1)
	return 0.08 + 0.32 * a * a
end

-- Can this weapon go into the forge? Needs a forged twin; forged guns cannot be forged again.
function ArmoryLogic.canForge(forgedId: string?): boolean
	return forgedId ~= nil
end

return table.freeze(ArmoryLogic)
