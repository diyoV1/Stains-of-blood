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
	SPAWN_TAG_FOLDER = "DMSpawns", -- Workspace.Map.DMSpawns: parts that mark spawn points (hidden at start)
	KILLFEED_KEEP = 5,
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

-- Has the match ended? (kills reached the limit, or time ran out)
function Logic.isOver(topKills: number, elapsed: number): boolean
	return topKills >= DeathmatchConfig.KILL_LIMIT or elapsed >= DeathmatchConfig.TIME_LIMIT
end

DeathmatchConfig.logic = table.freeze(Logic)
return DeathmatchConfig
