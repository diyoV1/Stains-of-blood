--!strict
-- WeaponConfig: every gun tunable (architecture/weapons.md section 8, D-015 APPROVED 2026-12-02 with the recommended defaults).
-- Pure data, no Roblox APIs, deeply frozen. Weapon stats are NOT researched from BO3 (UNKNOWN, UQ-009): every gun number is a
-- placeholder aimed at the TTK table in weapons.md section 9. Anything marked [ROBLOX] is feel / network tuning.
-- Format: -- value — source — [ORIGIN] CONFIDENCE. Units: studs, seconds, degrees unless stated.
-- Vectors are plain { x, y, z } tables and poses are plain tables so the modules stay testable under Lune.
-- Sounds: each gun names a SOUND_SET; the ids live in SoundConfig (run item 4, empty placeholders until the owner imports).

export type Vec = { x: number, y: number, z: number }

-- One animation keyframe (WeaponAnim). t is NORMALISED time 0..1. A channel that is missing keeps its previous value.
-- px/py/pz studs and rx/ry/rz degrees move the whole gun; magY / magVis the magazine; boltZ the charging handle.
export type Key = {
	t: number,
	px: number?,
	py: number?,
	pz: number?,
	rx: number?,
	ry: number?,
	rz: number?,
	magY: number?,
	magVis: number?,
	boltZ: number?,
}
export type Timeline = { keys: { Key } }

export type WeaponDef = {
	id: string,
	displayName: string,
	SLOT: string, -- "primary" | "secondary" (default loadout position; D-019)
	FIRE_MODE: string, -- "auto" (hold) | "semi" (one shot per press)
	CLASS: string, -- "pistol" | "smg" | "rifle" | "shotgun" | "lmg" | "marksman" | "heavy" (run item 4)
	MAKER: string, -- key into WeaponConfig.MAKERS (original manufacturer, never a real brand)
	SOUND_SET: string, -- key into SoundConfig.WEAPON_SETS
	WALL_PRICE: number, -- suggested wall-buy price in Blood (0 = not on walls); maps set the real cost with Config cost keys
	PELLETS: number, -- rays per shot (1 = bullet; shotgun > 1, fixed pattern from WeaponMath.pelletDirs)
	PELLET_SPREAD: number, -- deg, outer ring radius of the pellet pattern
	SPINUP_TIME: number, -- s the trigger must be held before the first shot (rotary heavy gun; 0 = none)
	-- Asset drop 2026-12-02 (D-039): rarity sets the wall price; ATTACK picks how a shot is resolved.
	RARITY: string, -- key into WeaponConfig.RARITY ("common" .. "legendary"); legendary = Reliquary box only
	ATTACK: string, -- "bullet" (hitscan) | "beam" (hitscan that pierces PIERCE zombies) | "explosive" (rocket) | "melee"
	-- | "chain" (D-045: hitscan whose hit arcs on to CHAIN_JUMPS more zombies)
	INFINITE_AMMO: boolean, -- melee: never spends or reloads
	PIERCE: number, -- beam, or bullet with Punch Rounds: zombies one shot can pass through (1 = stops at the first)
	EXPLOSION_RADIUS: number, -- explosive: studs
	EXPLOSION_DAMAGE: number, -- explosive: damage at the centre
	EXPLOSION_MIN_MULT: number, -- explosive: multiplier at the edge of the radius (linear in between)
	PROJECTILE_SPEED: number, -- explosive: studs/s (the explosion is delayed by distance / speed)
	MELEE_RANGE: number, -- melee: studs from the eye
	MELEE_ARC_DEG: number, -- melee: full width of the swing cone
	MELEE_MAX_TARGETS: number, -- melee: zombies one swing can cut
	CHAIN_JUMPS: number, -- D-045 chain: extra zombies the arc jumps to after the first hit (0 = none)
	CHAIN_RADIUS: number, -- D-045 chain: studs from one victim to the next
	CHAIN_FALLOFF: number, -- D-045 chain: damage multiplier per jump (0..1)
	TRACER_COLOR: { number }, -- { r, g, b } 0-255; empty = default brass streak
	FORGED: boolean, -- D-041: Blood Forge upgrade of BASE_ID
	BASE_ID: string, -- D-041: the plain weapon a forged one came from ("" for plain weapons)
	RPM: number,
	MAG_SIZE: number,
	RESERVE_MAX: number,
	RELOAD_TIME: number,
	RELOAD_EMPTY_TIME: number,
	DAMAGE: number,
	HEADSHOT_MULT: number,
	LIMB_MULT: number,
	FALLOFF_START: number,
	FALLOFF_END: number,
	FALLOFF_MIN_MULT: number,
	MAX_RANGE: number,
	SPREAD_HIP: number,
	SPREAD_ADS: number,
	SPREAD_BLOOM_PER_SHOT: number,
	SPREAD_BLOOM_MAX: number,
	SPREAD_BLOOM_DECAY: number,
	SPREAD_MOVE: number,
	SPREAD_AIR: number,
	SPREAD_CROUCH_MULT: number,
	RECOIL_PATTERN: { { number } }, -- { pitchDeg, yawDeg } per shot
	RECOIL_JITTER: number,
	RECOIL_ADS_MULT: number,
	RECOIL_RECOVERY_DELAY: number,
	RECOIL_RECOVERY_FRACTION: number,
	RECOIL_RECOVERY_TAU: number,
	RECOIL_RESET_TIME: number,
	RECOIL_APPLY_MODE: string, -- "persistent" | "visual" (W-0 adapter switch, see RecoilAdapter)
	ADS_TIME: number,
	ADS_FOV: number,
	SPRINT_OUT_TIME: number,
	ADS_MOVE_MULT: number, -- walk-speed multiplier while fully aimed in (Glide Stock raises it)
	EQUIP_TIME: number,
	VM_HIP_OFFSET: Vec,
	VM_ADS_DEPTH: number,
	VM_SWAY_GAIN: number,
	VM_SWAY_MAX: number,
	VM_SWAY_FREQ: number,
	VM_SWAY_DAMP: number,
	VM_BOB_SCALE: number,
	VM_BOB_ADS_MULT: number,
	VM_BOB_AMP_X: number,
	VM_BOB_AMP_Y: number,
	TRACER_EVERY: number,
	SHELL_MAX: number,
	IMPACT_HOLE_MAX: number,
	FX_MAX_DIST: number,
	FIRE_BURST_TOLERANCE: number,
	SHOT_ID_MAX_GAP: number,
	RELOAD_EARLY_TOLERANCE: number,
	ORIGIN_MAX_OFFSET: number,
	ORIGIN_SPEED_SLACK: number,
	PING_CAP: number,
	LAGCOMP_TRIGGER_RATE: number,
	LAGCOMP_MAX: number,
	INTERP_DELAY: number,
	ARM_RAISE_DEG: number,
	TIMELINE_EQUIP: Timeline,
	TIMELINE_RELOAD: Timeline,
	TIMELINE_RELOAD_EMPTY: Timeline,
	POSE_SPRINT: Key,
	-- Gun animations pass (2026-12-04): optional per-shot action (pump, swing) played for FIRE_ANIM_TIME s after each shot,
	-- and optional reload sound cues { { t = 0..1, slot = "MAG_OUT" | "MAG_IN" | "BOLT" } } replacing the default 3 cues.
	TIMELINE_FIRE: Timeline?,
	FIRE_ANIM_TIME: number?,
	RELOAD_SOUNDS: { { t: number, slot: string } }?,
	RELOAD_EMPTY_SOUNDS: { { t: number, slot: string } }?,
}

local WeaponConfig = {}

-- ReplicatedStorage folder (created by WeaponService) that holds the four remotes.
WeaponConfig.REMOTES_FOLDER = "WeaponRemotes" -- [ROBLOX] naming
-- Weapon id given on every spawn until wall-buys exist (architecture/weapons.md section 7).
WeaponConfig.DEFAULT_WEAPON_ID = "test_rifle" -- [ROBLOX] temporary
-- Two-gun test loadout (D-019) — [ROBLOX] kept for tests / debugging
WeaponConfig.DEFAULT_LOADOUT = { "test_rifle", "test_pistol" }
-- What every player spawns with since wall guns exist (D-025): the starter sidearm only; slot 2 fills from a wall gun.
-- [HYPOTHESIS] mirrors the "start with a pistol, buy the rest" loop; BO3 starting loadout not yet researched.
WeaponConfig.START_LOADOUT = { "ember_38" } -- owner 2026-12-04: revolver starter
-- Ammo refill price at a wall gun you already own = this share of the gun's price, rounded up to 10 — [HYPOTHESIS]
WeaponConfig.AMMO_COST_SHARE = 0.5

