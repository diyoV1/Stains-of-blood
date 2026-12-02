--!strict
-- WeaponConfig: every gun tunable (architecture/weapons.md section 8, D-015 APPROVED 2026-12-02 with the recommended defaults).
-- Pure data, no Roblox APIs, deeply frozen. Weapon stats are NOT researched from BO3 (UNKNOWN, UQ-009): every gun number is a
-- placeholder aimed at the TTK table in weapons.md section 9. Anything marked [ROBLOX] is feel / network tuning.
-- Format: -- value — source — [ORIGIN] CONFIDENCE. Units: studs, seconds, degrees unless stated.
-- Vectors are plain { x, y, z } tables and poses are plain tables so the modules stay testable under Lune.
-- Sound slots (SOUNDS) are empty on purpose (D-016: no audio assets until approved, content-pipeline skill).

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
	SOUNDS: { [string]: string },
}

local WeaponConfig = {}

-- ReplicatedStorage folder (created by WeaponService) that holds the four remotes.
WeaponConfig.REMOTES_FOLDER = "WeaponRemotes" -- [ROBLOX] naming
-- Weapon id given on every spawn until wall-buys exist (architecture/weapons.md section 7).
WeaponConfig.DEFAULT_WEAPON_ID = "test_rifle" -- [ROBLOX] temporary
-- Loadout given on every spawn until wall-buys exist: slot 1 primary, slot 2 secondary (D-019) — [ROBLOX] temporary
WeaponConfig.DEFAULT_LOADOUT = { "test_rifle", "test_pistol" }

local TEST_RIFLE: WeaponDef = {
	id = "test_rifle",
	displayName = "Test Rifle", -- placeholder name, real names deferred by D-004
	SLOT = "primary",
	FIRE_MODE = "auto", -- [ROBLOX] HYPOTHESIS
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
	-- Sound slots, all empty (D-016). Fill with a SoundId string when an audio asset is approved.
	SOUNDS = {
		FIRE = "",
		FIRE_TAIL = "",
		DRY = "",
		MAG_OUT = "",
		MAG_IN = "",
		BOLT = "",
		ADS_IN = "",
		ADS_OUT = "",
		HIT = "",
		HEADSHOT = "",
		KILL = "",
		SHELL = "",
	},
}

-- Secondary (D-019). Every stat is a placeholder like the rifle's (UQ-009 UNKNOWN); feel numbers are [ROBLOX] HYPOTHESIS.
local TEST_PISTOL: WeaponDef = {
	id = "test_pistol",
	displayName = "Test Pistol", -- placeholder name (D-004)
	SLOT = "secondary",
	FIRE_MODE = "semi", -- [ROBLOX] HYPOTHESIS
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
	SOUNDS = {
		FIRE = "",
		FIRE_TAIL = "",
		DRY = "",
		MAG_OUT = "",
		MAG_IN = "",
		BOLT = "",
		ADS_IN = "",
		ADS_OUT = "",
		HIT = "",
		HEADSHOT = "",
		KILL = "",
		SHELL = "",
	},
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

local DEFS: { [string]: WeaponDef } = { [TEST_RIFLE.id] = TEST_RIFLE, [TEST_PISTOL.id] = TEST_PISTOL }
deepFreeze(DEFS)
deepFreeze(WeaponConfig.DEFAULT_LOADOUT)

-- Weapon definition for an id, or nil for an unknown id.
function WeaponConfig.get(id: string): WeaponDef?
	return DEFS[id]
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
