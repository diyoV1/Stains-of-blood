--!strict
-- RoundConfig: round loop timings (RoundService, decision D-022). Research: research/zombies/round-management.md.
-- Format: -- value — source — [ORIGIN] CONFIDENCE. Pure data, frozen. Units: seconds.

local RoundConfig = table.freeze({
	-- "GameState" — architecture/networking.md: ReplicatedStorage folder whose attributes the HUD reads — [ROBLOX]
	STATE_FOLDER = "GameState",
	-- true — [ROBLOX] (D-022): the game starts by itself when the first player joins (no lobby / ready-up yet)
	AUTO_START = true,
	-- 5 s — [ROBLOX] HYPOTHESIS: delay before round 1 after the first player joins (was Config.DEBUG_AUTOSTART_DELAY)
	START_DELAY = 5,
	-- 10 s — round-management.md `zombie_between_round_time` — [DECOMP] STRONGLY SUPPORTED
	BETWEEN_ROUND_TIME = 10,
	-- 1 s — round-management.md `round_wait` polls every 1 s — [DECOMP] STRONGLY SUPPORTED
	ROUND_END_POLL = 1,
	-- 15 s — round-management.md `zombie_intermission_time` — [DECOMP] HYPOTHESIS that it is the game-over wait (UQ-005)
	GAME_OVER_TIME = 15,
})

return RoundConfig
