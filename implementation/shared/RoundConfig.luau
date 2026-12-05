--!strict
-- RoundConfig: round loop timings (RoundService, decision D-022). Research: research/zombies/round-management.md.
-- Format: -- value — source — [ORIGIN] CONFIDENCE. Pure data, frozen. Units: seconds.

local RoundConfig = table.freeze({
	-- "GameState" — architecture/networking.md: ReplicatedStorage folder whose attributes the HUD reads — [ROBLOX]
	STATE_FOLDER = "GameState",
	-- true — [ROBLOX] (D-022): the game starts by itself when the first player joins (no lobby / ready-up yet)
	AUTO_START = true,
	-- true — [ROBLOX] (owner, 2026-12-04, next-steps #14): round 1 waits until a player has pressed PLAY (left the main
	-- menu), so nobody is downed behind the menu. The client fires READY_REMOTE once when its menu closes.
	START_AFTER_PLAY = true,
	-- 2.5 s — research/zombies/round-management.md (S01 round_one_up, [DECOMP] STRONGLY SUPPORTED): pause between the round
	-- number going up and the first spawn, rounds 2+
	ROUND_START_BEAT = 2.5,
	-- "RoundRemotes" / "PlayerReady" — [ROBLOX]: ReplicatedStorage folder + RemoteEvent (client -> server, no arguments)
	REMOTES_FOLDER = "RoundRemotes",
	READY_REMOTE = "PlayerReady",
	-- "InGame" — [ROBLOX]: server-set Player attribute, true once that player pressed PLAY
	IN_GAME_ATTRIBUTE = "InGame",
	-- 5 s — [ROBLOX] HYPOTHESIS: delay before round 1 after the first player joins (was Config.DEBUG_AUTOSTART_DELAY)
	START_DELAY = 5,
	-- 10 s — round-management.md `zombie_between_round_time` — [DECOMP] STRONGLY SUPPORTED
	BETWEEN_ROUND_TIME = 10,
	-- 1 s — round-management.md `round_wait` polls every 1 s — [DECOMP] STRONGLY SUPPORTED
	ROUND_END_POLL = 1,
	-- 15 s — round-management.md `zombie_intermission_time` — [DECOMP] HYPOTHESIS that it is the game-over wait (UQ-005)
	GAME_OVER_TIME = 15,
	-- Owner request 2026-12-05 "more zombies each round": OUR tuning on top of the BO3 count (RoundFormulas stays the
	-- research oracle). total = floor(bo3 * COUNT_MULT) + COUNT_PER_ROUND * round — [ROBLOX] HYPOTHESIS, tune in playtest
	COUNT_MULT = 1.5,
	COUNT_PER_ROUND = 2,
})

return RoundConfig
