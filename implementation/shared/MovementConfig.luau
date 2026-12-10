--!strict
-- MovementConfig: every player-movement tunable (architecture/movement.md, D-014 APPROVED 2026-12-01).
-- This is the single source for player movement numbers. Config.PLAYER_WALK_SPEED / PLAYER_SPRINT_SPEED must equal
-- WALK_SPEED / SPRINT_SPEED here (enforced by tests/unit/MovementConfig.spec.luau; Config cannot require this module
-- because Lune and Roblox resolve require paths differently).
-- Player movement is NOT researched from BO3 (UNKNOWN, spec section 1): every value is [ROBLOX] HYPOTHESIS tuning.
-- Format: -- value — source — [ORIGIN] CONFIDENCE. Pure data, no Roblox APIs, deeply frozen.
-- Units: studs, seconds, degrees.

export type Bindings = {
	SPRINT_KEYS: { string },
	SPRINT_GAMEPAD: { string },
	CROUCH_KEYS: { string },
	CROUCH_GAMEPAD: { string },
	JUMP_KEYS: { string },
	JUMP_GAMEPAD: { string },
	-- touch button titles / positions are applied by MovementController
	MOBILE_SPRINT_TITLE: string,
	MOBILE_CROUCH_TITLE: string,
}

export type MovementConfig = {
	-- Speeds
	WALK_SPEED: number,
	SPRINT_SPEED: number,
	CROUCH_SPEED: number,
	GROUND_ACCEL: number,
	GROUND_DECEL: number,
	AIR_ACCEL: number,
	OVERSPEED_DECEL: number,

	-- Jump
	JUMP_HEIGHT: number,
	GRAVITY: number,
	COYOTE_TIME: number,
	JUMP_BUFFER: number,
	LAND_IGNORE_TIME: number,

	-- Stamina
	STAMINA_MAX: number,
	STAMINA_DRAIN_RATE: number,
	STAMINA_REGEN_DELAY: number,
	STAMINA_REGEN_RATE: number,
	SPRINT_MIN_START: number,
	SPRINT_FORWARD_DOT: number,

	-- Tactical sprint
	TAC_SPRINT_SPEED: number,
	TAC_SPRINT_TIME: number,
	TAC_SPRINT_RECHARGE: number,
	TAC_SPRINT_DRAIN_MULT: number,
	TAC_DOUBLE_TAP_WINDOW: number,

	-- Slide
	SLIDE_MIN_ENTRY_SPEED: number,
	SLIDE_START_BOOST: number,
	SLIDE_EXIT_SPEED: number,
	SLIDE_FRICTION: number,
	SLIDE_DOWNHILL_ACCEL: number,
	SLIDE_SPEED_CAP: number,
	SLIDE_JUMP_SPEED_CAP: number,
	SLIDE_STAMINA_COST: number,
	SLIDE_COOLDOWN: number,
	SLIDE_MIN_TIME: number,
	SLIDE_MAX_TIME: number,
	SLIDE_SPRINT_GRACE: number,
	SLIDE_CANCEL_MIN_TIME: number,

	-- Mantle
	MANTLE_MIN_HEIGHT: number,
	MANTLE_MAX_HEIGHT: number,
	MANTLE_REACH: number,
	MANTLE_TIME: number,
	MANTLE_EXIT_SPEED: number,
	MANTLE_CLEARANCE: number,

	-- Sensors (client)
	HEADROOM_CHECK: number,
	GROUND_RAY_LENGTH: number,

	-- Feel
	FEEL_SCALE: number,
	FOV_BASE: number,
	FOV_SPRINT_KICK: number,
	FOV_SLIDE_KICK: number,
	FOV_LERP_TAU: number,
	FOV_TAC_SPRINT_KICK: number,
	FOV_SPRING_FREQ: number,
	FOV_SPRING_DAMPING: number,
	BOB_AMP_Y: number,
	BOB_AMP_X: number,
	BOB_STRIDE: number,
	BOB_FADE_TAU: number,
	SLIDE_TILT_DEG: number,
	TILT_TAU: number,
	LAND_DIP_PER_SPEED: number,
	LAND_DIP_MAX: number,
	LAND_RECOVER_TIME: number,
	LAND_DIP_MIN_IMPACT: number,
	CROUCH_CAMERA_DROP: number,
	SLIDE_CAMERA_DROP: number,
	CAMERA_DROP_TAU: number,
	LOW_STAMINA_BREATH: number,

	-- Sounds (placeholder slots; empty = silent. Register real IDs through the content-pipeline asset registry)
	SOUND_FOOTSTEP_WALK: string,
	SOUND_FOOTSTEP_SPRINT: string,
	SOUND_FOOTSTEP_CROUCH: string,
	SOUND_SLIDE_START: string,
	SOUND_SLIDE_LOOP: string,
	SOUND_LAND: string,
	SOUND_MANTLE: string,
	SOUND_BREATH_LOW_STAMINA: string,

	-- Guard (server)
	GUARD_SAMPLE_HZ: number,
	GUARD_SPEED_TOLERANCE: number,
	GUARD_LAG_SLACK: number,
	GUARD_VERTICAL_SLACK: number,
	GUARD_MAX_PING_S: number,
	GUARD_TELEPORT_DIST: number,
	GUARD_BUCKET_MAX: number,
	GUARD_BUCKET_DRAIN: number,
	GUARD_FLY_HEIGHT: number,
	GUARD_FLY_TIME: number,
	GUARD_GROUNDED_HEIGHT: number,

	-- Input
	SPRINT_MODE: string,
	BINDINGS: Bindings,

	-- Debug (development only; keep false)
	DEBUG_MOVEMENT_HUD: boolean,
}

