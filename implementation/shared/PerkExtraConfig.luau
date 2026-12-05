--!strict
-- PerkExtraConfig (D-087, owner go "do all" 2026-12-05): Static Coil (shock on reload), Black Silk (webs) and the Bone Dice
-- random perk machine. Research: research/zombies/perks-extra.md (ate47/bo3-source @ fe040b1). Names are ours.
-- Distances: BO3 units x ~0.072 studs (the lure / rite factor; D-002 open) — [ROBLOX] HYPOTHESIS.
-- Pure data + rules (Lune-tested: PerkExtra.spec).

local PerkExtraConfig = {
	-- Static Coil — `_zm_perk_electric_cherry.gsc :: electric_cherry_reload_attack` — [DECOMP] STRONGLY SUPPORTED
	COIL_RADIUS_FULL = 2.3, -- studs when reloading a full-ish mag (32 units)
	COIL_RADIUS_EMPTY = 9.2, -- studs when reloading an empty mag (128 units)
	COIL_DAMAGE_FULL = 1,
	COIL_DAMAGE_EMPTY = 1045,
	COIL_LIMITS = { 0, 8, 4, 2 }, -- zombies hit by the 1st, 2nd, 3rd, 4th reload in a row (0 = no limit); 5th+ = none
	COIL_RESET = 3.25, -- s without a reload before the count resets (0.25 + 3, `electric_cherry_cooldown_timer`)
	COIL_STUN = 4, -- s a survivor is stunned (`electric_cherry_stun`)
	COIL_STUN_SPEED = 0.15, -- move speed while stunned — [HYPOTHESIS] (BO3: ignoreall, shock anim)
	COIL_KILL_POINTS = 40,
	COIL_STEP = 0.1, -- s between zombies (closest first)
	COIL_DOWN_RADIUS = 36, -- studs (500 units, `electric_cherry_laststand`)
	COIL_DOWN_DAMAGE = 1000,

	-- Black Silk — `_zm_perk_widows_wine.gsc` — [DECOMP] STRONGLY SUPPORTED
	SILK_KNIFE_CHANCE = 0.5, -- a knife hit webs the zombie
	SILK_COCOON_RADIUS = 7.2, -- studs (100 units) from the blast / hit point: cocoon, else slow
	SILK_COCOON_TIME = 16,
	SILK_COCOON_SPEED = 0.1,
	SILK_COCOON_TICKS = 10, -- 10 points every TIME / TICKS s
	SILK_SLOW_TIME = 12,
	SILK_SLOW_SPEED = 0.7,
	SILK_SLOW_TICKS = 6,
	SILK_TICK_POINTS = 10,
	SILK_BLAST_RADIUS = 10, -- studs: frag / contact web blast reach — [HYPOTHESIS] (web grenade asset UNKNOWN)
	SILK_CONTACT_COOLDOWN = 1, -- s between contact blasts — [HYPOTHESIS] (stops one swarm emptying all frags at once)

	-- Bone Dice — `_zm_perk_random.gsc :: machine_think` — [DECOMP] STRONGLY SUPPORTED
	DICE_SPIN = 4, -- s (1 + 3 bottle cycling)
	DICE_GRAB = 10, -- s to take the offered perk
	DICE_PERK_ID = "perk_random", -- slot ItemId for the machine
}

local Logic = {}

-- Radius (studs) and damage of a Static Coil shock for a reload started with `mag` of `magMax` rounds.
function Logic.coil(mag: number, magMax: number): (number, number)
	local c = PerkExtraConfig
	local f = if magMax > 0 then math.clamp(mag / magMax, 0, 1) else 0
	-- linear_map(f, 1, 0, a, b): f = 1 -> a, f = 0 -> b
	return c.COIL_RADIUS_FULL + (c.COIL_RADIUS_EMPTY - c.COIL_RADIUS_FULL) * (1 - f),
		c.COIL_DAMAGE_FULL + (c.COIL_DAMAGE_EMPTY - c.COIL_DAMAGE_FULL) * (1 - f)
end

-- How many zombies the n-th reload in a row may hit: nil = no limit, 0 = none.
function Logic.coilLimit(n: number): number?
	local l = PerkExtraConfig.COIL_LIMITS[n]
	if l == nil then
		return 0
	end
	return if l == 0 then nil else l
end

-- "cocoon" within the cocoon radius of the hit / blast point, else "slow".
function Logic.webKind(distance: number): string
	return if distance <= PerkExtraConfig.SILK_COCOON_RADIUS then "cocoon" else "slow"
end

-- The first perk of `order` (already shuffled) that is not in `owned`; nil when the player has them all.
function Logic.pickPerk(order: { string }, owned: { string }): string?
	for _, id in order do
		if not table.find(owned, id) then
			return id
		end
	end
	return nil
end

PerkExtraConfig.logic = table.freeze(Logic)
return PerkExtraConfig
