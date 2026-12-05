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

	-- ZombieAIService (Roblox design values, D-005 PROVISIONAL)
	ZOMBIE_AI_TICK_HZ: number,
	ZOMBIE_PATH_INTERVAL: number,
	ZOMBIE_PATH_MAX_STARTS_PER_TICK: number,
	ZOMBIE_PATH_MAX_IN_FLIGHT: number,
	ZOMBIE_PATH_AGENT_RADIUS: number,
	ZOMBIE_PATH_AGENT_HEIGHT: number,
	ZOMBIE_WAYPOINT_REACHED_STUDS: number,
	ZOMBIE_PREFER_DIRECT_WHEN_LOS: boolean,
	PLAYER_WALK_SPEED: number,
	PLAYER_SPRINT_SPEED: number,
	ZOMBIE_WALK_SPEED_RATIO: number,
	ZOMBIE_RUN_SPEED_RATIO: number,
	ZOMBIE_SPRINT_SPEED_RATIO: number,
	ZOMBIE_WALK_SPEED: number,
	ZOMBIE_RUN_SPEED: number,
	ZOMBIE_SPRINT_SPEED: number,
	ZOMBIE_LAST_SPRINT_REMAINING_MAX: number,
	ZOMBIE_MELEE_RANGE_STUDS: number,
	ZOMBIE_MELEE_WINDUP: number,
	ZOMBIE_MELEE_COOLDOWN: number,
	ZOMBIE_MELEE_DAMAGE: number,
	ZOMBIE_STUCK_DISTANCE: number,
	ZOMBIE_STUCK_REPATH_SECONDS: number,
	ZOMBIE_STUCK_DESPAWN_SECONDS: number,
	ZOMBIE_ENTRY_REACHED_STUDS: number,
	ZOMBIE_ENTRY_TIMEOUT: number,
	ZOMBIE_ANIM_REFERENCE_SPEED: number,
	ZOMBIE_ANIM_SPEED_MIN: number,
	ZOMBIE_ANIM_SPEED_MAX: number,
	ZOMBIE_RAGDOLL_IMPULSE: number,
	ZOMBIE_RAGDOLL_UPWARD: number,
	ZOMBIE_CORPSE_COLLIDES_WITH_PLAYERS: boolean,

	-- Test-map placeholders (D-013) and barricade layout
	DOOR_COST_TEST_D1: number,
	WALLBUY_COST_TEST_WB1: number,
	WALLBUY_COST_TEST_WB2: number,
	WALLBUY_COST_TEST_WB3: number,
	WALLBUY_COST_TEST_WB4: number,
	WALLBUY_COST_TEST_WB5: number,
	WALLBUY_COST_TEST_WB6: number,
	WALLBUY_COST_RARITY: number,
	BOX_COST_TEST: number,
	GUM_COST: number,
	UPGRADE_COST_TEST: number,
	PERK_COST_HEALTH: number,
	PERK_COST_REVIVE: number,
	PERK_COST_RELOAD: number,
	PERK_COST_FIRERATE: number,
	PERK_COST_STAMINA: number,
	PERK_COST_THIRDGUN: number,
	PERK_COST_SHOCK: number,
	PERK_COST_SILK: number,
	PERK_COST_RANDOM: number,
	TRAP_COST: number,
	SHIELD_PART_COST: number,
	MELEE_UPGRADE_COST: number,
	MINE_COST: number,
	POWER_COST: number,
	DOOR_COST_CHB_D1: number,
	DOOR_COST_CHB_D2: number,
	DOOR_COST_CHB_D3: number,
	WALLBUY_COST_CHB_G1: number,
	WALLBUY_COST_CHB_S1: number,
	WALLBUY_COST_CHB_A1: number,
	BOX_COST_CHB: number,
	DOOR_COST_CHB_D4: number,
	DOOR_COST_CHB_D5: number,
	DOOR_COST_CHB_D6: number,
	DOOR_COST_CHB_D7: number,
	DOOR_COST_CHB_D8: number,
	WALLBUY_COST_CHB_P1: number,
	WALLBUY_COST_CHB_T1: number,
	WALLBUY_COST_CHB_K1: number,
	UPGRADE_COST_CHB: number,
	DOOR_COST_HLM_D1: number,
	DOOR_COST_HLM_D2: number,
	DOOR_COST_HLM_D3: number,
	DOOR_COST_HLM_D4: number,
	DOOR_COST_HLM_D5: number,
	DOOR_COST_HLM_D6: number,
	DOOR_COST_HLM_D7: number,
	DOOR_COST_HLM_D8: number,
	BOX_COST_HLM: number,
	UPGRADE_COST_HLM: number,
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

