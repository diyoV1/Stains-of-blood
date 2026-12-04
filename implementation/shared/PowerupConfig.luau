--!strict
-- PowerupConfig: zombie drops (PowerupService, decision D-043). Research: research/zombies/powerups.md.
-- Format: -- value — source — [ORIGIN] CONFIDENCE. Pure data, frozen. Names are our own (D-004, roblox-mapping.md).
-- S01 = ate47/bo3-source @ fe040b1, scripts/zm/_zm_powerups.gsc unless another file is named.

export type PowerupDef = {
	id: string,
	displayName: string,
	short: string, -- 1-2 letters on the pickup and the HUD
	color: { number }, -- RGB 0-255
	timed: boolean, -- true = lasts DURATION seconds (HUD timer)
}

local PowerupConfig = {}

-- 2000 — `zombie_powerup_drop_increment` (init) — [DECOMP] STRONGLY SUPPORTED
PowerupConfig.DROP_INCREMENT = 2000
-- x1.14 each time the score threshold is crossed — `watch_for_drop` — [DECOMP] STRONGLY SUPPORTED
PowerupConfig.INCREMENT_GROWTH = 1.14
-- 4 drops per round at most — `zombie_powerup_drop_max_per_round` — [DECOMP] STRONGLY SUPPORTED
PowerupConfig.MAX_PER_ROUND = 4
-- 3 % — `powerup_drop`: randomint(100) <= 2 drops without the score flag (values 0, 1, 2) — [DECOMP] STRONGLY SUPPORTED
PowerupConfig.RANDOM_CHANCE = 0.03
-- 30 s — `zombie_powerup_double_points_time`, `zombie_powerup_insta_kill_time` — [DECOMP] STRONGLY SUPPORTED
PowerupConfig.DURATION = 30
-- picking a timed power-up that is already running resets it to DURATION (no stacking) — double_points_powerup — [DECOMP]
PowerupConfig.STACK = false
-- 15 s solid, then 40 blinks: 15 x 0.5 s, 10 x 0.25 s, 15 x 0.1 s = 26.5 s on the ground — `powerup_timeout` — [DECOMP]
PowerupConfig.SOLID_TIME = 15
PowerupConfig.BLINKS = table.freeze({
	table.freeze({ count = 15, step = 0.5 }),
	table.freeze({ count = 10, step = 0.25 }),
	table.freeze({ count = 15, step = 0.1 }),
})
-- 64 units (range_squared 4096) — `powerup_grab` — [DECOMP]; converted to studs as a [ROBLOX] HYPOTHESIS (UNITS_TO_STUDS
-- is still undecided, D-002): 5 studs is about a step in front of the character
PowerupConfig.GRAB_RADIUS = 5
-- the pickup floats 40 units above the drop point — `powerup_drop` — [DECOMP]; [ROBLOX] HYPOTHESIS 2.5 studs
PowerupConfig.HOVER = 2.5
-- 400 to every player after a Purge — `_zm_powerup_nuke.gsc :: nuke_powerup` — [DECOMP] STRONGLY SUPPORTED
PowerupConfig.NUKE_POINTS = 400
-- Purge kills one zombie every 0.1-0.7 s — `nuke_powerup` randomfloatrange(0.1, 0.7) — [DECOMP] STRONGLY SUPPORTED
PowerupConfig.NUKE_DELAY_MIN = 0.1
PowerupConfig.NUKE_DELAY_MAX = 0.7
-- 200 to every player after a Rebuild — research/zombies/barricades.md (start_carpenter_new) — [DECOMP] STRONGLY SUPPORTED
PowerupConfig.CARPENTER_POINTS = 200
-- Rebuild only drops when at least 5 windows are fully torn down — barricades.md (func_should_drop_carpenter) — [DECOMP]
PowerupConfig.CARPENTER_MIN_DESTROYED = 5
-- every point award is doubled while Bounty runs (zombie_point_scalar 2, applied in player_add_points) — _zm_score.gsc
-- `player_add_points`, _zm_powerup_double_points.gsc — [DECOMP] STRONGLY SUPPORTED
PowerupConfig.DOUBLE_POINTS_SCALAR = 2
-- Deathtouch does not one-shot the boss — [HYPOTHESIS] (BO3 bosses use their own damage rules, not researched)
PowerupConfig.INSTA_KILL_SPARES_BOSS = true
-- Kills that no player made (Purge, hazards, exploding zombies) never drop — [HYPOTHESIS]
PowerupConfig.PLAYER_KILLS_ONLY = true
-- Max Ammo refills the reserve only (BO3 `givemaxammo` = stock); the magazine is untouched — _zm_powerup_full_ammo.gsc
PowerupConfig.FULL_AMMO_RESERVE_ONLY = true

-- The drop pool (BO3 base set: full_ammo, nuke, double_points, insta_kill, carpenter — [DECOMP]). Shuffled bag order.
PowerupConfig.POWERUPS = {
	full_ammo = { id = "full_ammo", displayName = "Resupply", short = "RS", color = { 232, 196, 92 }, timed = false },
	nuke = { id = "nuke", displayName = "Purge", short = "PG", color = { 255, 120, 40 }, timed = false },
	double_points = {
		id = "double_points",
		displayName = "Bounty",
		short = "x2",
		color = { 220, 40, 40 },
		timed = true,
	},
	insta_kill = {
		id = "insta_kill",
		displayName = "Deathtouch",
		short = "DT",
		color = { 210, 210, 220 },
		timed = true,
	},
	carpenter = { id = "carpenter", displayName = "Rebuild", short = "RB", color = { 150, 110, 70 }, timed = false },
} :: { [string]: PowerupDef }

PowerupConfig.ORDER = { "full_ammo", "nuke", "double_points", "insta_kill", "carpenter" }

-- ReplicatedStorage folder + GameState attribute names (presentation only; the server decides everything).
PowerupConfig.REMOTES_FOLDER = "PowerupRemotes" -- [ROBLOX]
PowerupConfig.END_ATTRIBUTE_PREFIX = "PowerupEnd_" -- GameState attribute: server time a timed power-up ends (0 = off)

for _, def in PowerupConfig.POWERUPS do
	table.freeze(def.color)
	table.freeze(def)
end
table.freeze(PowerupConfig.POWERUPS)
table.freeze(PowerupConfig.ORDER)

return table.freeze(PowerupConfig)
