--!strict
-- BarricadeConfig: window boards, tearing and repair (BarricadeService, decision D-026).
-- Research: research/zombies/barricades.md. Format: -- value — source — [ORIGIN] CONFIDENCE. Pure data, frozen.
-- Board count and attack spots stay in Config (BARRICADE_BOARD_COUNT / BARRICADE_ATTACK_SPOTS, map-markers.md).

local BarricadeConfig = table.freeze({
	-- 1.5 s per board — stock time = grab/hold/pull animation length, value UNKNOWN (UQ-021) — [HYPOTHESIS]
	TEAR_INTERVAL = 1.5,
	-- D-133 reach-through: instead of pulling a board a zombie swings at a player within REACH_RANGE of it and
	-- REACH_WINDOW of the window, with this chance — `notetrackboardmelee`, zombie_reachin_freq 50 — chance [DECOMP]
	-- STRONGLY SUPPORTED; distances (109.8 / 51 units) converted by hand — [ROBLOX] HYPOTHESIS
	REACH_CHANCE = 0.5,
	REACH_RANGE = 6.5,
	REACH_WINDOW = 4.5,
	-- 1 s after each repaired board — `blocker_trigger_think` loop wait — [DECOMP] STRONGLY SUPPORTED
	REPAIR_INTERVAL = 1,
	-- 10 points per repaired board — default `cost` — [DECOMP] STRONGLY SUPPORTED
	REPAIR_REWARD = 10,
	-- per-round repair cap = min(CAP_PER_ROUND x round, CAP_MAX); pay only while the new total is strictly below it
	-- — `round_think` / `handle_post_board_repair_rewards` — [DECOMP] STRONGLY SUPPORTED
	CAP_PER_ROUND = 50,
	CAP_MAX = 500,
	-- 7 studs — repair prompt reach. BO3 trigger radius 94.21 units; unit->stud conversion is open — [ROBLOX] HYPOTHESIS
	REPAIR_DISTANCE = 7,
	-- 4 studs — server-side slack on the repair distance (lag) — [ROBLOX] HYPOTHESIS
	REPAIR_DISTANCE_SLACK = 4,
	-- 0.25 s — the prompt must be held this long before repairs start (stock: Use held > 250 ms [DECOMP]) — [ROBLOX]
	HOLD_TO_START = 0.25,
})

return BarricadeConfig
