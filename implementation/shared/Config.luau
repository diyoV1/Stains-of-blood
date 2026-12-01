--!strict
-- Config: every gameplay tunable, with its research citation.
-- Format: -- <value> — <research doc> — <[ORIGIN]> <CONFIDENCE> (+ UQ / decision IDs where relevant)
-- Values are BO3 stock defaults ([DECOMP] ate47/bo3-source @ fe040b1, registry S01) unless stated.
-- Nothing here is VERIFIED yet: decompiled code is capped at STRONGLY SUPPORTED (CLAUDE.md policy).
-- Pure data: no Roblox APIs. Frozen (deeply) so nothing can mutate it at runtime.

export type Config = {
	-- Players
	MIN_PLAYERS: number,
	MAX_PLAYERS: number,

	-- Zombie health per round
	ZOMBIE_HEALTH_START: number,
	ZOMBIE_HEALTH_INCREASE: number,
	ZOMBIE_HEALTH_MULTIPLIER: number,
	ZOMBIE_HEALTH_MULTIPLIER_START_ROUND: number,
	ZOMBIE_HEALTH_OVERFLOW_LIMIT: number,

	-- Zombies per round (round budget)
	ZOMBIE_MAX_AI: number,
	ZOMBIE_AI_PER_PLAYER: number,
	ZOMBIE_COUNT_SOLO_FACTOR: number,
	ZOMBIE_COUNT_ROUND_DIVISOR: number,
	ZOMBIE_COUNT_LATE_ROUND_START: number,
	ZOMBIE_COUNT_LATE_ROUND_FACTOR: number,
	ZOMBIE_COUNT_EARLY_ROUND_SCALE: { number },

	-- Alive at once
	ZOMBIE_AI_LIMIT: number,

	-- Spawn delay
	ZOMBIE_SPAWN_DELAY_BASE: { number },
	ZOMBIE_SPAWN_DELAY_DECAY: number,
	ZOMBIE_SPAWN_DELAY_MIN: number,
	ZOMBIE_SPAWN_DELAY_ROUND_CAP: number,

	-- Movement speed roll
	ZOMBIE_MOVE_SPEED_MULT: number,
	ZOMBIE_MOVE_SPEED_ROLL_SPAN: number,
	ZOMBIE_MOVE_SPEED_ROUND_ONE: number,
	ZOMBIE_SPEED_WALK_MAX: number,
	ZOMBIE_SPEED_RUN_MAX: number,
	ZOMBIE_LAST_SPRINT_MIN_ROUND: number,
	ZOMBIE_LAST_SPRINT_MAX_ROUND: number,

	-- Units
	UNITS_TO_STUDS: number?,

	-- NPCService (Roblox design values)
	ZOMBIE_POOL_SIZE: number,
	ZOMBIE_CORPSE_DESPAWN_DELAY: number,

	-- Zones and spawning
	ZONE_UPDATE_INTERVAL: number,
	ZOMBIE_RESPAWN_DELAY: number,
	SPAWN_LOOP_STEP: number,

	-- Test-map placeholders (D-013) and barricade layout
	DOOR_COST_TEST_D1: number,
	WALLBUY_COST_TEST_WB1: number,
	BARRICADE_ATTACK_SPOTS: number,
	BARRICADE_BOARD_COUNT: number,

	-- Debug
	DEBUG_SHOW_MARKERS: boolean,
	DEBUG_AUTOSTART_ROUND: boolean,
	DEBUG_AUTOSTART_DELAY: number,
	DEBUG_SPAWN_ZOMBIES_ON_START: boolean,
	DEBUG_SPAWN_COUNT: number,
	DEBUG_SPAWN_ROUND: number,
}

