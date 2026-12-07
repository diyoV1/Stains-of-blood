--!strict
-- ZombieVariantConfig (D-044): special zombie types mixed into the normal horde (VariantService).
-- These are OUR designs, not BO3 enemies (BO3 special enemies are UQ: not researched). Every number is a [ROBLOX]
-- HYPOTHESIS balance value to tune in playtests. Pure data, frozen.
--   Sprinter  fast and fragile: always runs at sprint speed x1.25, 70 % health
--   Bloater   swollen, slower; bursts 0.6 s after death and hurts players (and other zombies) nearby
--   Ironhide  armoured brute: x2.5 health, bigger, slower, hits harder, worth more points
--   Spitter   (D-095) keeps walking at you but, from SPIT_MIN..SPIT_MAX studs with a clear line, lobs an acid glob at
--             where you are heading; it splashes on landing and leaves a burning puddle for PUDDLE_TIME s
--   D-127 map specials (only on their map, `map` = MapSelect id):
--   Grave Robber (Hollowmere) each hit steals up to STEAL_POINTS Blood from you and it glows gold while it carries
--             any; whoever kills it gets everything it carried x STEAL_RETURN back (on top of the kill points)
--   Hot One   (Zone-7) irradiated: every RAD_TICK s it burns RAD_DAMAGE into every standing player within RAD_RADIUS

export type VariantDef = {
	id: string,
	displayName: string,
	minRound: number, -- first round it can appear
	weight: number, -- share among the variants once unlocked
	healthMult: number,
	speedMult: number, -- multiplies the walk / run speed (ZombieAIService reads the SpeedMult attribute)
	damageMult: number, -- multiplies the melee damage (DamageMult attribute)
	scale: number, -- body scale (1 = normal)
	color: { number }, -- RGB tint (Highlight)
	bonusPoints: number, -- extra points to the killer on top of the normal kill points
	forceSprint: boolean,
	map: string?, -- D-127: only on this map (nil = every map)
}

local ZombieVariantConfig = {}

-- Chance that a spawned zombie is special: starts at BASE_CHANCE on START_ROUND, +PER_ROUND each round, capped at MAX.
ZombieVariantConfig.START_ROUND = 3
ZombieVariantConfig.BASE_CHANCE = 0.06
ZombieVariantConfig.PER_ROUND = 0.015
ZombieVariantConfig.MAX_CHANCE = 0.3

-- Bloater burst.
ZombieVariantConfig.BURST_FUSE = 0.6 -- s after death
ZombieVariantConfig.BURST_RADIUS = 9 -- studs
ZombieVariantConfig.BURST_PLAYER_DAMAGE = 45 -- at the centre; linear down to BURST_MIN_MULT at the edge
ZombieVariantConfig.BURST_MIN_MULT = 0.3
ZombieVariantConfig.BURST_ZOMBIE_DAMAGE = 400 -- the burst hurts other zombies too (no points)

-- Spitter (D-095).
ZombieVariantConfig.SPIT_MIN = 10 -- studs: closer than this it just claws
ZombieVariantConfig.SPIT_MAX = 38
ZombieVariantConfig.SPIT_COOLDOWN = 5 -- s between globs (first glob after a random 1..COOLDOWN s)
ZombieVariantConfig.SPIT_WINDUP = 0.45 -- s from the attack pose to the throw
ZombieVariantConfig.SPIT_SPEED = 32 -- studs/s along the ground (flight time = distance / speed, at least 0.5 s)
ZombieVariantConfig.SPIT_LEAD = 0.6 -- share of the target's velocity x flight time added to the aim point
ZombieVariantConfig.SPLASH_RADIUS = 4
ZombieVariantConfig.SPLASH_DAMAGE = 20
ZombieVariantConfig.PUDDLE_RADIUS = 5
ZombieVariantConfig.PUDDLE_TIME = 6
ZombieVariantConfig.PUDDLE_TICK = 0.5
ZombieVariantConfig.PUDDLE_DAMAGE = 6 -- per tick while standing in it

-- D-127 Grave Robber (Hollowmere) and Hot One (Zone-7).
ZombieVariantConfig.STEAL_POINTS = 150 -- Blood per hit (never more than the player has)
ZombieVariantConfig.STEAL_RETURN = 1.5 -- the killer gets the loot x this
ZombieVariantConfig.RAD_RADIUS = 7 -- studs
ZombieVariantConfig.RAD_TICK = 1 -- s
ZombieVariantConfig.RAD_DAMAGE = 5 -- per tick

ZombieVariantConfig.VARIANTS = {
	sprinter = {
		id = "sprinter",
		displayName = "Sprinter",
		minRound = 3,
		weight = 5,
		healthMult = 0.7,
		speedMult = 1.25,
		damageMult = 0.8,
		scale = 0.95,
		color = { 255, 200, 60 },
		bonusPoints = 20,
		forceSprint = true,
	},
	bloater = {
		id = "bloater",
		displayName = "Bloater",
		minRound = 5,
		weight = 3,
		healthMult = 1.4,
		speedMult = 0.85,
		damageMult = 1,
		scale = 1.1,
		color = { 120, 230, 60 },
		bonusPoints = 30,
		forceSprint = false,
	},
	ironhide = {
		id = "ironhide",
		displayName = "Ironhide",
		minRound = 8,
		weight = 2,
		healthMult = 2.5,
		speedMult = 0.8,
		damageMult = 1.6,
		scale = 1.25,
		color = { 150, 170, 200 },
		bonusPoints = 60,
		forceSprint = false,
	},
	spitter = {
		id = "spitter",
		displayName = "Spitter",
		minRound = 6,
		weight = 3,
		healthMult = 0.9,
		speedMult = 0.9,
		damageMult = 0.8,
		scale = 1,
		color = { 170, 90, 230 },
		bonusPoints = 40,
		forceSprint = false,
	},
	graverobber = {
		id = "graverobber",
		displayName = "Grave Robber",
		minRound = 6,
		weight = 3,
		healthMult = 1.2,
		speedMult = 1.1,
		damageMult = 0.7,
		scale = 0.95,
		color = { 90, 70, 50 },
		bonusPoints = 50,
		forceSprint = true,
		map = "Hollowmere",
	},
	hotone = {
		id = "hotone",
		displayName = "Hot One",
		minRound = 6,
		weight = 3,
		healthMult = 1.5,
		speedMult = 0.9,
		damageMult = 1,
		scale = 1.05,
		color = { 120, 255, 70 },
		bonusPoints = 50,
		forceSprint = false,
		map = "Zone7",
	},
} :: { [string]: VariantDef }

ZombieVariantConfig.ORDER = { "sprinter", "bloater", "ironhide", "spitter", "graverobber", "hotone" }

for _, def in ZombieVariantConfig.VARIANTS do
	table.freeze(def.color)
	table.freeze(def)
end
table.freeze(ZombieVariantConfig.VARIANTS)
table.freeze(ZombieVariantConfig.ORDER)

return table.freeze(ZombieVariantConfig)