-- Player reference speeds (studs/s) used to derive the zombie speeds below. They must equal MovementConfig.WALK_SPEED /
-- SPRINT_SPEED (the single source for player movement); tests/unit/MovementConfig.spec.luau enforces it. Config cannot
-- require MovementConfig: Lune and Roblox resolve require() paths differently.
local PLAYER_WALK = 16
local PLAYER_SPRINT = 24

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

	-- ZombieAIService (Roblox design values, not BO3 data) -------------------------------
	-- 10 Hz — architecture/game-systems.md (D-003 central tick), D-005 PROVISIONAL — [ROBLOX] HYPOTHESIS: AI tick rate
	ZOMBIE_AI_TICK_HZ = 10,
	-- 1.0 s — D-005 PROVISIONAL (benchmark M1) — [ROBLOX] HYPOTHESIS: seconds between scheduled path recomputes per zombie
	ZOMBIE_PATH_INTERVAL = 1.0,
	-- 5 — ceil(ZOMBIE_AI_LIMIT / (ZOMBIE_PATH_INTERVAL * ZOMBIE_AI_TICK_HZ)) + 2 = ceil(24 / 10) + 2 (benchmark formula,
	-- architecture/npc-benchmark.md section 6) — [ROBLOX] HYPOTHESIS: max new ComputeAsync calls per AI tick
	ZOMBIE_PATH_MAX_STARTS_PER_TICK = 5,
	-- 16 — architecture/npc-benchmark.md section 6 (MAX_PATHS_IN_FLIGHT) — [ROBLOX] HYPOTHESIS: max concurrent ComputeAsync calls
	ZOMBIE_PATH_MAX_IN_FLIGHT = 16,
	-- 2 studs — [ROBLOX] HYPOTHESIS: PathfindingService agent radius for R6 (torso 2 wide); tune with D-005
	ZOMBIE_PATH_AGENT_RADIUS = 2,
	-- 5 studs — [ROBLOX] HYPOTHESIS: agent height for R6 (about 5 studs tall); tune with D-005
	ZOMBIE_PATH_AGENT_HEIGHT = 5,
	-- 3 studs — [ROBLOX] HYPOTHESIS: a waypoint counts as reached within this flat distance (benchmark used 2 with a 10 Hz tick)
	ZOMBIE_WAYPOINT_REACHED_STUDS = 3,
	-- true — [ROBLOX] HYPOTHESIS: when the path ran out and the target is in line of sight, steer straight at it
	-- instead of forcing a repath (benchmark: forced repaths were ~2x the scheduled ones). false = always force.
	ZOMBIE_PREFER_DIRECT_WHEN_LOS = true,
	-- 16 studs/s — architecture/movement.md section 8, D-014 (APPROVED 2026-12-01) — [ROBLOX] HYPOTHESIS: player walk speed.
	-- Must equal MovementConfig.WALK_SPEED (test-enforced); reference for the zombie ratios below.
	PLAYER_WALK_SPEED = PLAYER_WALK,
	-- 24 studs/s — architecture/movement.md section 8, D-014 — [ROBLOX] HYPOTHESIS: player sprint speed; must equal MovementConfig.SPRINT_SPEED (test-enforced).
	PLAYER_SPRINT_SPEED = PLAYER_SPRINT,
	-- 0.45 x player walk — architecture/movement.md section 8, D-014; stands in for the BO3 walk tier (research/ai/zombie-ai.md,
	-- UNITS_TO_STUDS nil, D-002) — [ROBLOX] HYPOTHESIS
	ZOMBIE_WALK_SPEED_RATIO = 0.45,
	-- 0.95 x player walk — architecture/movement.md section 8, D-014; stands in for the BO3 run tier — [ROBLOX] HYPOTHESIS
	ZOMBIE_RUN_SPEED_RATIO = 0.95,
	-- 0.92 x player sprint — architecture/movement.md section 8, D-014; stands in for the BO3 sprint tier — [ROBLOX] HYPOTHESIS
	ZOMBIE_SPRINT_SPEED_RATIO = 0.92,
	-- 7.2 studs/s (= 0.45 x 16) — architecture/movement.md section 8, D-014 — [ROBLOX] HYPOTHESIS (derived)
	ZOMBIE_WALK_SPEED = 0.45 * PLAYER_WALK,
	-- 15.2 studs/s (= 0.95 x 16) — architecture/movement.md section 8, D-014 — [ROBLOX] HYPOTHESIS (derived)
	ZOMBIE_RUN_SPEED = 0.95 * PLAYER_WALK,
	-- 22.08 studs/s (= 0.92 x 24) — architecture/movement.md section 8, D-014 — [ROBLOX] HYPOTHESIS (derived)
	ZOMBIE_SPRINT_SPEED = 0.92 * PLAYER_SPRINT,
	-- 4 — research/ai/zombie-ai.md, UQ-027 PARTIAL — [DECOMP] HYPOTHESIS: last-zombie sprint applies once at most this many
	-- zombies remain to spawn (rounds ZOMBIE_LAST_SPRINT_MIN_ROUND..MAX_ROUND). "Only one zombie alive" is the rival reading.
	ZOMBIE_LAST_SPRINT_REMAINING_MAX = 4,
	-- 4.5 studs (root part to root part) — research/ai/zombie-ai.md (melee range 64 BO3 units, [DECOMP] STRONGLY SUPPORTED)
	-- — [ROBLOX] HYPOTHESIS PLACEHOLDER: not converted, UNITS_TO_STUDS is nil (D-002). The +-60 degree facing check is not
	-- modelled: the zombie turns to face its target.
	ZOMBIE_MELEE_RANGE_STUDS = 4.5,
	-- 0.5 s — research/ai/zombie-ai.md (attack timing is animation-driven, UNKNOWN, UQ-011) — [ROBLOX] UNKNOWN placeholder:
	-- delay between entering melee range and the first hit
	ZOMBIE_MELEE_WINDUP = 0.5,
	-- 1.5 s — research/ai/zombie-ai.md (attack cooldown UNKNOWN, UQ-011) — [ROBLOX] UNKNOWN placeholder
	ZOMBIE_MELEE_COOLDOWN = 1.5,
	-- 25 — research/ai/zombie-ai.md (damage per hit UNKNOWN, UQ-011 / UQ-017) — [ROBLOX] UNKNOWN placeholder; interim
	-- Humanoid:TakeDamage until PlayerStateService owns player health
	ZOMBIE_MELEE_DAMAGE = 45, -- 2026-12-05 gap step 4: with BO3 regen, 100 hp survives 2 hits, the 3rd downs you (Iron Vial: 5). BO3 value UNKNOWN (UQ-011) — [HYPOTHESIS]
	-- 1 stud — [ROBLOX] HYPOTHESIS: less flat movement than this over the window counts as "no progress"
	ZOMBIE_STUCK_DISTANCE = 1,
	-- 3 s — [ROBLOX] HYPOTHESIS: no progress for this long forces a repath (once per stall)
	ZOMBIE_STUCK_REPATH_SECONDS = 3,
	-- 12 s — [ROBLOX] HYPOTHESIS (benchmark used 15): no progress this long despawns the zombie (counts as lost, the
	-- SpawnService credits the budget back)
	ZOMBIE_STUCK_DESPAWN_SECONDS = 12,
	-- 2.5 studs — [ROBLOX] HYPOTHESIS: flat distance at which a window zombie has reached its AttackSpot / RepairPoint
	ZOMBIE_ENTRY_REACHED_STUDS = 2.5,
	-- 20 s — [ROBLOX] HYPOTHESIS: a window zombie that has not finished entering by then falls back to normal chase
	ZOMBIE_ENTRY_TIMEOUT = 20,
	-- 14.5 studs/s — [ROBLOX] HYPOTHESIS: WalkSpeed at which a zombie walk/run animation plays at 1.0x (the stock R6
	-- Animate script scales its walk animation by speed / 14.5); playback rate = WalkSpeed / this, clamped below
	ZOMBIE_ANIM_REFERENCE_SPEED = 14.5,
	-- 0.4 — [ROBLOX] HYPOTHESIS: slowest animation playback rate (keeps the slow walk readable)
	ZOMBIE_ANIM_SPEED_MIN = 0.4,
	-- 2 — [ROBLOX] HYPOTHESIS: fastest animation playback rate (sprint tier is about 1.5x)
	ZOMBIE_ANIM_SPEED_MAX = 2,
	-- 22 studs/s — [ROBLOX] HYPOTHESIS: velocity added to every ragdoll part, away from the killer, on death (presentation only)
	ZOMBIE_RAGDOLL_IMPULSE = 22,
	-- 0.35 — [ROBLOX] HYPOTHESIS: upward share of the ragdoll push (vertical / horizontal before normalising)
	ZOMBIE_RAGDOLL_UPWARD = 0.35,
	-- false — [ROBLOX] HYPOTHESIS: corpses block players and living zombies (false = collide with the world only)
	ZOMBIE_CORPSE_COLLIDES_WITH_PLAYERS = false,

	-- Test-map placeholders (maps/test-arena; architecture/map-markers.md section 9.5, D-013) ----------------
	-- 750 — architecture/map-markers.md §9.5 — [ROBLOX] HYPOTHESIS, TEST PLACEHOLDER, not a BO3 value (door costs UNKNOWN)
	DOOR_COST_TEST_D1 = 750,
	-- 500 — architecture/map-markers.md §9.5 — [ROBLOX] HYPOTHESIS, TEST PLACEHOLDER, not a BO3 value (weapon costs UNKNOWN)
	WALLBUY_COST_TEST_WB1 = 500,
	-- 1200 / 1500 — D-025 wall guns in the yard — [ROBLOX] HYPOTHESIS, TEST PLACEHOLDER (BO3 weapon costs UNKNOWN)
	WALLBUY_COST_TEST_WB2 = 1200,
	WALLBUY_COST_TEST_WB3 = 1500,
	-- run item 4: test-arena wall slots for the new guns (Gravel 12 / Bulwark LMG / Thresher RX debug slot) —
	-- WeaponConfig WALL_PRICE suggestions — [ROBLOX] HYPOTHESIS, TEST PLACEHOLDER
	WALLBUY_COST_TEST_WB4 = 1250,
	WALLBUY_COST_TEST_WB5 = 2500,
	WALLBUY_COST_TEST_WB6 = 4000,
	-- 0 - D-039: marker cost key for wall guns priced by their rarity tier (WeaponConfig.RARITY); InteractionService
	-- uses the tier price and reads this key only for guns with no wall price - [ROBLOX] HYPOTHESIS
	WALLBUY_COST_RARITY = 0,
	-- 950 / 5000 - test-arena Reliquary box and Blood Forge slots (D-039); same values as Zone-7 - [ROBLOX] HYPOTHESIS
	BOX_COST_TEST = 950,
	-- 500 — Hexball machine first buy of a round (then x2, x4; GumConfig) — [COMMUNITY] HYPOTHESIS (BO3 gum machine)
	GUM_COST = 500,
	UPGRADE_COST_TEST = 5000,
	-- Perk prices (D-028, research/zombies/perks.md) — `register_perk_basic_info` / `revive_cost_override` — [DECOMP]
	-- STRONGLY SUPPORTED. Second Wind costs PerkConfig.REVIVE_SOLO_COST (500) in solo.
	PERK_COST_HEALTH = 2500,
	PERK_COST_REVIVE = 1500,
	PERK_COST_RELOAD = 3000,
	PERK_COST_FIRERATE = 2000,
	PERK_COST_STAMINA = 2000, -- `_zm_perk_staminup.gsc` — [DECOMP] STRONGLY SUPPORTED (gap analysis 2026-12-05)
	PERK_COST_THIRDGUN = 4000, -- `_zm_perk_additionalprimaryweapon.gsc` — [DECOMP] STRONGLY SUPPORTED
	PERK_COST_SHOCK = 2000, -- Static Coil: the dump says 10 (placeholder) — our price [HYPOTHESIS] (perks-extra.md)
	PERK_COST_SILK = 4000, -- Black Silk: `_zm_perk_widows_wine.gsc` — [DECOMP] STRONGLY SUPPORTED
	PERK_COST_RANDOM = 1500, -- Bone Dice: `_zm_perk_random.gsc` — [DECOMP] STRONGLY SUPPORTED
	-- 2026-12-05 gap step 13: trap default cost — `_zm_traps.gsc` (zombie_cost default) — [DECOMP] STRONGLY SUPPORTED
	TRAP_COST = 1000,
	-- gap step 14: shield parts and the bench are free (slot CostKey must be numeric) — [ROBLOX]
	SHIELD_PART_COST = 0,
	-- gap step 23: knife upgrade on the wall — `_zm_weap_bowie.gsc` default cost — [DECOMP] STRONGLY SUPPORTED
	MELEE_UPGRADE_COST = 3000,
	MINE_COST = 1000, -- D-091 Grave Charge pack (2 mines) — [HYPOTHESIS] (BO3 file missing from the dump)
	-- 0 — the power switch is free (InteractSlot Kind power needs a CostKey, D-027) — [ROBLOX]
	POWER_COST = 0,
	-- Zone-7 (maps/chernobyl) prototype slice, plan section 6.4 / 6.6 (owner accepted the placeholders, D-017) —
	-- [HYPOTHESIS] our own numbers, not BO3 values.
	DOOR_COST_CHB_D1 = 750,
	DOOR_COST_CHB_D2 = 750,
	DOOR_COST_CHB_D3 = 1000,
	WALLBUY_COST_CHB_G1 = 500,
	WALLBUY_COST_CHB_S1 = 1200,
	WALLBUY_COST_CHB_A1 = 1500,
	-- 950 — Reliquary (random weapon box) price; ArmoryService D-041 — [HYPOTHESIS], BO3 price not researched
	BOX_COST_CHB = 950,
	-- run item 6: remaining Zone-7 zones (pond, turbine, control, core) — plan §6.4/§6.6 style placeholders, [HYPOTHESIS]
	DOOR_COST_CHB_D4 = 1000,
	DOOR_COST_CHB_D5 = 1250,
	DOOR_COST_CHB_D6 = 1250,
	DOOR_COST_CHB_D7 = 1500,
	DOOR_COST_CHB_D8 = 2000,
	WALLBUY_COST_CHB_P1 = 1250, -- Gravel 12 (pond)
	WALLBUY_COST_CHB_T1 = 2500, -- Bulwark LMG (turbine hall)
	WALLBUY_COST_CHB_K1 = 4000, -- Thresher RX (control room)
	-- 5000 — Blood Forge upgrade slot; no upgrade service yet — [HYPOTHESIS]
	UPGRADE_COST_CHB = 5000,
	-- Hollowmere (maps/hollowmere/plan.md §6.4/6.6) — [HYPOTHESIS], not BO3 values
	DOOR_COST_HLM_D1 = 750,
	DOOR_COST_HLM_D2 = 750,
	DOOR_COST_HLM_D3 = 1000,
	DOOR_COST_HLM_D4 = 1000,
	DOOR_COST_HLM_D5 = 1250,
	DOOR_COST_HLM_D6 = 1250,
	DOOR_COST_HLM_D7 = 1500,
	DOOR_COST_HLM_D8 = 2000,
	BOX_COST_HLM = 950,
	UPGRADE_COST_HLM = 5000,
	-- 3 — architecture/map-markers.md §9.5 (D-013) — test placeholder, not research; stock count UNKNOWN (UQ-020)
	BARRICADE_ATTACK_SPOTS = 3,
	-- 6 — research/zombies/barricades.md §3.1 — [COMMUNITY] HYPOTHESIS (UQ-020)
	BARRICADE_BOARD_COUNT = 6,

	-- Debug (development only; keep false in commits meant for play) ----------------
	-- false — [ROBLOX] developer switch: show markers (Transparency 0.7) instead of hiding them (map-markers.md section 2).
	DEBUG_SHOW_MARKERS = false,
	-- false — [ROBLOX] developer switch: Main.server.luau calls SpawnService.startRound(1, players) once a player has
	-- joined and DEBUG_AUTOSTART_DELAY seconds have passed (no RoundService yet, step 5).
	DEBUG_AUTOSTART_ROUND = true,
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
