--!strict
-- ShieldConfig (gap step 14, owner go 2026-12-05): the "Coffin Lid", our buildable shield.
-- BO3 rules (S01 `_zm_weap_riotshield.gsc`, `craftables/_zm_craft_shield.gsc`, read 2026-12-05 — [DECOMP] STRONGLY
-- SUPPORTED): the shield is crafted from 3 pieces found around the map at a build table; when it is STOWED on the back
-- it blocks the whole hit (`riotshield_stowed_block_fraction` = 1) from zombies BEHIND the player (facing dot < -0.2);
-- when held it blocks hits from the front (dot > 0.2); blocked damage is taken by the shield, which breaks at 0.
-- UNKNOWN: shield hit points (weapon asset data) -> MAX_HEALTH [HYPOTHESIS], UQ-044. Our simplifications: worn on the
-- back only (no held mode), parts are shared by the team, any player can take one from the built bench.
-- Pure data + rules (Lune-tested: Shield.spec).

local ShieldConfig = table.freeze({
	DISPLAY_NAME = "Coffin Lid",
	PART_NAMES = table.freeze({
		shield_part_1 = "Lid Plank",
		shield_part_2 = "Iron Hinge",
		shield_part_3 = "Leather Strap",
	}),
	PARTS_NEEDED = 3,
	MAX_HEALTH = 1500, -- [HYPOTHESIS] (about 33 zombie hits at 45)
	BEHIND_DOT = -0.2, -- stowed: blocks when dot(look, toAttacker) < this
	HEALTH_ATTRIBUTE = "ShieldHealth", -- Player attribute (number; nil = no shield)
	PARTS_ATTRIBUTE = "ShieldParts", -- GameState attribute: parts found (0..3)
	BUILT_ATTRIBUTE = "ShieldBuilt", -- GameState attribute: bench has built it
	BUILD_TIME = 2.5, -- s hold at the bench
})

local Logic = {}

-- Does the stowed shield take a hit from an attacker in direction (tx, tz) from the player who looks along (lx, lz)?
function Logic.blocks(lx: number, lz: number, tx: number, tz: number): boolean
	local ll = math.sqrt(lx * lx + lz * lz)
	local tl = math.sqrt(tx * tx + tz * tz)
	if ll < 1e-6 or tl < 1e-6 then
		return false
	end
	return (lx * tx + lz * tz) / (ll * tl) < ShieldConfig.BEHIND_DOT
end

-- Shield takes `amount`: returns its health after and the damage that still reaches the player (only when it breaks
-- on this hit the rest goes through).
function Logic.absorb(health: number, amount: number): (number, number)
	if health >= amount then
		return health - amount, 0
	end
	return 0, amount - math.max(0, health)
end

return {
	config = ShieldConfig,
	logic = table.freeze(Logic),
}
