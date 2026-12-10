--!strict
-- DeathmatchConfig (2026-12-05, owner: "start working on the pvp mode with a small death match map"; D-090).
-- Free-for-all: every player against every other, first to KILL_LIMIT kills or the most kills when TIME_LIMIT ends.
-- Research: research/game-design/deathmatch-mode.md. Not a BO3 Zombies mechanic: values are our own tuning.
-- Pure data + rules (Lune-tested: Deathmatch.spec).

local DeathmatchConfig = {
	MODE = "Deathmatch", -- ServerStorage.Maps.<Id> attribute Mode / ReplicatedStorage attribute GameMode
	KILL_LIMIT = 20, -- [HYPOTHESIS] genre-typical small-lobby free-for-all target
	TIME_LIMIT = 480, -- s (8 min) — [HYPOTHESIS]
	RESPAWN_DELAY = 3, -- s on the death camera before respawning — [HYPOTHESIS]
	SPAWN_SHIELD = 2, -- s of no damage after a spawn (spawn-kill guard; ends early when you fire) — [HYPOTHESIS]
	RESULTS_TIME = 12, -- s the winner screen shows before the next match — [HYPOTHESIS]
	MAX_HEALTH = 100,
	REGEN_DELAY = 4, -- s without damage before health comes back — [HYPOTHESIS]
	REGEN_PER_SECOND = 40,
	-- damage = weapon DAMAGE x distance falloff x location multiplier x DAMAGE_SCALE — [HYPOTHESIS] (tuned so an
	-- assault rifle needs 3 body shots or 2 head + 1, i.e. a short but not instant time to kill)
	DAMAGE_SCALE = 1,
	HEAD_MULT = 1.6,
	BODY_MULT = 1,
	LIMB_MULT = 0.85,
	-- every spawn gets one primary from this list (random) and the sidearm; ammo is full each life
	PRIMARIES = { "harrow_smg", "bastion_ar", "ridgeback_ar", "gravel_12", "warden_dmr" },
	SIDEARM = "cinder_p9",
	-- D-119: your MAIN GUN is your free-for-all primary when it is one of these regular guns (no wonder weapons,
	-- launchers or the blade: PvP stays fair); anything else gets a random PRIMARIES gun as before.
	MAIN_GUN_OK = {
		"harrow_smg",
		"bastion_ar",
		"ridgeback_ar",
		"gravel_12",
		"warden_dmr",
		"bulwark_lmg",
		"thresher_rx",
		"wasp_mp",
		"hushline_pdw",
		"quartet_sg",
	},
	SPAWN_TAG_FOLDER = "DMSpawns", -- Workspace.Map.DMSpawns: parts that mark spawn points (hidden at start)
	KILLFEED_KEEP = 5,
	-- D-132 rewards: XP per kill, for playing a match to the end (with MIN_REWARD_PLAYERS+ players) and for winning it;
	-- the winner also gets Blood Sigils (CosmeticsConfig.SIGILS.PER_PVP_WIN). [HYPOTHESIS]
	XP_KILL = 25,
	XP_MATCH = 150,
	XP_WIN = 400,
	MIN_REWARD_PLAYERS = 2,
	-- D-103 rules, picked in the menu with the PvP map (MapSelect.Choose(mapId, rulesId)) and published as
	-- ReplicatedStorage attribute RULES_ATTRIBUTE. "ffa" = the D-090 free-for-all. "gungame" = everyone starts with the
	-- first gun of GUN_GAME; each kill swaps you to the next one; a kill with the last gun wins (your kills are your
	-- place on the ladder, so the leader / limit / results logic is shared). [HYPOTHESIS] ladder order.
	RULES_ATTRIBUTE = "PvpRules",
	DEFAULT_RULES = "ffa",
	RULES = {
		{ id = "ffa", name = "Free-for-all", blurb = "Every player for themselves. First to 20 kills wins." },
		{
			id = "team",
			name = "Team Deathmatch",
			blurb = "Two sides. No friendly fire. First side to 40 kills wins.",
		},
		{
			id = "gungame",
			name = "Gun Game",
			blurb = "Every kill swaps your gun for the next one. Score a kill with the last gun to win.",
		},
	},
	-- D-135 Team Deathmatch: two sides, no friendly fire, first side to TEAM_KILL_LIMIT. [HYPOTHESIS]
	TEAM_KILL_LIMIT = 40,
	TEAM_ATTRIBUTE = "DMTeam", -- Player attribute: 1 | 2
	TEAM_NAMES = { "BLOOD", "BONE" },
	TEAM_COLORS = { { 215, 45, 35 }, { 120, 190, 235 } }, -- two hues that stay apart for colour-blind eyes
	GUN_GAME = {
		"bulwark_lmg",
		"ridgeback_ar",
		"bastion_ar",
		"thresher_rx",
		"warden_dmr",
		"harrow_smg",
		"wasp_mp",
		"hushline_pdw",
		"quartet_sg",
		"gravel_12",
		"ember_38",
		"cinder_p9",
	},
}

