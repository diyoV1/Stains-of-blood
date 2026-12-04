--!strict
-- ZombieVariantConfig (D-044): special zombie types mixed into the normal horde (VariantService).
-- These are OUR designs, not BO3 enemies (BO3 special enemies are UQ: not researched). Every number is a [ROBLOX]
-- HYPOTHESIS balance value to tune in playtests. Pure data, frozen.
--   Sprinter  fast and fragile: always runs at sprint speed x1.25, 70 % health
--   Bloater   swollen, slower; bursts 0.6 s after death and hurts players (and other zombies) nearby
--   Ironhide  armoured brute: x2.5 health, bigger, slower, hits harder, worth more points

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
} :: { [string]: VariantDef }

ZombieVariantConfig.ORDER = { "sprinter", "bloater", "ironhide" }

for _, def in ZombieVariantConfig.VARIANTS do
	table.freeze(def.color)
	table.freeze(def)
end
table.freeze(ZombieVariantConfig.VARIANTS)
table.freeze(ZombieVariantConfig.ORDER)

return table.freeze(ZombieVariantConfig)