local MovementConfig: MovementConfig = {
	-- Speeds ----------------------------------------------------------------------
	-- 16 studs/s — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS (= Roblox default WalkSpeed)
	WALK_SPEED = 16,
	-- 24 studs/s — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS (1.5 x walk)
	SPRINT_SPEED = 24,
	-- 8 studs/s — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS
	CROUCH_SPEED = 8,
	-- 120 studs/s^2 — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS (0 -> sprint in 0.2 s)
	GROUND_ACCEL = 120,
	-- 160 studs/s^2 — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS (sprint -> 0 in 0.15 s)
	GROUND_DECEL = 160,
	-- 20 studs/s^2 — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS (air control; cannot exceed takeoff speed)
	AIR_ACCEL = 20,
	-- 40 studs/s^2 — [ROBLOX] HYPOTHESIS (owner tuning 2026-12-02, "Warzone feel"): when the player is still moving but the
	-- target speed drops (Shift released, landing from a fast jump, slide cancel), extra speed bleeds off at this rate instead
	-- of GROUND_DECEL. Sprint 24 -> walk 16 takes 0.2 s; momentum from a slide-jump survives the landing. Stopping (no move
	-- input) still uses GROUND_DECEL.
	OVERSPEED_DECEL = 40,

	-- Jump --------------------------------------------------------------------------
	-- 5 studs — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS (Roblox default is 7.2)
	JUMP_HEIGHT = 5,
	-- 196.2 studs/s^2 — architecture/movement.md §9 — [ROBLOX] Workspace.Gravity default; the controller reads the live value
	GRAVITY = 196.2,
	-- 0.12 s — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS
	COYOTE_TIME = 0.12,
	-- 0.15 s — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS
	JUMP_BUFFER = 0.15,
	-- 0.1 s — [ROBLOX] HYPOTHESIS (our addition): after leaving the ground by jumping, the "grounded" sensor is ignored
	-- this long, because the Humanoid still reports a floor for a frame or two after the upward velocity is applied
	LAND_IGNORE_TIME = 0.1,

	-- Stamina -------------------------------------------------------------------------
	-- 6.4 s of sprint — architecture/movement.md §10 was 4.0; owner tuning 2026-12-02 (+60 %) — [ROBLOX] HYPOTHESIS
	-- (scaled by Player attribute MoveStaminaMult)
	STAMINA_MAX = 6.4,
	-- 1 s per s — [ROBLOX] HYPOTHESIS: sprinting drains stamina 1:1 with time (STAMINA_MAX is "seconds of sprint")
	STAMINA_DRAIN_RATE = 1,
	-- 0.6 s — architecture/movement.md §10 was 1.0; owner tuning 2026-12-02 (faster regen) — [ROBLOX] HYPOTHESIS: delay after
	-- stamina use before regeneration starts
	STAMINA_REGEN_DELAY = 0.6,
	-- 3.2 s per s — architecture/movement.md §10 was 2.0; owner tuning 2026-12-02 (empty -> full in 2 s) — [ROBLOX] HYPOTHESIS
	STAMINA_REGEN_RATE = 3.2,
	-- 0.5 s of stamina — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS: minimum stamina to start a sprint
	SPRINT_MIN_START = 0.5,
	-- 0.5 (= cos 60 deg) — architecture/movement.md §4 — [ROBLOX] HYPOTHESIS: move direction must stay inside a +-60 deg cone
	-- around the character's facing OR the camera look (whichever is closer), so fast mouse turns do not cancel sprint
	SPRINT_FORWARD_DOT = 0.5,

	-- Tactical sprint (owner request 2026-12-02: short burst on double-tap Shift) ------------------
	-- 30 studs/s — [ROBLOX] HYPOTHESIS: tactical sprint speed (1.25 x sprint; below SLIDE_SPEED_CAP so the guard allows it)
	TAC_SPRINT_SPEED = 30,
	-- 1.6 s — [ROBLOX] HYPOTHESIS: length of one tactical sprint burst, then it drops to normal sprint
	TAC_SPRINT_TIME = 1.6,
	-- 4 s — [ROBLOX] HYPOTHESIS: time after a burst ends before the next one is available
	TAC_SPRINT_RECHARGE = 4,
	-- 1.5 x — [ROBLOX] HYPOTHESIS: stamina drains this much faster during a burst
	TAC_SPRINT_DRAIN_MULT = 1.5,
	-- 0.3 s — [ROBLOX] HYPOTHESIS: two sprint presses within this window = tactical sprint (in Toggle / Auto mode a
	-- single press while already sprinting also triggers it)
	TAC_DOUBLE_TAP_WINDOW = 0.3,

	-- Slide -------------------------------------------------------------------------------
	-- 20 studs/s — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS
	SLIDE_MIN_ENTRY_SPEED = 20,
	-- 8 studs/s — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS: slide start speed = max(entry, SPRINT) + this
	SLIDE_START_BOOST = 8,
	-- 12 studs/s — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS
	SLIDE_EXIT_SPEED = 12,
	-- 25 studs/s^2 — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS (about 0.8 s flat slide)
	SLIDE_FRICTION = 25,
	-- 40 studs/s^2 x sin(slope) — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS (uphill brakes with the same term)
	SLIDE_DOWNHILL_ACCEL = 40,
	-- 40 studs/s — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS (any slope; also the guard's max speed)
	SLIDE_SPEED_CAP = 40,
	-- 32 studs/s — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS (horizontal speed kept on a slide-jump)
	SLIDE_JUMP_SPEED_CAP = 32,
	-- 0.5 s of stamina — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	SLIDE_STAMINA_COST = 0.5,
	-- 0.6 s — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS (counted from the START of a slide, so a timed slide-jump chain stays possible; spec leaves this open)
	SLIDE_COOLDOWN = 0.6,
	-- 0.25 s — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS (before the slide can be cancelled into sprint)
	SLIDE_MIN_TIME = 0.25,
	-- 1.2 s — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	SLIDE_MAX_TIME = 1.2,
	-- 0.25 s — [ROBLOX] HYPOTHESIS (owner bug fix 2026-12-02): a crouch up to this long after sprint ended still slides,
	-- even if speed already dropped below SLIDE_MIN_ENTRY_SPEED. Slides are otherwise allowed from any standing ground state
	-- whenever speed >= SLIDE_MIN_ENTRY_SPEED (not only from Sprint).
	SLIDE_SPRINT_GRACE = 0.25,
	-- 0.1 s — [ROBLOX] HYPOTHESIS (owner request 2026-12-02): crouch pressed during a slide after this long = slide cancel
	-- (stand up instantly into sprint / walk, keeping speed). Jump during a slide is the slide-jump.
	SLIDE_CANCEL_MIN_TIME = 0.1,

	-- Mantle -------------------------------------------------------------------------------
	-- 2 studs above feet — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS (R6 rig PROVISIONAL, D-005)
	MANTLE_MIN_HEIGHT = 2,
	-- 4.5 studs above feet — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS (R6 rig PROVISIONAL, D-005)
	MANTLE_MAX_HEIGHT = 4.5,
	-- 2.5 studs — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	MANTLE_REACH = 2.5,
	-- 0.3 s — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS
	MANTLE_TIME = 0.3,
	-- 14 studs/s — architecture/movement.md §9 — [ROBLOX] HYPOTHESIS
	MANTLE_EXIT_SPEED = 14,
	-- 4 studs — [ROBLOX] HYPOTHESIS (our addition, spec says only "clearance on top"): free height needed above the ledge
	MANTLE_CLEARANCE = 4,

	-- Sensors ---------------------------------------------------------------------------------
	-- 3.5 studs — [ROBLOX] HYPOTHESIS (our addition): headroom ray length when standing up from crouch
	HEADROOM_CHECK = 3.5,
	-- 8 studs — [ROBLOX] HYPOTHESIS (our addition): length of the per-frame downward ray (floor height and slope)
	GROUND_RAY_LENGTH = 8,

	-- Feel -------------------------------------------------------------------------------------
	-- 1 — architecture/movement.md §5 — [ROBLOX] HYPOTHESIS: global multiplier for a future "reduce motion" setting
	FEEL_SCALE = 1,
	-- 70 deg — architecture/movement.md §5 — [ROBLOX] Roblox default FieldOfView
	FOV_BASE = 70,
	-- 8 deg — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	FOV_SPRINT_KICK = 8,
	-- 12 deg — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	FOV_SLIDE_KICK = 12,
	-- 0.12 s — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS. UNUSED since 2026-12-02 (movement FOV is now the FOV_SPRING_*
	-- spring); kept so the spec value stays on record
	FOV_LERP_TAU = 0.12,
	-- 12 deg — [ROBLOX] HYPOTHESIS (owner request 2026-12-02): FOV kick during a tactical sprint burst
	FOV_TAC_SPRINT_KICK = 12,
	-- 4.5 Hz — [ROBLOX] HYPOTHESIS: natural frequency of the FOV spring (higher = snappier kick)
	FOV_SPRING_FREQ = 4.5,
	-- 0.75 — [ROBLOX] HYPOTHESIS: FOV spring damping ratio (< 1 gives a small overshoot "punch", 1 = no overshoot)
	FOV_SPRING_DAMPING = 0.75,
	-- 0.05 studs — architecture/movement.md §10 was 0.08; owner tuning 2026-12-02 ("subtle bob") — [ROBLOX] HYPOTHESIS
	BOB_AMP_Y = 0.05,
	-- 0.025 studs — architecture/movement.md §10 was 0.04; owner tuning 2026-12-02 — [ROBLOX] HYPOTHESIS
	BOB_AMP_X = 0.025,
	-- 5 studs per cycle — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	BOB_STRIDE = 5,
	-- 0.1 s — [ROBLOX] HYPOTHESIS (our addition): bob amplitude fade in/out so it never pops
	BOB_FADE_TAU = 0.1,
	-- 4 deg — architecture/movement.md §10 was 6; owner tuning 2026-12-02 ("slight tilt") — [ROBLOX] HYPOTHESIS
	SLIDE_TILT_DEG = 4,
	-- 0.1 s — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	TILT_TAU = 0.1,
	-- 0.01 studs per stud/s — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	LAND_DIP_PER_SPEED = 0.01,
	-- 0.5 studs — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	LAND_DIP_MAX = 0.5,
	-- 0.2 s — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	LAND_RECOVER_TIME = 0.2,
	-- 20 studs/s — [ROBLOX] HYPOTHESIS (our addition): landings slower than this cause no dip (a plain jump lands at 44)
	LAND_DIP_MIN_IMPACT = 20,
	-- 1.2 studs — [ROBLOX] HYPOTHESIS (our addition): camera lowering while crouched (the collision hull is not shrunk)
	CROUCH_CAMERA_DROP = 1.2,
	-- 1.8 studs — [ROBLOX] HYPOTHESIS (our addition): camera lowering while sliding
	SLIDE_CAMERA_DROP = 1.8,
	-- 0.08 s — [ROBLOX] HYPOTHESIS (our addition): smoothing for the camera lowering
	CAMERA_DROP_TAU = 0.08,
	-- 1.0 s of stamina — [ROBLOX] HYPOTHESIS (our addition): below this the low-stamina breath sound slot plays
	LOW_STAMINA_BREATH = 1.0,

	-- Sounds: empty SoundId = silent slot (architecture/movement.md §5; assets via content-pipeline registry) ----------
	-- footsteps and landing: Roblox's default character sounds already play them (empty here so they don't double)
	SOUND_FOOTSTEP_WALK = "",
	SOUND_FOOTSTEP_SPRINT = "",
	SOUND_FOOTSTEP_CROUCH = "",
	SOUND_SLIDE_START = "rbxassetid://9114658416", -- ProSoundEffects gravel slide
	SOUND_SLIDE_LOOP = "",
	SOUND_LAND = "rbxassetid://9118598279", -- D-133 ProSoundEffects dirt thud
	SOUND_MANTLE = "rbxassetid://9114702107", -- D-133 ProSoundEffects gear / cloth rustle
	SOUND_BREATH_LOW_STAMINA = "rbxassetid://9113586280", -- ProSoundEffects breath exhale

	-- Guard -----------------------------------------------------------------------------------------
	-- 10 Hz — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	GUARD_SAMPLE_HZ = 10,
	-- 1.25 x — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	GUARD_SPEED_TOLERANCE = 1.25,
	-- 4 studs — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	GUARD_LAG_SLACK = 4,
	-- 3 studs — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	GUARD_VERTICAL_SLACK = 3,
	-- 0.5 s — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	GUARD_MAX_PING_S = 0.5,
	-- 30 studs per sample — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	GUARD_TELEPORT_DIST = 30,
	-- 20 studs — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	GUARD_BUCKET_MAX = 20,
	-- 10 studs/s — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	GUARD_BUCKET_DRAIN = 10,
	-- 12 studs — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	GUARD_FLY_HEIGHT = 12,
	-- 2.5 s — architecture/movement.md §10 — [ROBLOX] HYPOTHESIS
	GUARD_FLY_TIME = 2.5,
	-- 1.5 studs — [ROBLOX] HYPOTHESIS (our addition): feet within this height of the ground ray count as grounded
	GUARD_GROUNDED_HEIGHT = 1.5,

	-- Input ------------------------------------------------------------------------------------------
	-- "Toggle" — owner request 2026-12-02 (was hold-only on keyboard, D-014) — [ROBLOX]: default sprint mode, one of
	-- "Hold" | "Toggle" | "Auto". The player changes it in Settings (MenuSettings.SPRINT_MODE_OPTIONS); gamepad / touch
	-- always toggle.
	SPRINT_MODE = "Toggle",
	-- architecture/movement.md §7. Names are Enum.KeyCode member names.
	BINDINGS = {
		SPRINT_KEYS = { "LeftShift" },
		SPRINT_GAMEPAD = { "ButtonL3" },
		CROUCH_KEYS = { "C", "LeftControl" },
		CROUCH_GAMEPAD = { "ButtonB" },
		JUMP_KEYS = { "Space" },
		JUMP_GAMEPAD = { "ButtonA" },
		MOBILE_SPRINT_TITLE = "Sprint",
		MOBILE_CROUCH_TITLE = "Crouch",
	},

	-- Debug (development only; keep false) -------------------------------------------------------------
	-- false — [ROBLOX] developer switch: on-screen state / speed / stamina readout (MovementController)
	DEBUG_MOVEMENT_HUD = false,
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

return deepFreeze(MovementConfig)