local Logic = {}

-- Damage one bullet does to a player. `location` is WeaponMath.locationOf's result.
function Logic.damage(baseDamage: number, falloff: number, location: string): number
	local c = DeathmatchConfig
	local mult = if location == "head"
		then c.HEAD_MULT
		elseif location == "torso_upper" then c.BODY_MULT
		else c.LIMB_MULT
	return math.max(0, baseDamage * falloff * mult * c.DAMAGE_SCALE)
end

-- The spawn index whose nearest enemy is farthest away (ties: the lower index; no enemies: `fallback`).
-- `spawns` and `enemies` are positions as {x, y, z} tables, so this runs in Lune.
function Logic.pickSpawn(spawns: { { number } }, enemies: { { number } }, fallback: number): number
	if #spawns == 0 then
		return 0
	end
	if #enemies == 0 then
		return math.clamp(fallback, 1, #spawns)
	end
	local best, bestDist = 1, -1
	for i, s in spawns do
		local nearest = math.huge
		for _, e in enemies do
			local dx, dy, dz = s[1] - e[1], s[2] - e[2], s[3] - e[3]
			nearest = math.min(nearest, dx * dx + dy * dy + dz * dz)
		end
		if nearest > bestDist then
			best, bestDist = i, nearest
		end
	end
	return best
end

-- Who leads: the highest kills, ties broken by fewer deaths, then by name. nil with no players.
export type Score = { name: string, kills: number, deaths: number }
function Logic.leader(scores: { Score }): Score?
	local best: Score? = nil
	for _, s in scores do
		local b = best
		if
			b == nil
			or s.kills > b.kills
			or (s.kills == b.kills and s.deaths < b.deaths)
			or (s.kills == b.kills and s.deaths == b.deaths and s.name < b.name)
		then
			best = s
		end
	end
	return best
end

-- Has the match ended? (kills reached the limit, or time ran out). `limit` defaults to KILL_LIMIT.
function Logic.isOver(topKills: number, elapsed: number, limit: number?): boolean
	return topKills >= (limit or DeathmatchConfig.KILL_LIMIT) or elapsed >= DeathmatchConfig.TIME_LIMIT
end

-- D-103: a valid rules id? (anything else plays the default)
function Logic.isRules(id: any): boolean
	for _, r in DeathmatchConfig.RULES do
		if r.id == id then
			return true
		end
	end
	return false
end

-- D-119: the free-for-all primary: the player's main gun when allowed, else `random` (a PRIMARIES pick).
function Logic.primaryFor(mainGun: any, random: string): string
	if type(mainGun) == "string" and table.find(DeathmatchConfig.MAIN_GUN_OK, mainGun) then
		return mainGun
	end
	return random
end

-- Kills needed to win under these rules.
function Logic.killLimit(rules: string): number
	if rules == "gungame" then
		return #DeathmatchConfig.GUN_GAME
	end
	return if rules == "team" then DeathmatchConfig.TEAM_KILL_LIMIT else DeathmatchConfig.KILL_LIMIT
end

-- D-135: the side a new player joins (the smaller one; level: the one that is behind, else 1).
function Logic.teamFor(sizes: { number }, scores: { number }): number
	if sizes[1] ~= sizes[2] then
		return if sizes[1] < sizes[2] then 1 else 2
	end
	return if scores[2] < scores[1] then 2 else 1
end

-- The leading side (0 = level).
function Logic.leadingTeam(scores: { number }): number
	return if scores[1] == scores[2] then 0 elseif scores[1] > scores[2] then 1 else 2
end

-- Gun Game: the gun for a player with `kills` kills (the last gun once at or past the end).
function Logic.gunFor(kills: number): string
	local ladder = DeathmatchConfig.GUN_GAME
	return ladder[math.clamp(math.floor(kills) + 1, 1, #ladder)]
end

DeathmatchConfig.logic = table.freeze(Logic)
return DeathmatchConfig
