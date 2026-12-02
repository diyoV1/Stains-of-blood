--!strict
-- LastStandConfig: down / revive / bleed-out values (PlayerStateService, decision D-024).
-- Research: research/multiplayer/last-stand.md. Format: -- value — source — [ORIGIN] CONFIDENCE. Pure data, frozen.

local LastStandConfig = table.freeze({
	-- 3 s — base revive time, `revive_get_revive_time` — [DECOMP] STRONGLY SUPPORTED
	REVIVE_TIME = 3,
	-- 30 s — bleed-out time. BO3 reads engine dvar `player_lastStandBleedoutTime`; its value is UNKNOWN — [HYPOTHESIS]
	BLEEDOUT_TIME = 30,
	-- 8 studs — revive reach. BO3 radius 75 units, but the unit->stud conversion is an open decision — [ROBLOX] HYPOTHESIS
	REVIVE_DISTANCE = 8,
	-- 4 studs — extra server-side slack on the revive distance check (lag) — [ROBLOX] HYPOTHESIS
	REVIVE_DISTANCE_SLACK = 4,
	-- 1.0 — share of max health a revived player gets back — [HYPOTHESIS] (BO3 value not documented)
	REVIVE_HEALTH_FRACTION = 1,
	-- true — dead players come back at the end of the round (co-op `round_think`) — [DECOMP] STRONGLY SUPPORTED
	RESPAWN_AT_ROUND_END = true,
	-- 2.2 studs — the downed player's camera is lowered this much (client, presentation only) — [ROBLOX]
	DOWNED_CAMERA_DROP = 2.2,
	-- 0 studs/s — downed players cannot crawl yet (downed crawl + sidearm is a later step; BO3 behaviour not yet researched) — [ROBLOX] HYPOTHESIS
	CRAWL_SPEED = 0,
	-- 0.25 s — bleed-out timer tick — [ROBLOX]
	TICK = 0.25,
})

return LastStandConfig
