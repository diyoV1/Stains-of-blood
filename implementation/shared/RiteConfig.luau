--!strict
-- RiteConfig (gap step 15, owner go 2026-12-05): Forge "rites", our take on BO3 alternate ammo types. Re-forging an
-- already forged gun at the Blood Forge costs REPACK_COST and gives it a random rite (never the one it has).
-- BO3 numbers (S01 `aats/_zm_aat_*.gsc` registration: chance per hit, cooldown per attacker, global cooldown;
-- `aat_shared.gsc`; read 2026-12-05 — [DECOMP] STRONGLY SUPPORTED); repack price 2500 [DECOMP] (gap analysis row).
--   ember  = blast furnace: 15 %, 15 s attacker cooldown; zombies within 120 units burn: 7 ticks of health/6, 0.5 s
--   storm  = dead wire:     20 %, 5 s attacker, 2 s global; chain lightning (arc count / range: tesla params, HYPOTHESIS)
--   gale   = thunder wall:  25 %, 10 s attacker; zombies within 180 units of the blast are killed and flung
--   spirit / thrall (D-137) = our versions of the floating gun and the turned zombie; every number [HYPOTHESIS]
-- Unit distances use the lure's factor (1536 units -> 110 studs, ~0.072): [ROBLOX] HYPOTHESIS (D-002 open).
-- Pure data + rules (Lune-tested: Rite.spec).

export type Rite = {
	id: string,
	name: string,
	chance: number, -- per damaging hit
	cooldown: number, -- s, per player
	globalCooldown: number, -- s, for everyone
	radius: number, -- studs
	color: { number },
}

local UNIT = 0.072 -- studs per BO3 unit [HYPOTHESIS]

local RITES: { Rite } = {
	{
		id = "ember",
		name = "Ember Rite",
		chance = 0.15,
		cooldown = 15,
		globalCooldown = 0,
		radius = 120 * UNIT,
		color = { 255, 120, 30 },
	},
	{
		id = "storm",
		name = "Storm Rite",
		chance = 0.2,
		cooldown = 5,
		globalCooldown = 2,
		radius = 12, -- chain jump range [HYPOTHESIS]
		color = { 120, 200, 255 },
	},
	{
		id = "gale",
		name = "Gale Rite",
		chance = 0.25,
		cooldown = 10,
		globalCooldown = 0,
		radius = 180 * UNIT,
		color = { 200, 230, 255 },
	},
	{
		id = "spirit",
		name = "Spirit Rite", -- a ghost gun rises where you hit and shoots the dead around it
		chance = 0.15,
		cooldown = 18,
		globalCooldown = 4,
		radius = 34,
		color = { 150, 235, 255 },
	},
	{
		id = "thrall",
		name = "Thrall Rite", -- the zombie you hit turns on the others, then dies
		chance = 0.15,
		cooldown = 18,
		globalCooldown = 4,
		radius = 8,
		color = { 190, 90, 255 },
	},
}

local byId: { [string]: Rite } = {}
for _, r in RITES do
	byId[r.id] = r
end

local RiteConfig = {
	RITES = RITES,
	REPACK_COST = 2500,
	ATTRIBUTE_PREFIX = "Rite_", -- Player attribute "Rite_<forged weapon id>" = rite id
	EMBER_TICKS = 7,
	EMBER_TICK_TIME = 0.5,
	EMBER_SHARE = 1 / 6, -- of the zombie's health per tick
	STORM_ARCS = 4, -- zombies after the first one [HYPOTHESIS]
	SPIRIT_TIME = 8, -- s the ghost gun shoots
	SPIRIT_EVERY = 0.3, -- s between its shots
	SPIRIT_SHARE = 0.4, -- of a zombie's full health per shot
	THRALL_TIME = 8, -- s
	THRALL_KILLS = 8, -- at most
	THRALL_EVERY = 0.7, -- s between its kills
	BOSS_SHARE = 0.01, -- a rite never takes more than this share of a boss's health per hit
	GALE_MAX = 6, -- zombies flung at most (BO3 loop stops at 6)
}

local Logic = {}

function Logic.get(id: string): Rite?
	return byId[id]
end

-- A rite different from `current` (or any when nil). `r` in [0, 1).
function Logic.pickNew(current: string?, r: number): string
	local choices: { string } = {}
	for _, rite in RITES do
		if rite.id ~= current then
			table.insert(choices, rite.id)
		end
	end
	return choices[math.min(#choices, math.floor(r * #choices) + 1)]
end

-- Does a hit trigger the rite? `roll` in [0, 1); times in s (nil = never triggered).
function Logic.triggers(rite: Rite, roll: number, now: number, lastMine: number?, lastAny: number?): boolean
	if lastMine and now - lastMine < rite.cooldown then
		return false
	end
	if lastAny and now - lastAny < rite.globalCooldown then
		return false
	end
	return roll < rite.chance
end

RiteConfig.logic = table.freeze(Logic)
return RiteConfig