local TEST_RIFLE: WeaponDef = {
	id = "test_rifle",
	displayName = "Test Rifle", -- placeholder name, real names deferred by D-004
	SLOT = "primary",
	FIRE_MODE = "auto", -- [ROBLOX] HYPOTHESIS
	CLASS = "rifle",
	MAKER = "kestrel",
	SOUND_SET = "rifle",
	WALL_PRICE = 0, -- test gun, never on a wall
	PELLETS = 1,
	PELLET_SPREAD = 0,
	SPINUP_TIME = 0,
	RARITY = "common",
	ATTACK = "bullet",
	INFINITE_AMMO = false,
	PIERCE = 1,
	EXPLOSION_RADIUS = 0,
	EXPLOSION_DAMAGE = 0,
	EXPLOSION_MIN_MULT = 1,
	PROJECTILE_SPEED = 0,
	MELEE_RANGE = 0,
	MELEE_ARC_DEG = 0,
	MELEE_MAX_TARGETS = 0,
	CHAIN_JUMPS = 0,
	CHAIN_RADIUS = 0,
	CHAIN_FALLOFF = 1,
	TRACER_COLOR = {},
	FORGED = false,
	BASE_ID = "",
	-- Gun stats: UNKNOWN in research/weapons/README.md (UQ-009) -> placeholders, TTK table in weapons.md section 9.
	RPM = 600, -- 600 rounds/min — research/weapons/README.md UQ-009 — UNKNOWN (placeholder)
	MAG_SIZE = 30, -- 30 rounds — UQ-009 — UNKNOWN (placeholder)
	RESERVE_MAX = 120, -- 120 rounds — UQ-009 — UNKNOWN (placeholder)
	RELOAD_TIME = 2.0, -- 2.0 s — UQ-009 — UNKNOWN (placeholder)
	RELOAD_EMPTY_TIME = 2.5, -- 2.5 s — UQ-009 — UNKNOWN (placeholder)
	DAMAGE = 30, -- 30 per hit — UQ-009 — UNKNOWN (placeholder)
	HEADSHOT_MULT = 2.0, -- 2.0 x — UQ-009 — UNKNOWN (placeholder)
	LIMB_MULT = 1.0, -- 1.0 x — UQ-009 — UNKNOWN (placeholder)
	FALLOFF_START = 40, -- 40 studs, full damage up to here — UQ-009 — UNKNOWN (placeholder)
	FALLOFF_END = 120, -- 120 studs, minimum multiplier from here — UQ-009 — UNKNOWN (placeholder)
	FALLOFF_MIN_MULT = 0.6, -- 0.6 x — UQ-009 — UNKNOWN (placeholder)
	MAX_RANGE = 500, -- 500 studs — [ROBLOX] HYPOTHESIS
	-- Spread (half-angle of the aim cone, degrees)
	SPREAD_HIP = 2.5, -- 2.5 deg — [ROBLOX] HYPOTHESIS
	SPREAD_ADS = 0.3, -- 0.3 deg — [ROBLOX] HYPOTHESIS
	SPREAD_BLOOM_PER_SHOT = 0.4, -- 0.4 deg per shot — [ROBLOX] HYPOTHESIS
	SPREAD_BLOOM_MAX = 3, -- 3 deg — [ROBLOX] HYPOTHESIS
	SPREAD_BLOOM_DECAY = 8, -- 8 deg/s — [ROBLOX] HYPOTHESIS
	SPREAD_MOVE = 1.5, -- 1.5 deg at full speed — [ROBLOX] HYPOTHESIS
	SPREAD_AIR = 4, -- 4 deg while airborne — [ROBLOX] HYPOTHESIS
	SPREAD_CROUCH_MULT = 0.7, -- 0.7 x — [ROBLOX] HYPOTHESIS
	-- Recoil: deterministic climb (learnable), last 4 entries repeat after 10 shots.
	RECOIL_PATTERN = { -- 10 x { pitch 0.6-1.0, yaw -0.3..0.3 } deg — [ROBLOX] HYPOTHESIS
		{ 0.6, 0.0 },
		{ 0.7, 0.15 },
		{ 0.8, -0.1 },
		{ 0.85, 0.25 },
		{ 0.9, -0.2 },
		{ 0.95, 0.1 },
		{ 1.0, -0.3 },
		{ 0.9, 0.3 },
		{ 0.85, -0.15 },
		{ 0.8, 0.2 },
	},
	RECOIL_JITTER = 0.15, -- 0.15 deg — [ROBLOX] HYPOTHESIS
	RECOIL_ADS_MULT = 0.7, -- 0.7 x — [ROBLOX] HYPOTHESIS
	RECOIL_RECOVERY_DELAY = 0.08, -- 0.08 s — [ROBLOX] HYPOTHESIS
	RECOIL_RECOVERY_FRACTION = 0.7, -- 0.7 x of the accumulated pitch returns — [ROBLOX] HYPOTHESIS
	RECOIL_RECOVERY_TAU = 0.15, -- 0.15 s — [ROBLOX] HYPOTHESIS
	RECOIL_RESET_TIME = 0.5, -- 0.5 s without firing restarts the pattern — [ROBLOX] HYPOTHESIS (added in implementation)
	-- "persistent" = recoil rotates the real camera (default camera reads Camera.CFrame each frame); "visual" = fresh offset on
	-- top of the default camera every frame. Flip to "visual" if the W-0 Studio check shows the climb does not stick.
	RECOIL_APPLY_MODE = "persistent", -- [ROBLOX] HYPOTHESIS (W-0 spike, unverified in Studio)
	-- Aim down sights / equip
	ADS_TIME = 0.2, -- 0.2 s — [ROBLOX] HYPOTHESIS
	ADS_FOV = 55, -- 55 deg — [ROBLOX] HYPOTHESIS
	SPRINT_OUT_TIME = 0.2, -- 0.2 s — [ROBLOX] HYPOTHESIS
	-- 2026-12-07 base ADS slowdown (needed for Glide Stock). BO3 KN-44 strafes at 68% while aiming WITH a Stock
	-- (research/weapons/attachments.md row 14, [COMMUNITY]); base numbers are UNKNOWN, ours are [ROBLOX] HYPOTHESIS.
	ADS_MOVE_MULT = 0.6,
	EQUIP_TIME = 0.4, -- 0.4 s — [ROBLOX] HYPOTHESIS
	-- Viewmodel (camera-relative)
	VM_HIP_OFFSET = { x = 0.9, y = -0.9, z = -1.6 }, -- studs — [ROBLOX] HYPOTHESIS
	VM_ADS_DEPTH = 1.0, -- studs from the camera to the AimPoint attachment in ADS — [ROBLOX] HYPOTHESIS
	VM_SWAY_GAIN = 0.01, -- deg of sway per deg/s of look speed (unit differs from the spec's "per px") — [ROBLOX] HYPOTHESIS
	VM_SWAY_MAX = 4, -- 4 deg — [ROBLOX] HYPOTHESIS
	VM_SWAY_FREQ = 10, -- 10 Hz — [ROBLOX] HYPOTHESIS
	VM_SWAY_DAMP = 0.7, -- damping ratio — [ROBLOX] HYPOTHESIS
	VM_BOB_SCALE = 1.0, -- 1.0 x — [ROBLOX] HYPOTHESIS
	VM_BOB_ADS_MULT = 0.2, -- 0.2 x in ADS — [ROBLOX] HYPOTHESIS
	VM_BOB_AMP_X = 0.05, -- studs — [ROBLOX] HYPOTHESIS (added in implementation)
	VM_BOB_AMP_Y = 0.04, -- studs — [ROBLOX] HYPOTHESIS (added in implementation)
	-- Local effects
	TRACER_EVERY = 1, -- every shot — [ROBLOX] HYPOTHESIS
	SHELL_MAX = 20, -- pooled casings — [ROBLOX] HYPOTHESIS
	IMPACT_HOLE_MAX = 40, -- pooled bullet holes — [ROBLOX] HYPOTHESIS
	FX_MAX_DIST = 300, -- studs; others' effects beyond this are ignored — [ROBLOX] HYPOTHESIS
	-- Server validation (weapons.md section 4)
	FIRE_BURST_TOLERANCE = 3, -- 3 shots, absorbs packet bunching — [ROBLOX] HYPOTHESIS
	SHOT_ID_MAX_GAP = 8, -- 8 ids — [ROBLOX] HYPOTHESIS
	RELOAD_EARLY_TOLERANCE = 0.05, -- 0.05 s — [ROBLOX] HYPOTHESIS
	ORIGIN_MAX_OFFSET = 4, -- 4 studs — [ROBLOX] HYPOTHESIS
	ORIGIN_SPEED_SLACK = 40, -- 40 studs/s = the slide speed cap — [ROBLOX] HYPOTHESIS
	PING_CAP = 0.5, -- 0.5 s — [ROBLOX] HYPOTHESIS
	-- Lag compensation (v1 measures only: client-claimed-hit vs server-miss rate)
	LAGCOMP_TRIGGER_RATE = 0.05, -- 5 % miss rate triggers building rewind — [ROBLOX] HYPOTHESIS
	LAGCOMP_MAX = 0.25, -- 0.25 s — [ROBLOX] HYPOTHESIS (unused in v1)
	INTERP_DELAY = 0.1, -- 0.1 s — [ROBLOX] HYPOTHESIS (unused in v1)
	-- Third-person arm raise about the R6 right shoulder (W-0 spike: sign / axis unverified in Studio)
	ARM_RAISE_DEG = 85, -- 85 deg forward — [ROBLOX] HYPOTHESIS
	-- Procedural animations (no animation assets, D-016).
	TIMELINE_EQUIP = {
		keys = {
			{ t = 0, py = -0.9, rx = -35 },
			{ t = 1, py = 0, rx = 0 },
		},
	},
	TIMELINE_RELOAD = {
		keys = {
			{ t = 0, px = 0, py = 0, pz = 0, rx = 0, rz = 0, magY = 0, magVis = 1, boltZ = 0 },
			{ t = 0.15, px = -0.1, py = -0.1, rx = 12, rz = -25 },
			{ t = 0.30, magY = -0.1 },
			{ t = 0.42, magY = -2.0 },
			{ t = 0.43, magVis = 0 },
			{ t = 0.55, magY = -2.0 },
			{ t = 0.56, magVis = 1 },
			{ t = 0.74, magY = 0 },
			{ t = 0.86, px = -0.1, py = -0.1, rx = 8, rz = -25 },
			{ t = 1, px = 0, py = 0, rx = 0, rz = 0 },
		},
	},
	TIMELINE_RELOAD_EMPTY = {
		keys = {
			{ t = 0, px = 0, py = 0, pz = 0, rx = 0, rz = 0, magY = 0, magVis = 1, boltZ = 0 },
			{ t = 0.12, px = -0.1, py = -0.1, rx = 12, rz = -25 },
			{ t = 0.24, magY = -0.1 },
			{ t = 0.34, magY = -2.0 },
			{ t = 0.35, magVis = 0 },
			{ t = 0.45, magY = -2.0 },
			{ t = 0.46, magVis = 1 },
			{ t = 0.60, magY = 0 },
			{ t = 0.70, px = 0, py = -0.05, rx = 4, rz = -8 },
			{ t = 0.80, boltZ = 0 },
			{ t = 0.88, boltZ = 0.45, pz = 0.05 },
			{ t = 0.94, boltZ = 0, pz = 0 },
			{ t = 1, px = 0, py = 0, rx = 0, rz = 0 },
		},
	},
	POSE_SPRINT = { t = 0, px = 0.15, py = -0.3, pz = 0.05, rx = -15, ry = 35, rz = 8 },
}

-- Secondary (D-019). Every stat is a placeholder like the rifle's (UQ-009 UNKNOWN); feel numbers are [ROBLOX] HYPOTHESIS.
local TEST_PISTOL: WeaponDef = {
	id = "test_pistol",
	displayName = "Test Pistol", -- placeholder name (D-004)
	SLOT = "secondary",
	FIRE_MODE = "semi", -- [ROBLOX] HYPOTHESIS
	CLASS = "pistol",
	MAKER = "ashgrove",
	SOUND_SET = "pistol",
	WALL_PRICE = 0,
	PELLETS = 1,
	PELLET_SPREAD = 0,
	SPINUP_TIME = 0,
	RARITY = "common",
	ATTACK = "bullet",
	INFINITE_AMMO = false,
	PIERCE = 1,
	EXPLOSION_RADIUS = 0,
	EXPLOSION_DAMAGE = 0,
	EXPLOSION_MIN_MULT = 1,
	PROJECTILE_SPEED = 0,
	MELEE_RANGE = 0,
	MELEE_ARC_DEG = 0,
	MELEE_MAX_TARGETS = 0,
	CHAIN_JUMPS = 0,
	CHAIN_RADIUS = 0,
	CHAIN_FALLOFF = 1,
	TRACER_COLOR = {},
	FORGED = false,
	BASE_ID = "",
	RPM = 420, -- semi-auto cap — UQ-009 — UNKNOWN (placeholder)
	MAG_SIZE = 12, -- UQ-009 — UNKNOWN (placeholder)
	RESERVE_MAX = 72, -- UQ-009 — UNKNOWN (placeholder)
	RELOAD_TIME = 1.5, -- s — UQ-009 — UNKNOWN (placeholder)
	RELOAD_EMPTY_TIME = 1.8, -- s — UQ-009 — UNKNOWN (placeholder)
	DAMAGE = 40, -- UQ-009 — UNKNOWN (placeholder)
	HEADSHOT_MULT = 2.0, -- UQ-009 — UNKNOWN (placeholder)
	LIMB_MULT = 1.0, -- UQ-009 — UNKNOWN (placeholder)
	FALLOFF_START = 25, -- studs — UQ-009 — UNKNOWN (placeholder)
	FALLOFF_END = 80, -- studs — UQ-009 — UNKNOWN (placeholder)
	FALLOFF_MIN_MULT = 0.6, -- UQ-009 — UNKNOWN (placeholder)
	MAX_RANGE = 300, -- studs — [ROBLOX] HYPOTHESIS
	SPREAD_HIP = 2.0, -- deg — [ROBLOX] HYPOTHESIS
	SPREAD_ADS = 0.4, -- deg — [ROBLOX] HYPOTHESIS
	SPREAD_BLOOM_PER_SHOT = 0.6, -- deg — [ROBLOX] HYPOTHESIS
	SPREAD_BLOOM_MAX = 3, -- deg — [ROBLOX] HYPOTHESIS
	SPREAD_BLOOM_DECAY = 10, -- deg/s — [ROBLOX] HYPOTHESIS
	SPREAD_MOVE = 1.2, -- deg — [ROBLOX] HYPOTHESIS
	SPREAD_AIR = 3.5, -- deg — [ROBLOX] HYPOTHESIS
	SPREAD_CROUCH_MULT = 0.75, -- [ROBLOX] HYPOTHESIS
	RECOIL_PATTERN = { -- sharper single kicks than the rifle — [ROBLOX] HYPOTHESIS
		{ 1.4, 0.1 },
		{ 1.5, -0.2 },
		{ 1.5, 0.25 },
		{ 1.6, -0.15 },
		{ 1.5, 0.2 },
		{ 1.6, -0.25 },
		{ 1.5, 0.15 },
		{ 1.6, -0.1 },
		{ 1.5, 0.2 },
		{ 1.6, -0.2 },
	},
	RECOIL_JITTER = 0.2, -- [ROBLOX] HYPOTHESIS
	RECOIL_ADS_MULT = 0.75, -- [ROBLOX] HYPOTHESIS
	RECOIL_RECOVERY_DELAY = 0.06, -- [ROBLOX] HYPOTHESIS
	RECOIL_RECOVERY_FRACTION = 0.85, -- [ROBLOX] HYPOTHESIS
	RECOIL_RECOVERY_TAU = 0.12, -- [ROBLOX] HYPOTHESIS
	RECOIL_RESET_TIME = 0.4, -- [ROBLOX] HYPOTHESIS
	RECOIL_APPLY_MODE = "persistent", -- [ROBLOX] HYPOTHESIS (same W-0 switch as the rifle)
	ADS_TIME = 0.15, -- [ROBLOX] HYPOTHESIS
	ADS_FOV = 60, -- [ROBLOX] HYPOTHESIS
	SPRINT_OUT_TIME = 0.12, -- [ROBLOX] HYPOTHESIS
	ADS_MOVE_MULT = 0.8, -- pistols barely slow while aiming — [ROBLOX] HYPOTHESIS
	EQUIP_TIME = 0.3, -- [ROBLOX] HYPOTHESIS
	VM_HIP_OFFSET = { x = 0.7, y = -0.75, z = -1.5 }, -- studs — [ROBLOX] HYPOTHESIS
	VM_ADS_DEPTH = 1.2, -- studs — [ROBLOX] HYPOTHESIS
	VM_SWAY_GAIN = 0.013, -- [ROBLOX] HYPOTHESIS (lighter gun sways more)
	VM_SWAY_MAX = 5, -- deg — [ROBLOX] HYPOTHESIS
	VM_SWAY_FREQ = 11, -- Hz — [ROBLOX] HYPOTHESIS
	VM_SWAY_DAMP = 0.65, -- [ROBLOX] HYPOTHESIS
	VM_BOB_SCALE = 1.1, -- [ROBLOX] HYPOTHESIS
	VM_BOB_ADS_MULT = 0.25, -- [ROBLOX] HYPOTHESIS
	VM_BOB_AMP_X = 0.05, -- studs — [ROBLOX] HYPOTHESIS
	VM_BOB_AMP_Y = 0.04, -- studs — [ROBLOX] HYPOTHESIS
	TRACER_EVERY = 1, -- [ROBLOX] HYPOTHESIS
	SHELL_MAX = 20, -- [ROBLOX] HYPOTHESIS
	IMPACT_HOLE_MAX = 40, -- [ROBLOX] HYPOTHESIS
	FX_MAX_DIST = 300, -- studs — [ROBLOX] HYPOTHESIS
	FIRE_BURST_TOLERANCE = 3, -- shots — [ROBLOX] HYPOTHESIS
	SHOT_ID_MAX_GAP = 8, -- ids — [ROBLOX] HYPOTHESIS
	RELOAD_EARLY_TOLERANCE = 0.05, -- s — [ROBLOX] HYPOTHESIS
	ORIGIN_MAX_OFFSET = 4, -- studs — [ROBLOX] HYPOTHESIS
	ORIGIN_SPEED_SLACK = 40, -- studs/s — [ROBLOX] HYPOTHESIS
	PING_CAP = 0.5, -- s — [ROBLOX] HYPOTHESIS
	LAGCOMP_TRIGGER_RATE = 0.05, -- [ROBLOX] HYPOTHESIS
	LAGCOMP_MAX = 0.25, -- s — [ROBLOX] HYPOTHESIS (unused in v1)
	INTERP_DELAY = 0.1, -- s — [ROBLOX] HYPOTHESIS (unused in v1)
	ARM_RAISE_DEG = 85, -- deg — [ROBLOX] HYPOTHESIS
	TIMELINE_EQUIP = {
		keys = {
			{ t = 0, py = -0.8, rx = -40 },
			{ t = 1, py = 0, rx = 0 },
		},
	},
	TIMELINE_RELOAD = {
		keys = {
			{ t = 0, px = 0, py = 0, pz = 0, rx = 0, rz = 0, magY = 0, magVis = 1, boltZ = 0 },
			{ t = 0.15, px = -0.05, py = -0.05, rx = 18, rz = -20 },
			{ t = 0.28, magY = -0.1 },
			{ t = 0.40, magY = -1.6 },
			{ t = 0.41, magVis = 0 },
			{ t = 0.52, magY = -1.6 },
			{ t = 0.53, magVis = 1 },
			{ t = 0.72, magY = 0 },
			{ t = 0.86, px = -0.05, py = -0.05, rx = 10, rz = -20 },
			{ t = 1, px = 0, py = 0, rx = 0, rz = 0 },
		},
	},
	TIMELINE_RELOAD_EMPTY = {
		keys = {
			{ t = 0, px = 0, py = 0, pz = 0, rx = 0, rz = 0, magY = 0, magVis = 1, boltZ = 0.3 },
			{ t = 0.12, px = -0.05, py = -0.05, rx = 18, rz = -20 },
			{ t = 0.24, magY = -0.1 },
			{ t = 0.34, magY = -1.6 },
			{ t = 0.35, magVis = 0 },
			{ t = 0.45, magY = -1.6 },
			{ t = 0.46, magVis = 1 },
			{ t = 0.62, magY = 0 },
			{ t = 0.80, boltZ = 0.3 },
			{ t = 0.86, boltZ = 0 },
			{ t = 1, px = 0, py = 0, rx = 0, rz = 0 },
		},
	},
	POSE_SPRINT = { t = 0, px = 0.05, py = -0.45, pz = 0.1, rx = -35, ry = 10, rz = 5 },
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

-- Real guns (D-025). Original names and in-house blocky models (D-004, D-016). Every stat below is a [ROBLOX] HYPOTHESIS
-- balance placeholder: BO3 gun stats are not researched (UQ-009 UNKNOWN). A variant copies a test gun (feel, animations,
-- validation numbers) and overrides only what makes it different. Balance notes: architecture/weapons-roster.md (run item 4).
local function variant(base: WeaponDef, overrides: { [string]: any }): WeaponDef
	local def = table.clone(base) :: any
	for k, v in overrides do
		def[k] = v
	end
	return def :: WeaponDef
end

-- Class animations (gun animations pass, 2026-12-04). Procedural keyframes like the test guns (D-016), all
-- [ROBLOX] HYPOTHESIS feel values. Signs: rx < 0 tips the muzzle down, rz < 0 rolls the gun left (toward the off hand),
-- magY moves the Magazine part (for the pump shotgun that is the loose shell), boltZ > 0 pulls the Bolt part back.

-- Pump shotgun: roll the loading port up, push three shells in one by one, pump on an empty reload.
local function shellInserts(startT: number, step: number, count: number): { Key }
	local out: { Key } = {}
	for i = 0, count - 1 do
		local t0 = startT + i * step
		table.insert(out, { t = t0, magVis = 0, magY = -0.5, py = -0.06 })
		table.insert(out, { t = t0 + 0.01, magVis = 1 })
		table.insert(out, { t = t0 + step * 0.6, magY = 0, py = -0.02 })
		table.insert(out, { t = t0 + step * 0.8, py = -0.06 })
	end
	return out
end
local function timeline(head: { Key }, middle: { Key }, tail: { Key }): Timeline
	local keys: { Key } = {}
	for _, list in { head, middle, tail } do
		for _, k in list do
			table.insert(keys, k)
		end
	end
	return { keys = keys }
end
local PUMP_RELOAD = timeline(
	{
		{ t = 0, px = 0, py = 0, pz = 0, rx = 0, rz = 0, magY = 0, magVis = 1, boltZ = 0 },
		{ t = 0.12, px = -0.05, py = -0.06, rx = 10, rz = -38 },
	},
	shellInserts(0.18, 0.2, 3),
	{
		{ t = 0.86, px = -0.05, py = -0.06, rx = 6, rz = -30 },
		{ t = 1, px = 0, py = 0, rx = 0, rz = 0 },
	}
)
local PUMP_RELOAD_EMPTY = timeline(
	{
		{ t = 0, px = 0, py = 0, pz = 0, rx = 0, rz = 0, magY = 0, magVis = 1, boltZ = 0 },
		{ t = 0.1, px = -0.05, py = -0.06, rx = 10, rz = -38 },
	},
	shellInserts(0.15, 0.17, 3),
	{
		{ t = 0.68, px = 0, py = -0.04, rx = 4, rz = -6, boltZ = 0 },
		{ t = 0.78, boltZ = 0.55, pz = 0.06 },
		{ t = 0.88, boltZ = 0, pz = 0 },
		{ t = 1, px = 0, py = 0, rx = 0, rz = 0 },
	}
)
local PUMP_SOUNDS = { { t = 0.3, slot = "MAG_IN" }, { t = 0.5, slot = "MAG_IN" }, { t = 0.7, slot = "MAG_IN" } }
local PUMP_EMPTY_SOUNDS = {
	{ t = 0.25, slot = "MAG_IN" },
	{ t = 0.42, slot = "MAG_IN" },
	{ t = 0.59, slot = "MAG_IN" },
	{ t = 0.78, slot = "BOLT" },
}
-- After every shot: the pump goes back and forward (the BOLT sound already plays 0.35 s after the shot).
local PUMP_FIRE: Timeline = {
	keys = {
		{ t = 0, boltZ = 0, py = 0, rx = 0 },
		{ t = 0.45, boltZ = 0, py = 0, rx = 0 },
		{ t = 0.62, boltZ = 0.55, py = -0.04, rx = -3 },
		{ t = 0.85, boltZ = 0, py = 0, rx = 0 },
		{ t = 1, boltZ = 0 },
	},
}

-- Break-action shotgun: muzzle drops (gun opens), new shells go in out of view, flick up to snap it shut.
local BREAK_RELOAD: Timeline = {
	keys = {
		{ t = 0, px = 0, py = 0, pz = 0, rx = 0, rz = 0, magY = 0, magVis = 1, boltZ = 0 },
		{ t = 0.08, boltZ = 0.12 },
		{ t = 0.18, rx = -32, py = -0.2, rz = -12, boltZ = 0.12 },
		{ t = 0.3, rx = -38, py = -0.28 },
		{ t = 0.62, rx = -36, py = -0.26, pz = 0.04 },
		{ t = 0.78, rx = 10, py = 0.02, rz = -4, pz = 0, boltZ = 0 },
		{ t = 0.86, rx = 4, py = 0 },
		{ t = 1, rx = 0, rz = 0, py = 0 },
	},
}
local BREAK_SOUNDS = { { t = 0.15, slot = "MAG_OUT" }, { t = 0.55, slot = "MAG_IN" }, { t = 0.78, slot = "BOLT" } }
-- Break-action: just a heavier rock back after each shot, no pump.
local BREAK_FIRE: Timeline = {
	keys = {
		{ t = 0, rx = 0, pz = 0 },
		{ t = 0.25, rx = 6, pz = 0.05 },
		{ t = 1, rx = 0, pz = 0 },
	},
}

-- Rocket launcher: lower and roll the tube, push the new rocket in at the front (forward shove), lift back up.
local ROCKET_RELOAD: Timeline = {
	keys = {
		{ t = 0, px = 0, py = 0, pz = 0, rx = 0, rz = 0, magY = 0, magVis = 1, boltZ = 0 },
		{ t = 0.2, px = 0.1, py = -0.35, rx = 14, rz = -22 },
		{ t = 0.45, py = -0.38, pz = 0, rx = 16 },
		{ t = 0.55, pz = 0.12, rx = 12 },
		{ t = 0.6, pz = -0.04 },
		{ t = 0.68, pz = 0 },
		{ t = 0.86, px = 0.05, py = -0.15, rx = 6, rz = -10 },
		{ t = 1, px = 0, py = 0, rx = 0, rz = 0 },
	},
}
local ROCKET_SOUNDS = { { t = 0.25, slot = "MAG_OUT" }, { t = 0.56, slot = "MAG_IN" } }

-- Energy weapons: tip the gun, eject the spent cell down, slap the new one in, then a short charge-up shudder.
local CELL_RELOAD: Timeline = {
	keys = {
		{ t = 0, px = 0, py = 0, pz = 0, rx = 0, rz = 0, magY = 0, magVis = 1, boltZ = 0 },
		{ t = 0.14, px = -0.08, py = -0.08, rx = 16, rz = -32 },
		{ t = 0.24, magY = -0.1 },
		{ t = 0.34, magY = -1.4 },
		{ t = 0.35, magVis = 0 },
		{ t = 0.46, magY = -1.4 },
		{ t = 0.47, magVis = 1 },
		{ t = 0.6, magY = 0, py = -0.12 },
		{ t = 0.66, py = -0.06, rz = -28 },
		{ t = 0.72, rz = -34 },
		{ t = 0.76, rz = -29 },
		{ t = 0.8, rz = -32 },
		{ t = 1, px = 0, py = 0, rx = 0, rz = 0 },
	},
}

-- Katana: draw from the hip, and a diagonal slash on every swing (FIRE_ANIM_TIME = one swing, RPM 100 = 0.6 s).
local BLADE_EQUIP: Timeline = {
	keys = {
		{ t = 0, px = 0.4, py = -0.9, rx = -60, rz = 30 },
		{ t = 0.6, px = -0.05, py = 0.05, rx = 8, rz = -6 },
		{ t = 1, px = 0, py = 0, rx = 0, rz = 0 },
	},
}
local BLADE_SWING: Timeline = {
	keys = {
		{ t = 0, px = 0, py = 0, pz = 0, rx = 0, ry = 0, rz = 0 },
		{ t = 0.18, px = 0.25, py = 0.25, pz = 0.1, rx = 25, ry = 25, rz = 35 },
		{ t = 0.45, px = -0.5, py = -0.12, pz = -0.4, rx = -22, ry = -45, rz = -40 },
		{ t = 0.65, px = -0.4, py = -0.12, pz = -0.25, rx = -15, ry = -35, rz = -30 },
		{ t = 1, px = 0, py = 0, pz = 0, rx = 0, ry = 0, rz = 0 },
	},
}

-- Original manufacturers (run item 4). Names and logos are ours; LOGO = decal asset id once the owner uploads the SVGs in
-- content/weapons/logos/ (empty = no decal).
WeaponConfig.MAKERS = {
	ashgrove = { name = "Ashgrove Arms", tagline = "Built for the long night", LOGO = "" },
	kestrel = { name = "Kestrel Defence Works", tagline = "Steady hands", LOGO = "" },
	ironmoor = { name = "Ironmoor Ordnance", tagline = "Weight you can trust", LOGO = "" },
	redvane = { name = "Red Vane Heavy Industries", tagline = "When enough is not enough", LOGO = "" },
}

-- Rarity tiers (asset drop 2026-12-02, D-039; owner: "price based on rarity of the gun"). The wall price of every gun comes
-- from its tier, so moving a gun up or down a tier is the only price knob. Legendary guns are not sold on walls: they come
-- from the Reliquary box (BoxConfig weights by tier). [ROBLOX] HYPOTHESIS balance; colours are the HUD / box glow.
WeaponConfig.RARITY = {
	common = { order = 1, price = 500, label = "Common", color = { 190, 186, 176 } },
	uncommon = { order = 2, price = 1000, label = "Uncommon", color = { 110, 176, 92 } },
	rare = { order = 3, price = 1500, label = "Rare", color = { 78, 142, 214 } },
	epic = { order = 4, price = 2500, label = "Epic", color = { 168, 92, 206 } },
	legendary = { order = 5, price = 0, label = "Legendary", color = { 236, 156, 40 } },
	-- D-045: quest-only wonder weapon. No box weight (ArmoryConfig.BOX_WEIGHTS has no "mythic"), never on a wall.
	mythic = { order = 6, price = 0, label = "Mythic", color = { 90, 190, 255 } },
}

-- Roster (run item 4). Balance target (architecture/weapons-roster.md): against zombie health 150 (R1) / 550 (R5) /
-- 1045 (R10) / 1679 (R15) — research/zombies/zombie-health.md — starter and SMG fall off after ~R6-8, rifles/LMG carry to
-- ~R12-15, the heavy wildcard to ~R20; beyond that the Blood Forge upgrade (not built) is meant to take over.

-- PISTOL. Starter sidearm: everyone spawns with it. R1: 5 body / 3 head shots.
local CINDER_P9 = variant(TEST_PISTOL, {
	id = "cinder_p9",
	RARITY = "common",
	displayName = "Cinder P9",
	MAKER = "ashgrove",
	WALL_PRICE = 500,
	DAMAGE = 35, -- [ROBLOX] HYPOTHESIS: ~5 body shots on a round-1 zombie (150 hp)
	MAG_SIZE = 10,
	RESERVE_MAX = 60,
})

-- REVOLVER. The starter (owner 2026-12-04): round 1 zombies (150 hp) die in 1 body shot, round 2 (250 hp) in 2, then it
-- falls off fast (R3 350 = 3 shots). Head x2. No distance falloff so the rule holds at any range. [ROBLOX] HYPOTHESIS feel.
-- Reload: roll left, muzzle up (empties fall out), muzzle down (speed-load), cylinder snaps back with a flick.
local REVOLVER_RELOAD: Timeline = {
	keys = {
		{ t = 0, px = 0, py = 0, pz = 0, rx = 0, rz = 0, magY = 0, magVis = 1, boltZ = 0 },
		{ t = 0.14, px = -0.08, py = -0.06, rz = -55, magY = -0.05 },
		{ t = 0.3, rx = 38, py = 0.02, rz = -60, magY = -0.06 },
		{ t = 0.36, rx = 44, py = 0.06 },
		{ t = 0.42, rx = 36 },
		{ t = 0.58, rx = -28, py = -0.18, rz = -45, magY = -0.06 },
		{ t = 0.72, rx = -24, py = -0.16, pz = 0.03 },
		{ t = 0.8, rx = -4, py = -0.04, rz = -10, magY = 0 },
		{ t = 0.86, rz = 12, rx = 2 },
		{ t = 1, px = 0, py = 0, pz = 0, rx = 0, rz = 0 },
	},
}
local REVOLVER_SOUNDS = { { t = 0.14, slot = "MAG_OUT" }, { t = 0.68, slot = "MAG_IN" }, { t = 0.8, slot = "BOLT" } }
-- After each shot: a heavy kick up and the hammer cocks back again (Bolt = hammer).
local REVOLVER_FIRE: Timeline = {
	keys = {
		{ t = 0, rx = 0, boltZ = 0 },
		{ t = 0.18, rx = 9, boltZ = 0 },
		{ t = 0.55, rx = 2, boltZ = 0.035 },
		{ t = 0.75, boltZ = 0 },
		{ t = 1, rx = 0, boltZ = 0 },
	},
}
local EMBER_38 = variant(TEST_PISTOL, {
	id = "ember_38",
	RARITY = "common",
	displayName = "Ember .38",
	MAKER = "ashgrove",
	WALL_PRICE = 500,
	DAMAGE = 150, -- 1 body shot R1 (150), 2 shots R2 (250): owner rule; research/zombies/zombie-health.md
	HEADSHOT_MULT = 2.0,
	LIMB_MULT = 1.0,
	FALLOFF_MIN_MULT = 1, -- no falloff: the round 1 / 2 rule holds at any range
	RPM = 160,
	MAG_SIZE = 6,
	RESERVE_MAX = 48,
	RELOAD_TIME = 2.2,
	RELOAD_EMPTY_TIME = 2.2,
	TIMELINE_RELOAD = REVOLVER_RELOAD,
	TIMELINE_RELOAD_EMPTY = REVOLVER_RELOAD,
	RELOAD_SOUNDS = REVOLVER_SOUNDS,
	RELOAD_EMPTY_SOUNDS = REVOLVER_SOUNDS,
	TIMELINE_FIRE = REVOLVER_FIRE,
	FIRE_ANIM_TIME = 0.37,
})

-- SMG. Close-range wall gun: fast, light, weak at range.
local HARROW_SMG = variant(TEST_RIFLE, {
	id = "harrow_smg",
	ADS_MOVE_MULT = 0.7, -- [ROBLOX] HYPOTHESIS
	RARITY = "uncommon",
	displayName = "Harrow SMG",
	CLASS = "smg",
	MAKER = "ashgrove",
	SOUND_SET = "smg",
	WALL_PRICE = 1000,
	RPM = 780,
	MAG_SIZE = 32,
	RESERVE_MAX = 192,
	RELOAD_TIME = 1.8,
	RELOAD_EMPTY_TIME = 2.2,
	DAMAGE = 24,
	HEADSHOT_MULT = 2.0,
	FALLOFF_START = 20,
	FALLOFF_END = 70,
	FALLOFF_MIN_MULT = 0.5,
	SPREAD_HIP = 2.0,
	SPREAD_ADS = 0.6,
	RECOIL_PATTERN = { -- light, fast, mostly sideways shake
		{ 0.45, 0.1 },
		{ 0.5, -0.2 },
		{ 0.55, 0.25 },
		{ 0.5, -0.25 },
		{ 0.55, 0.2 },
		{ 0.6, -0.3 },
		{ 0.55, 0.3 },
		{ 0.5, -0.2 },
		{ 0.55, 0.25 },
		{ 0.6, -0.25 },
	},
	RECOIL_ADS_MULT = 0.6,
	ADS_TIME = 0.16,
	ADS_FOV = 60,
	SPRINT_OUT_TIME = 0.15,
	EQUIP_TIME = 0.35,
	VM_HIP_OFFSET = { x = 0.85, y = -0.85, z = -1.45 },
})

-- ASSAULT RIFLE. All-round wall gun: harder hitting, slower, steady vertical climb.
local BASTION_AR = variant(TEST_RIFLE, {
	id = "bastion_ar",
	RARITY = "rare",
	displayName = "Bastion AR",
	CLASS = "rifle",
	MAKER = "kestrel",
	SOUND_SET = "rifle",
	WALL_PRICE = 1400,
	RPM = 560,
	MAG_SIZE = 30,
	RESERVE_MAX = 180,
	RELOAD_TIME = 2.1,
	RELOAD_EMPTY_TIME = 2.6,
	DAMAGE = 38,
	HEADSHOT_MULT = 2.0,
	FALLOFF_START = 50,
	FALLOFF_END = 150,
	FALLOFF_MIN_MULT = 0.7,
	SPREAD_ADS = 0.25,
	ADS_TIME = 0.24,
	ADS_FOV = 50,
	SPRINT_OUT_TIME = 0.24,
})

-- SHOTGUN. Pump action, 8 pellets in a fixed pattern; one-shots R1-3 up close, useless past ~30 studs.
local GRAVEL_12 = variant(TEST_RIFLE, {
	id = "gravel_12",
	RARITY = "uncommon",
	displayName = "Gravel 12",
	CLASS = "shotgun",
	MAKER = "ironmoor",
	SOUND_SET = "shotgun",
	WALL_PRICE = 1250,
	FIRE_MODE = "semi",
	RPM = 75, -- pump cycle 0.8 s
	MAG_SIZE = 6,
	RESERVE_MAX = 48,
	RELOAD_TIME = 2.8,
	RELOAD_EMPTY_TIME = 3.3,
	DAMAGE = 24, -- per pellet: 8 x 24 = 192 point blank
	HEADSHOT_MULT = 1.5,
	LIMB_MULT = 1.0,
	PELLETS = 8,
	PELLET_SPREAD = 4.5,
	FALLOFF_START = 8,
	FALLOFF_END = 30,
	FALLOFF_MIN_MULT = 0.25,
	MAX_RANGE = 120,
	SPREAD_HIP = 1.5,
	SPREAD_ADS = 0.8,
	SPREAD_BLOOM_PER_SHOT = 0.5,
	RECOIL_PATTERN = {
		{ 4.0, 0.4 },
		{ 4.2, -0.5 },
		{ 4.0, 0.5 },
		{ 4.3, -0.4 },
		{ 4.1, 0.5 },
		{ 4.2, -0.5 },
		{ 4.0, 0.4 },
		{ 4.3, -0.5 },
		{ 4.1, 0.4 },
		{ 4.2, -0.4 },
	},
	RECOIL_RECOVERY_FRACTION = 0.9,
	RECOIL_RECOVERY_TAU = 0.2,
	ADS_TIME = 0.22,
	ADS_FOV = 60,
	SPRINT_OUT_TIME = 0.22,
	EQUIP_TIME = 0.5,
	TRACER_EVERY = 1,
	TIMELINE_RELOAD = PUMP_RELOAD,
	TIMELINE_RELOAD_EMPTY = PUMP_RELOAD_EMPTY,
	RELOAD_SOUNDS = PUMP_SOUNDS,
	RELOAD_EMPTY_SOUNDS = PUMP_EMPTY_SOUNDS,
	TIMELINE_FIRE = PUMP_FIRE,
	FIRE_ANIM_TIME = 0.75,
})

-- LMG. Big belt box, slow to handle, strong and steady once it is firing.
local BULWARK_LMG = variant(TEST_RIFLE, {
	id = "bulwark_lmg",
	ADS_MOVE_MULT = 0.5, -- [ROBLOX] HYPOTHESIS
	RARITY = "epic",
	displayName = "Bulwark LMG",
	CLASS = "lmg",
	MAKER = "kestrel",
	SOUND_SET = "lmg",
	WALL_PRICE = 2500,
	RPM = 650,
	MAG_SIZE = 100,
	RESERVE_MAX = 400,
	RELOAD_TIME = 5.2,
	RELOAD_EMPTY_TIME = 6.0,
	DAMAGE = 42,
	HEADSHOT_MULT = 1.8,
	FALLOFF_START = 60,
	FALLOFF_END = 180,
	FALLOFF_MIN_MULT = 0.75,
	SPREAD_HIP = 3.5,
	SPREAD_ADS = 0.35,
	SPREAD_MOVE = 2.5,
	RECOIL_PATTERN = {
		{ 0.9, 0.2 },
		{ 0.95, -0.1 },
		{ 1.0, 0.3 },
		{ 0.9, -0.3 },
		{ 0.85, 0.25 },
		{ 0.8, -0.2 },
		{ 0.75, 0.3 },
		{ 0.8, -0.3 },
		{ 0.75, 0.25 },
		{ 0.8, -0.25 },
	},
	RECOIL_ADS_MULT = 0.6,
	ADS_TIME = 0.38,
	ADS_FOV = 50,
	SPRINT_OUT_TIME = 0.38,
	EQUIP_TIME = 0.7,
	VM_HIP_OFFSET = { x = 0.95, y = -1.0, z = -1.65 },
})

-- MARKSMAN. Heavy semi-auto: few big shots, rewards headshots.
local WARDEN_DMR = variant(TEST_RIFLE, {
	id = "warden_dmr",
	RARITY = "rare",
	displayName = "Warden DMR",
	CLASS = "marksman",
	MAKER = "ironmoor",
	SOUND_SET = "sniper",
	WALL_PRICE = 1500,
	FIRE_MODE = "semi",
	RPM = 260,
	MAG_SIZE = 10,
	RESERVE_MAX = 70,
	RELOAD_TIME = 2.4,
	RELOAD_EMPTY_TIME = 2.9,
	DAMAGE = 95,
	HEADSHOT_MULT = 2.5,
	FALLOFF_START = 90,
	FALLOFF_END = 250,
	FALLOFF_MIN_MULT = 0.8,
	SPREAD_HIP = 3.5,
	SPREAD_ADS = 0.1,
	SPREAD_BLOOM_PER_SHOT = 1.2,
	RECOIL_PATTERN = {
		{ 2.2, 0.2 },
		{ 2.3, -0.3 },
		{ 2.2, 0.3 },
		{ 2.4, -0.2 },
		{ 2.3, 0.25 },
		{ 2.2, -0.25 },
		{ 2.4, 0.2 },
		{ 2.3, -0.3 },
		{ 2.2, 0.3 },
		{ 2.4, -0.2 },
	},
	ADS_TIME = 0.3,
	ADS_FOV = 40,
	SPRINT_OUT_TIME = 0.3,
})

-- HEAVY WILDCARD. Rotary gun: 0.45 s spin-up, then a wall of lead. Not on walls (WALL_PRICE 0): the Reliquary box only,
-- once it exists. Test arena has a debug wall slot for it.
local THRESHER_RX = variant(TEST_RIFLE, {
	id = "thresher_rx",
	RARITY = "legendary",
	displayName = "Thresher RX",
	CLASS = "heavy",
	MAKER = "redvane",
	SOUND_SET = "heavy",
	WALL_PRICE = 0,
	RPM = 1100,
	MAG_SIZE = 150,
	RESERVE_MAX = 450,
	RELOAD_TIME = 6.0,
	RELOAD_EMPTY_TIME = 6.5,
	DAMAGE = 34,
	HEADSHOT_MULT = 1.5,
	SPINUP_TIME = 0.45,
	FALLOFF_START = 40,
	FALLOFF_END = 140,
	FALLOFF_MIN_MULT = 0.6,
	SPREAD_HIP = 3.0,
	SPREAD_ADS = 1.2,
	SPREAD_BLOOM_PER_SHOT = 0.15,
	SPREAD_BLOOM_MAX = 2.5,
	SPREAD_MOVE = 3.0,
	RECOIL_PATTERN = {
		{ 0.35, 0.15 },
		{ 0.35, -0.15 },
		{ 0.4, 0.2 },
		{ 0.35, -0.2 },
		{ 0.4, 0.15 },
		{ 0.35, -0.15 },
		{ 0.4, 0.2 },
		{ 0.35, -0.2 },
		{ 0.4, 0.15 },
		{ 0.35, -0.15 },
	},
	RECOIL_ADS_MULT = 0.8,
	ADS_TIME = 0.45,
	ADS_FOV = 58,
	SPRINT_OUT_TIME = 0.45,
	EQUIP_TIME = 0.9,
	FIRE_BURST_TOLERANCE = 5,
	VM_HIP_OFFSET = { x = 1.0, y = -1.05, z = -1.7 },
})

-- Asset drop 2026-12-02 (D-039). Seven more weapons built for the models the owner supplied
-- (C:/Users/Sonia/Desktop/Stains-of-blood-assets/import/weapons). Original names; the models' real-world names never appear in game.
-- Every number is a [ROBLOX] HYPOTHESIS balance placeholder (BO3 stats UNKNOWN, UQ-009).

-- MACHINE PISTOL (common). Secondary-slot bullet hose: huge rate, weak, short range.
local WASP_MP = variant(TEST_PISTOL, {
	id = "wasp_mp",
	RARITY = "common",
	displayName = "Wasp MP",
	CLASS = "smg",
	MAKER = "ashgrove",
	SOUND_SET = "smg",
	FIRE_MODE = "auto",
	RPM = 1000,
	MAG_SIZE = 30,
	RESERVE_MAX = 150,
	RELOAD_TIME = 1.7,
	RELOAD_EMPTY_TIME = 2.0,
	DAMAGE = 22,
	FALLOFF_START = 15,
	FALLOFF_END = 50,
	FALLOFF_MIN_MULT = 0.45,
	MAX_RANGE = 200,
	SPREAD_HIP = 2.6,
	SPREAD_ADS = 0.9,
	SPREAD_BLOOM_PER_SHOT = 0.25,
	RECOIL_PATTERN = {
		{ 0.5, 0.3 },
		{ 0.55, -0.35 },
		{ 0.5, 0.4 },
		{ 0.6, -0.4 },
		{ 0.55, 0.35 },
		{ 0.6, -0.3 },
		{ 0.5, 0.4 },
		{ 0.55, -0.4 },
		{ 0.6, 0.3 },
		{ 0.55, -0.35 },
	},
})

-- BATTLE RIFLE (uncommon). Cheaper, kickier cousin of the Bastion.
local RIDGEBACK_AR = variant(TEST_RIFLE, {
	id = "ridgeback_ar",
	RARITY = "uncommon",
	displayName = "Ridgeback AR",
	CLASS = "rifle",
	MAKER = "redvane",
	SOUND_SET = "rifle",
	RPM = 600,
	MAG_SIZE = 30,
	RESERVE_MAX = 150,
	RELOAD_TIME = 2.3,
	RELOAD_EMPTY_TIME = 2.8,
	DAMAGE = 34,
	FALLOFF_START = 40,
	FALLOFF_END = 130,
	FALLOFF_MIN_MULT = 0.65,
	RECOIL_PATTERN = {
		{ 0.9, 0.1 },
		{ 1.0, 0.25 },
		{ 1.1, -0.15 },
		{ 1.1, 0.35 },
		{ 1.15, -0.3 },
		{ 1.2, 0.2 },
		{ 1.2, -0.35 },
		{ 1.1, 0.35 },
		{ 1.1, -0.25 },
		{ 1.05, 0.3 },
	},
})

-- SUPPRESSED CARBINE (rare). Quiet, accurate, no tracers.
local HUSHLINE_PDW = variant(TEST_RIFLE, {
	id = "hushline_pdw",
	RARITY = "rare",
	displayName = "Hushline PDW",
	CLASS = "rifle",
	MAKER = "kestrel",
	SOUND_SET = "suppressed",
	RPM = 720,
	MAG_SIZE = 30,
	RESERVE_MAX = 180,
	RELOAD_TIME = 1.9,
	RELOAD_EMPTY_TIME = 2.4,
	DAMAGE = 36,
	HEADSHOT_MULT = 2.2,
	FALLOFF_START = 30,
	FALLOFF_END = 110,
	FALLOFF_MIN_MULT = 0.65,
	SPREAD_HIP = 2.0,
	SPREAD_ADS = 0.3,
	RECOIL_ADS_MULT = 0.6,
	ADS_TIME = 0.18,
	TRACER_EVERY = 0,
	VM_HIP_OFFSET = { x = 0.85, y = -0.85, z = -1.5 },
})

-- FOUR-BARREL SHOTGUN (epic). Two quick double-taps, then a long reload; 12 pellets a barrel.
local QUARTET_SG = variant(GRAVEL_12, {
	id = "quartet_sg",
	RARITY = "epic",
	displayName = "Quartet",
	MAKER = "redvane",
	RPM = 160,
	MAG_SIZE = 4,
	RESERVE_MAX = 40,
	RELOAD_TIME = 3.0,
	RELOAD_EMPTY_TIME = 3.0,
	DAMAGE = 30, -- per pellet: 12 x 30 = 360 point blank
	PELLETS = 12,
	PELLET_SPREAD = 6,
	FALLOFF_START = 10,
	FALLOFF_END = 32,
	RECOIL_PATTERN = {
		{ 5.5, 0.6 },
		{ 5.8, -0.7 },
		{ 5.5, 0.7 },
		{ 5.8, -0.6 },
		{ 5.5, 0.6 },
		{ 5.8, -0.7 },
		{ 5.5, 0.7 },
		{ 5.8, -0.6 },
		{ 5.5, 0.6 },
		{ 5.8, -0.7 },
	},
	EQUIP_TIME = 0.6,
	TIMELINE_RELOAD = BREAK_RELOAD,
	TIMELINE_RELOAD_EMPTY = BREAK_RELOAD,
	RELOAD_SOUNDS = BREAK_SOUNDS,
	RELOAD_EMPTY_SOUNDS = BREAK_SOUNDS,
	TIMELINE_FIRE = BREAK_FIRE,
	FIRE_ANIM_TIME = 0.3,
})

-- ROCKET LAUNCHER (epic). One rocket, big blast. No friendly fire and no self-damage (D-039 HYPOTHESIS: keep the
-- co-op loop forgiving; BO3's own launcher self-damage rules are not researched).
local SUNDER_RL = variant(TEST_RIFLE, {
	id = "sunder_rl",
	RARITY = "epic",
	displayName = "Sunder RL",
	CLASS = "launcher",
	ATTACK = "explosive",
	MAKER = "redvane",
	SOUND_SET = "launcher",
	FIRE_MODE = "semi",
	RPM = 50,
	MAG_SIZE = 1,
	RESERVE_MAX = 10,
	RELOAD_TIME = 2.8,
	RELOAD_EMPTY_TIME = 2.8,
	DAMAGE = 0, -- the rocket itself does nothing; the explosion does the work
	EXPLOSION_RADIUS = 16,
	EXPLOSION_DAMAGE = 1400, -- one-shots up to ~R12 in the core (zombie-health.md R10 1045, R15 1679)
	EXPLOSION_MIN_MULT = 0.25,
	PROJECTILE_SPEED = 160,
	MAX_RANGE = 400,
	SPREAD_HIP = 1.0,
	SPREAD_ADS = 0.2,
	SPREAD_BLOOM_PER_SHOT = 0,
	TRACER_EVERY = 0,
	RECOIL_PATTERN = {
		{ 6, 0.5 },
		{ 6, -0.5 },
		{ 6, 0.5 },
		{ 6, -0.5 },
		{ 6, 0.5 },
		{ 6, -0.5 },
		{ 6, 0.5 },
		{ 6, -0.5 },
		{ 6, 0.5 },
		{ 6, -0.5 },
	},
	ADS_TIME = 0.35,
	ADS_FOV = 50,
	SPRINT_OUT_TIME = 0.35,
	EQUIP_TIME = 0.8,
	VM_HIP_OFFSET = { x = 0.9, y = -0.7, z = -1.4 },
	TIMELINE_RELOAD = ROCKET_RELOAD,
	TIMELINE_RELOAD_EMPTY = ROCKET_RELOAD,
	RELOAD_SOUNDS = ROCKET_SOUNDS,
	RELOAD_EMPTY_SOUNDS = ROCKET_SOUNDS,
})

-- KATANA (rare). Melee weapon in a gun slot: hold to keep swinging, cuts up to 3 zombies in a 100 deg arc, never reloads.
local NIGHTCLEAVER = variant(TEST_RIFLE, {
	id = "nightcleaver",
	RARITY = "rare",
	displayName = "Nightcleaver",
	CLASS = "melee",
	ATTACK = "melee",
	INFINITE_AMMO = true,
	MAKER = "ironmoor",
	SOUND_SET = "melee",
	FIRE_MODE = "auto",
	RPM = 100, -- 0.6 s a swing
	MAG_SIZE = 1,
	RESERVE_MAX = 0,
	DAMAGE = 600, -- one swing to R5 (550), two to ~R11
	HEADSHOT_MULT = 1,
	LIMB_MULT = 1,
	FALLOFF_START = 100,
	FALLOFF_END = 200,
	FALLOFF_MIN_MULT = 1,
	MAX_RANGE = 12,
	MELEE_RANGE = 9,
	MELEE_ARC_DEG = 100,
	MELEE_MAX_TARGETS = 3,
	SPREAD_HIP = 0,
	SPREAD_ADS = 0,
	SPREAD_BLOOM_PER_SHOT = 0,
	SPREAD_MOVE = 0,
	SPREAD_AIR = 0,
	TRACER_EVERY = 0,
	RECOIL_PATTERN = {
		{ 0, 0 },
		{ 0, 0 },
		{ 0, 0 },
		{ 0, 0 },
		{ 0, 0 },
		{ 0, 0 },
		{ 0, 0 },
		{ 0, 0 },
		{ 0, 0 },
		{ 0, 0 },
	},
	RECOIL_JITTER = 0,
	ADS_FOV = 70,
	EQUIP_TIME = 0.35,
	VM_HIP_OFFSET = { x = 0.8, y = -0.9, z = -1.4 },
	TIMELINE_EQUIP = BLADE_EQUIP,
	TIMELINE_FIRE = BLADE_SWING,
	FIRE_ANIM_TIME = 0.5,
})

-- LASER RIFLE (legendary, box only). Green radiation beam that pierces 5 zombies; no falloff.
local LUMEN_LANCE = variant(TEST_RIFLE, {
	id = "lumen_lance",
	RARITY = "legendary",
	displayName = "Lumen Lance",
	CLASS = "energy",
	ATTACK = "beam",
	MAKER = "redvane",
	SOUND_SET = "energy",
	FIRE_MODE = "auto",
	RPM = 300,
	MAG_SIZE = 20,
	RESERVE_MAX = 160,
	RELOAD_TIME = 2.5,
	RELOAD_EMPTY_TIME = 2.5,
	DAMAGE = 900,
	HEADSHOT_MULT = 1.2,
	LIMB_MULT = 1,
	PIERCE = 5,
	FALLOFF_START = 400,
	FALLOFF_END = 500,
	FALLOFF_MIN_MULT = 1,
	MAX_RANGE = 400,
	SPREAD_HIP = 0.8,
	SPREAD_ADS = 0.1,
	TRACER_EVERY = 1,
	TRACER_COLOR = { 90, 255, 170 },
	RECOIL_PATTERN = {
		{ 0.6, 0.05 },
		{ 0.6, -0.05 },
		{ 0.6, 0.05 },
		{ 0.6, -0.05 },
		{ 0.6, 0.05 },
		{ 0.6, -0.05 },
		{ 0.6, 0.05 },
		{ 0.6, -0.05 },
		{ 0.6, 0.05 },
		{ 0.6, -0.05 },
	},
	TIMELINE_RELOAD = CELL_RELOAD,
	TIMELINE_RELOAD_EMPTY = CELL_RELOAD,
})

-- ARC CASTER (D-045, mythic, quest reward only: "The Conduit", D-046). Wonder weapon: a lightning bolt that hits like a
-- truck and arcs on to 5 more zombies within 14 studs, each jump at 80 % of the last. Semi-auto, slow, small reserve so
-- it stays a power tool rather than the only gun. [ROBLOX] HYPOTHESIS balance (no BO3 numbers used).
local ARC_CASTER = variant(TEST_RIFLE, {
	id = "arc_caster",
	RARITY = "mythic",
	displayName = "Arc Caster",
	CLASS = "energy",
	ATTACK = "chain",
	MAKER = "redvane",
	SOUND_SET = "energy",
	FIRE_MODE = "semi",
	RPM = 110,
	MAG_SIZE = 6,
	RESERVE_MAX = 42,
	RELOAD_TIME = 2.8,
	RELOAD_EMPTY_TIME = 2.8,
	DAMAGE = 2400,
	HEADSHOT_MULT = 1,
	LIMB_MULT = 1,
	CHAIN_JUMPS = 5,
	CHAIN_RADIUS = 14,
	CHAIN_FALLOFF = 0.8,
	FALLOFF_START = 300,
	FALLOFF_END = 400,
	FALLOFF_MIN_MULT = 1,
	MAX_RANGE = 300,
	SPREAD_HIP = 0.4,
	SPREAD_ADS = 0.05,
	TRACER_EVERY = 1,
	TRACER_COLOR = { 120, 200, 255 },
	RECOIL_PATTERN = {
		{ 3.5, 0.4 },
		{ 3.5, -0.4 },
		{ 3.5, 0.4 },
		{ 3.5, -0.4 },
		{ 3.5, 0.4 },
		{ 3.5, -0.4 },
		{ 3.5, 0.4 },
		{ 3.5, -0.4 },
		{ 3.5, 0.4 },
		{ 3.5, -0.4 },
	},
	TIMELINE_RELOAD = CELL_RELOAD,
	TIMELINE_RELOAD_EMPTY = CELL_RELOAD,
})

-- D-096 per-map wonder weapons (quest rewards only, mythic, procedural models; original designs, no BO3 numbers).
-- BONE LANCE (Hollowmere, "The Ossuary"): a slow bone-white beam that passes through every zombie in a line.
local BONE_LANCE = variant(LUMEN_LANCE, {
	id = "bone_lance",
	RARITY = "mythic",
	displayName = "Bone Lance",
	FIRE_MODE = "semi",
	RPM = 75,
	MAG_SIZE = 5,
	RESERVE_MAX = 40,
	RELOAD_TIME = 2.6,
	RELOAD_EMPTY_TIME = 2.6,
	DAMAGE = 3000,
	HEADSHOT_MULT = 1,
	PIERCE = 25,
	SPREAD_HIP = 0.3,
	SPREAD_ADS = 0.03,
	TRACER_COLOR = { 240, 228, 200 },
})
-- ISOTOPE LAUNCHER (Zone-7, "The Reactor"): a three-shot launcher whose green blasts are huge and stay deadly at the edge.
local ISOTOPE_LAUNCHER = variant(SUNDER_RL, {
	id = "isotope_launcher",
	RARITY = "mythic",
	displayName = "Isotope Launcher",
	CLASS = "launcher",
	RPM = 75,
	MAG_SIZE = 3,
	RESERVE_MAX = 24,
	RELOAD_TIME = 3,
	RELOAD_EMPTY_TIME = 3,
	EXPLOSION_RADIUS = 20,
	EXPLOSION_DAMAGE = 4000,
	EXPLOSION_MIN_MULT = 0.45,
	PROJECTILE_SPEED = 130,
	TRACER_COLOR = { 120, 255, 90 },
})

-- D-137: three more guns on models we already have (WeaponModels.MODEL_OF) and Ashfall's own wonder weapon.
-- LONGNAIL: slow heavy rifle; one round goes through a whole corridor. [ROBLOX] HYPOTHESIS balance, like the rest.
local LONGNAIL = variant(WARDEN_DMR, {
	id = "longnail_sr",
	RARITY = "epic",
	displayName = "Longnail",
	RPM = 55,
	MAG_SIZE = 5,
	RESERVE_MAX = 40,
	RELOAD_TIME = 3,
	RELOAD_EMPTY_TIME = 3.4,
	DAMAGE = 520,
	HEADSHOT_MULT = 3,
	PIERCE = 6,
	ADS_FOV = 30,
	ADS_TIME = 0.4,
	SPREAD_HIP = 5,
	TRACER_COLOR = { 255, 236, 190 },
})
-- MOURNER: the Harrow with a hundred-round belly. Never stops, never hits hard.
local MOURNER = variant(HARROW_SMG, {
	id = "mourner_smg",
	RARITY = "rare",
	displayName = "Mourner",
	RPM = 900,
	MAG_SIZE = 80,
	RESERVE_MAX = 320,
	RELOAD_TIME = 2.9,
	RELOAD_EMPTY_TIME = 3.3,
	DAMAGE = 27,
	ADS_MOVE_MULT = 0.6,
	EQUIP_TIME = 0.6,
})
-- GOSPEL: a revolver that fires shot shells. A shotgun you can wear on your hip.
local GOSPEL = variant(EMBER_38, {
	id = "gospel_sg",
	RARITY = "rare",
	displayName = "Gospel",
	CLASS = "shotgun",
	SOUND_SET = "shotgun",
	RPM = 120,
	MAG_SIZE = 5,
	RESERVE_MAX = 50,
	DAMAGE = 42,
	HEADSHOT_MULT = 1.5,
	PELLETS = 7,
	PELLET_SPREAD = 5,
	FALLOFF_START = 8,
	FALLOFF_END = 28,
	FALLOFF_MIN_MULT = 0.25,
	MAX_RANGE = 120,
})
-- CINDER MAW (Ashfall, "The Furnace"): a short roaring line of fire that goes through everything in front of you.
local CINDER_MAW = variant(LUMEN_LANCE, {
	id = "cinder_maw",
	RARITY = "mythic",
	displayName = "Cinder Maw",
	RPM = 600,
	MAG_SIZE = 100,
	RESERVE_MAX = 400,
	RELOAD_TIME = 3,
	RELOAD_EMPTY_TIME = 3,
	DAMAGE = 650,
	HEADSHOT_MULT = 1,
	PIERCE = 20,
	MAX_RANGE = 55,
	SPREAD_HIP = 2.5,
	SPREAD_ADS = 1.5,
	TRACER_COLOR = { 255, 120, 30 },
})

local DEFS: { [string]: WeaponDef } = {}
for _, def in
	{
		TEST_RIFLE,
		TEST_PISTOL,
		CINDER_P9,
		EMBER_38,
		HARROW_SMG,
		BASTION_AR,
		GRAVEL_12,
		BULWARK_LMG,
		WARDEN_DMR,
		THRESHER_RX,
		WASP_MP,
		RIDGEBACK_AR,
		HUSHLINE_PDW,
		QUARTET_SG,
		SUNDER_RL,
		NIGHTCLEAVER,
		LUMEN_LANCE,
		ARC_CASTER,
		BONE_LANCE,
		ISOTOPE_LAUNCHER,
		LONGNAIL,
		MOURNER,
		GOSPEL,
		CINDER_MAW,
	}
do
	-- D-039: the wall price comes from the rarity tier (test guns stay 0: never on a wall)
	if string.sub(def.id, 1, 5) ~= "test_" then
		(def :: any).WALL_PRICE = (WeaponConfig.RARITY :: any)[def.RARITY].price
	end
	DEFS[def.id] = def
end
-- D-041 Blood Forge: every real weapon gets a forged twin "<id>_forged". [ROBLOX] HYPOTHESIS numbers (BO3 upgrade
-- stats are not researched, UQ-009): double damage, +50 % magazine (at least +1), double reserve, explosives +4 studs of
-- radius, beams pierce 3 more, a red-gold tracer. Not sold on walls (WALL_PRICE 0); rarity kept for the HUD colour.
WeaponConfig.FORGED_SUFFIX = "_forged"
WeaponConfig.FORGED_PREFIX = "Bloodforged "
local function forge(def: WeaponDef): WeaponDef
	local f = table.clone(def) :: any
	f.id = def.id .. WeaponConfig.FORGED_SUFFIX
	f.displayName = WeaponConfig.FORGED_PREFIX .. def.displayName
	f.FORGED = true
	f.BASE_ID = def.id
	f.WALL_PRICE = 0
	f.DAMAGE = def.DAMAGE * 2
	f.EXPLOSION_DAMAGE = def.EXPLOSION_DAMAGE * 2
	f.EXPLOSION_RADIUS = if def.EXPLOSION_RADIUS > 0 then def.EXPLOSION_RADIUS + 4 else 0
	f.PIERCE = if def.ATTACK == "beam" then def.PIERCE + 3 else def.PIERCE
	f.CHAIN_JUMPS = if def.ATTACK == "chain" then def.CHAIN_JUMPS + 3 else def.CHAIN_JUMPS -- D-045
	if not def.INFINITE_AMMO then
		f.MAG_SIZE = math.max(def.MAG_SIZE + 1, math.ceil(def.MAG_SIZE * 1.5))
		f.RESERVE_MAX = math.max(def.RESERVE_MAX * 2, f.MAG_SIZE * 2)
	end
	f.TRACER_COLOR = if def.ATTACK == "beam" then { 255, 120, 60 } else { 255, 84, 40 }
	return f :: WeaponDef
end
local plain: { WeaponDef } = {}
for _, def in DEFS do
	if string.sub(def.id, 1, 5) ~= "test_" then
		table.insert(plain, def)
	end
end
for _, def in plain do
	local f = forge(def)
	DEFS[f.id] = f
end

-- Gap step 12 (2026-12-05): the Grinder power-up gun (BO3 "Death Machine" idea: a 30 s personal rotary gun —
-- `_zm_powerup_weapon_minigun.gsc` [DECOMP] STRONGLY SUPPORTED). Never sold, never in the box (FORGED flag keeps it
-- out of the box and the forge), endless ammo while it lasts. Uses the Thresher's model. Numbers [ROBLOX] HYPOTHESIS.
do
	local g = table.clone(DEFS["thresher_rx"]) :: any
	g.id = "grinder"
	g.displayName = "Grinder"
	g.FORGED = true
	g.BASE_ID = "thresher_rx"
	g.WALL_PRICE = 0
	g.DAMAGE = 400
	g.HEADSHOT_MULT = 1
	g.SPINUP_TIME = 0.15
	g.INFINITE_AMMO = true
	g.SPREAD_HIP = 2.2
	g.TRACER_COLOR = { 255, 200, 80 }
	DEFS[g.id] = g :: WeaponDef
end

-- Gap step 17 (2026-12-05): the Grave Howler, the Wrath specialist weapon (BO3 hero-weapon idea: wielded for a short
-- time when the kill meter is full). A rapid pump blast that cuts through crowds. Never sold, never in the box (FORGED
-- flag), endless ammo while wielded. Uses the Gravel 12's model. Numbers [ROBLOX] HYPOTHESIS.
do
	local g = table.clone(DEFS["gravel_12"]) :: any
	g.id = "grave_howler"
	g.displayName = "Grave Howler"
	g.FORGED = true
	g.BASE_ID = "gravel_12"
	g.WALL_PRICE = 0
	g.DAMAGE = 600 -- per pellet
	g.RPM = 150
	g.INFINITE_AMMO = true
	g.TRACER_COLOR = { 200, 40, 255 }
	DEFS[g.id] = g :: WeaponDef
end

deepFreeze(DEFS)
deepFreeze(WeaponConfig.RARITY)
deepFreeze(WeaponConfig.MAKERS)
deepFreeze(WeaponConfig.DEFAULT_LOADOUT)
deepFreeze(WeaponConfig.START_LOADOUT)

-- Weapon definition for an id, or nil for an unknown id.
function WeaponConfig.get(id: string): WeaponDef?
	return DEFS[id]
end

-- D-039: price of a weapon from its rarity tier (0 = not sold on walls / unknown id).
function WeaponConfig.priceOf(id: string): number
	local def = DEFS[id]
	return if def then def.WALL_PRICE else 0
end

-- D-041: the forged id for a weapon (nil when it has none: test guns, already forged, unknown).
function WeaponConfig.forgedOf(id: string): string?
	local def = DEFS[id]
	if def == nil or def.FORGED then
		return nil
	end
	local fid = id .. WeaponConfig.FORGED_SUFFIX
	return if DEFS[fid] then fid else nil
end

-- Every weapon id (diagnostics / tests).
function WeaponConfig.ids(): { string }
	local out = {}
	for id in DEFS do
		table.insert(out, id)
	end
	table.sort(out)
	return out
end

return table.freeze(WeaponConfig)
