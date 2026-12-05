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

-- Gap step 11 (2026-12-05): BO3 move chance for this use (`_zm_magicbox.gsc :: treasure_chest_should_move` [DECOMP]
-- STRONGLY SUPPORTED). `uses` counts this roll (1 = first roll at the spot). Before 4 uses: never. 4-7 uses: 15 %.
-- 8+ uses at a spot when the box has never moved: certain. After a move: 8-12 uses 30 %, 13+ 50 %.
function ArmoryLogic.moveChance(uses: number, movedBefore: boolean): number
	if uses < 4 then
		return 0
	elseif uses < 8 then
		return 0.15
	elseif not movedBefore then
		return 1
	elseif uses <= 12 then
		return 0.3
	end
	return 0.5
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