local Config: Config = {
	-- Players ---------------------------------------------------------------
	-- 1 — research/zombies/spawning-and-zones.md (spawn delay table starts at 1 player) — [DECOMP] STRONGLY SUPPORTED
	MIN_PLAYERS = 1,
	-- 4 — research/zombies/spawning-and-zones.md (spawn delay table has entries for 1–4 players only) — [DECOMP] STRONGLY SUPPORTED
	MAX_PLAYERS = 4,

	-- Zombie health per round (research/zombies/zombie-health.md) ------------
	-- 150 — research/zombies/zombie-health.md — [DECOMP]+[COMMUNITY] STRONGLY SUPPORTED
	ZOMBIE_HEALTH_START = 150,
	-- 100 — research/zombies/zombie-health.md — [DECOMP]+[COMMUNITY] STRONGLY SUPPORTED (added per round before R10)
	ZOMBIE_HEALTH_INCREASE = 100,
	-- 0.1 — research/zombies/zombie-health.md — [DECOMP] STRONGLY SUPPORTED; step is h += int(h * 0.1), truncated
	-- every round. Community charts are slightly higher from R11 (UQ-001 OPEN); we follow the reference model
	-- (per-step truncation). No alternative mode is offered: the community rule is not precisely documented.
	ZOMBIE_HEALTH_MULTIPLIER = 0.1,
	-- 10 — research/zombies/zombie-health.md — [DECOMP] STRONGLY SUPPORTED (first round using the multiplier)
	ZOMBIE_HEALTH_MULTIPLIER_START_ROUND = 10,
	-- 2147483647 (2^31 - 1) — research/zombies/zombie-health.md — [DECOMP] guard STRONGLY SUPPORTED; the 32-bit
	-- limit itself is [HYPOTHESIS]. If the next value would exceed this, health keeps the previous value (no
	-- reset); with these defaults health stops growing at R162. UQ-003 OPEN: this is also our own cap knob.
	ZOMBIE_HEALTH_OVERFLOW_LIMIT = 2147483647,

	-- Zombies per round (research/zombies/round-management.md) --------------
	-- 24 — research/zombies/round-management.md — [DECOMP] STRONGLY SUPPORTED (base of the round budget)
	ZOMBIE_MAX_AI = 24,
	-- 6 — research/zombies/round-management.md — [DECOMP] STRONGLY SUPPORTED (per-player term)
	ZOMBIE_AI_PER_PLAYER = 6,
	-- 0.5 — research/zombies/round-management.md — [DECOMP] STRONGLY SUPPORTED (solo uses 0.5x instead of (players - 1)x)
	ZOMBIE_COUNT_SOLO_FACTOR = 0.5,
	-- 5 — research/zombies/round-management.md — [DECOMP] STRONGLY SUPPORTED (multiplier = max(1, round / 5))
	ZOMBIE_COUNT_ROUND_DIVISOR = 5,
	-- 10 — research/zombies/round-management.md — [DECOMP] STRONGLY SUPPORTED (from this round, multiplier *= round * 0.15)
	ZOMBIE_COUNT_LATE_ROUND_START = 10,
	-- 0.15 — research/zombies/round-management.md — [DECOMP] STRONGLY SUPPORTED. Evaluated in script order, not as
	-- the community closed form 0.18 * r^2 (UQ-002 OPEN, likely float artefact: e.g. R30 solo = 105, not 104).
	ZOMBIE_COUNT_LATE_ROUND_FACTOR = 0.15,
	-- { 0.25, 0.3, 0.5, 0.7, 0.9 } for R1–R5 — research/zombies/round-management.md — [DECOMP] STRONGLY SUPPORTED
	-- (default max_zombie_func; maps may override, UQ-004). R6+ uses the full total.
	ZOMBIE_COUNT_EARLY_ROUND_SCALE = { 0.25, 0.3, 0.5, 0.7, 0.9 },

	-- Alive at once -----------------------------------------------------------
	-- 24 — research/zombies/spawning-and-zones.md — [DECOMP] STRONGLY SUPPORTED (BO3 zombie_ai_limit);
	-- Roblox value is PROVISIONAL per D-005 (benchmark run M1 only).
	ZOMBIE_AI_LIMIT = 24,

	-- Spawn delay (research/zombies/spawning-and-zones.md) --------------------
	-- { 2.0, 1.5, 0.89, 0.67 } s for 1–4 players — research/zombies/spawning-and-zones.md — [DECOMP] STRONGLY SUPPORTED
	ZOMBIE_SPAWN_DELAY_BASE = { 2.0, 1.5, 0.89, 0.67 },
	-- 0.95 — research/zombies/spawning-and-zones.md — [DECOMP] STRONGLY SUPPORTED (applied once per round after R1)
	ZOMBIE_SPAWN_DELAY_DECAY = 0.95,
	-- 0.1 s — research/zombies/spawning-and-zones.md — [DECOMP] STRONGLY SUPPORTED (floor)
	ZOMBIE_SPAWN_DELAY_MIN = 0.1,
	-- 60 — research/zombies/spawning-and-zones.md — [DECOMP] STRONGLY SUPPORTED (rounds above 60 treated as 60)
	ZOMBIE_SPAWN_DELAY_ROUND_CAP = 60,

	-- Movement speed roll (research/ai/zombie-ai.md) --------------------------
	-- 4 — research/ai/zombie-ai.md — [DECOMP] STRONGLY SUPPORTED (base = round just completed x 4; x2 on BO3 "easy",
	-- not modelled: no difficulty setting in our design)
	ZOMBIE_MOVE_SPEED_MULT = 4,
	-- 35 — research/ai/zombie-ai.md — [DECOMP] STRONGLY SUPPORTED (roll in [base, base + 35))
	ZOMBIE_MOVE_SPEED_ROLL_SPAN = 35,
	-- 1 — research/ai/zombie-ai.md §7 — [DECOMP] STRONGLY SUPPORTED (round 1 base; rolls in [1, 36) -> all walk)
	ZOMBIE_MOVE_SPEED_ROUND_ONE = 1,
	-- 35 — research/ai/zombie-ai.md — [DECOMP] STRONGLY SUPPORTED (roll <= 35 -> walk)
	ZOMBIE_SPEED_WALK_MAX = 35,
	-- 70 — research/ai/zombie-ai.md — [DECOMP] STRONGLY SUPPORTED (roll <= 70 -> run, else sprint)
	ZOMBIE_SPEED_RUN_MAX = 70,
	-- 4 — research/ai/zombie-ai.md — [DECOMP] STRONGLY SUPPORTED (last zombie forced to sprint from this round)
	ZOMBIE_LAST_SPRINT_MIN_ROUND = 4,
	-- 9 — research/ai/zombie-ai.md — [DECOMP] STRONGLY SUPPORTED (... through this round)
	ZOMBIE_LAST_SPRINT_MAX_ROUND = 9,

	-- Units ---------------------------------------------------------------------
	-- nil (UNSET) — project-management/decisions.md D-002, UQ-006 — [ROBLOX] method APPROVED, factor UNKNOWN.
	-- Will be (Roblox reference character height in studs) / (BO3 player height in units). The reference rig is
	-- only PROVISIONAL (R6, D-005) and the BO3 player height is not sourced, so no number is invented here.
	-- Any code converting distances must error while this is nil rather than assume a factor.
	UNITS_TO_STUDS = nil,

	-- NPCService (Roblox design values, not BO3 data) ----------------------------
	-- 12 — architecture/game-systems.md (NPCService "pool") — [ROBLOX] HYPOTHESIS: max idle zombie models kept for
	-- reuse instead of Destroy + rebuild. Half the alive cap; tune after profiling churn at the cap (D-005).
	ZOMBIE_POOL_SIZE = 12,
	-- 1.5 s — architecture/game-systems.md (NPCService) — [ROBLOX] HYPOTHESIS: how long a dead zombie's model stays
	-- before it is despawned/pooled. BO3 corpse lifetime is not researched (UNKNOWN); pure presentation choice.
	ZOMBIE_CORPSE_DESPAWN_DELAY = 1.5,

	-- Zones and spawning --------------------------------------------------------------
	-- 1 s — research/zombies/spawning-and-zones.md — [DECOMP] STRONGLY SUPPORTED (zone manager updates about once per second)
	ZONE_UPDATE_INTERVAL = 1,
	-- 0.1 s — research/zombies/spawning-and-zones.md — [DECOMP] STRONGLY SUPPORTED (respawned/failsafe zombies use a 0.1 s delay)
	ZOMBIE_RESPAWN_DELAY = 0.1,
	-- 0.1 s — [ROBLOX] HYPOTHESIS: poll step of the single spawn loop. Equal to the shortest spawn delay
	-- (ZOMBIE_SPAWN_DELAY_MIN), so the loop never adds more than one step of lateness. Not BO3 data.
	SPAWN_LOOP_STEP = 0.1,

	-- Test-map placeholders (maps/test-arena; architecture/map-markers.md section 9.5, D-013) ----------------
	-- 750 — architecture/map-markers.md §9.5 — [ROBLOX] HYPOTHESIS, TEST PLACEHOLDER, not a BO3 value (door costs UNKNOWN)
	DOOR_COST_TEST_D1 = 750,
	-- 500 — architecture/map-markers.md §9.5 — [ROBLOX] HYPOTHESIS, TEST PLACEHOLDER, not a BO3 value (weapon costs UNKNOWN)
	WALLBUY_COST_TEST_WB1 = 500,
	-- 3 — architecture/map-markers.md §9.5 (D-013) — test placeholder, not research; stock count UNKNOWN (UQ-020)
	BARRICADE_ATTACK_SPOTS = 3,
	-- 6 — research/zombies/barricades.md §3.1 — [COMMUNITY] HYPOTHESIS (UQ-020)
	BARRICADE_BOARD_COUNT = 6,

	-- Debug (development only; keep false in commits meant for play) ----------------
	-- false — [ROBLOX] developer switch: show markers (Transparency 0.7) instead of hiding them (map-markers.md section 2).
	DEBUG_SHOW_MARKERS = false,
	-- false — [ROBLOX] developer switch: Main.server.luau calls SpawnService.startRound(1, players) once a player has
	-- joined and DEBUG_AUTOSTART_DELAY seconds have passed (no RoundService yet, step 5).
	DEBUG_AUTOSTART_ROUND = false,
	-- 5 s — [ROBLOX] developer switch: delay before the autostarted round, after the first player joins.
	DEBUG_AUTOSTART_DELAY = 5,
	-- false — [ROBLOX] developer switch: when true, Main.server.luau spawns DEBUG_SPAWN_COUNT zombies near the
	-- world origin on start so they can be inspected in Studio. Not gameplay data.
	DEBUG_SPAWN_ZOMBIES_ON_START = false,
	-- 3 — [ROBLOX] developer switch: number of debug zombies (capped by ZOMBIE_AI_LIMIT).
	DEBUG_SPAWN_COUNT = 3,
	-- 1 — [ROBLOX] developer switch: round used for the debug zombies' health (R1 = 150).
	DEBUG_SPAWN_ROUND = 1,
}

local function deepFreeze<T>(value: T): T
	if type(value) == "table" and not table.isfrozen(value) then
		for _, child in value :: any do
			deepFreeze(child)
		end
		table.freeze(value :: any)
	end
	return value
end

return deepFreeze(Config)
