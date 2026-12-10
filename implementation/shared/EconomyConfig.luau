--!strict
-- EconomyConfig: point values (EconomyService, decision D-023). Research: research/economy/points-economy.md.
-- Format: -- value — source — [ORIGIN] CONFIDENCE. Pure data, frozen. Currency display name "Blood" (D-004).
-- Prices (doors, wall-buys) stay in Config as CostKey entries (map-markers.md); they are our own numbers (UQ-014).

local EconomyConfig = table.freeze({
	REMOTES_FOLDER = "EconomyRemotes", -- [ROBLOX] naming
	POINTS_ATTRIBUTE = "Points", -- [ROBLOX] Player attribute the HUD reads (StatusPanel)
	CURRENCY_NAME = "Blood", -- D-004 — [ROBLOX] owner choice

	-- 500 — points-economy.md `init_player_levelvars` (players 1-4) — [DECOMP] STRONGLY SUPPORTED
	START_POINTS = 500,
	-- D-132: joining late: + 350 per round already played, at most 5000 — [ROBLOX] HYPOTHESIS
	JOIN_PER_ROUND = 350,
	JOIN_MAX = 5000,
	-- 10 per damaging hit — points-economy.md `zombie_score_damage_normal` — [DECOMP] STRONGLY SUPPORTED
	HIT_POINTS = 10,
	-- 50 — points-economy.md kill base (1-4 players) — [DECOMP] STRONGLY SUPPORTED
	KILL_BASE = 50,
	-- location bonuses — points-economy.md `player_add_points_kill_bonus` — [DECOMP] STRONGLY SUPPORTED
	KILL_BONUS = table.freeze({
		head = 50,
		helmet = 50,
		neck = 20,
		torso_upper = 10,
		torso_lower = 10,
	}),
	-- 80 — melee kill bonus (replaces the location bonus) — [DECOMP] STRONGLY SUPPORTED (no melee yet)
	KILL_BONUS_MELEE = 80,
	-- 1 — `zombie_point_scalar` (2 during double points; no power-ups yet) — [DECOMP] STRONGLY SUPPORTED
	POINT_SCALAR = 1,
	-- 0.05 — down penalty share (last stand not built yet) — [DECOMP] STRONGLY SUPPORTED
	DOWN_PENALTY = 0.05,
	-- 0.10 — a player bleeds out: every OTHER player loses this share (`no_revive_penalty`) — [DECOMP] STRONGLY SUPPORTED
	NO_REVIVE_PENALTY = 0.10,

	-- Purchases (InteractionService)
	-- 8 studs — [ROBLOX] HYPOTHESIS: ProximityPrompt MaxActivationDistance on doors
	PROMPT_DISTANCE = 8,
	-- 6 studs — [ROBLOX] HYPOTHESIS: extra server-side distance slack (lag) on a purchase
	PURCHASE_DISTANCE_SLACK = 6,
	-- 0.3 s — [ROBLOX] HYPOTHESIS: per-player purchase rate limit
	PURCHASE_MIN_INTERVAL = 0.3,
})

return EconomyConfig
