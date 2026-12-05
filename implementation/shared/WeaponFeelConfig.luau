--!strict
-- WeaponFeelConfig: weapon switching, holding and kick feel shared by every gun (owner request 2026-12-02, decision D-019).
-- Per-gun numbers (stats, ADS time / FOV, hip offset, per-gun sway and bob, sprint pose, reload timelines) stay in WeaponConfig.
-- Pure data, no Roblox APIs, deeply frozen. Every value is [ROBLOX] HYPOTHESIS feel tuning, not BO3 research.
-- Units: studs, seconds, degrees, Hz. Poses use the WeaponAnim key channels (px/py/pz studs, rx/ry/rz degrees).

export type PoseKey = { t: number, px: number?, py: number?, pz: number?, rx: number?, ry: number?, rz: number? }

export type WeaponFeelConfig = {
	-- Loadout / input
	SLOT_COUNT: number,
	-- Switching (WeaponSwitch, client) - the gun drops on a spring, swaps at SWITCH_SWAP_AT, rises on a spring
	SWITCH_LOWER_FREQ: number,
	SWITCH_RAISE_FREQ: number,
	SWITCH_DAMPING: number,
	SWITCH_RAISE_DAMPING: number,
	SWITCH_ENTER_SIDE: number,
	SWITCH_ENTER_ROLL_DEG: number,
	SWITCH_CATCH_KICK_Z: number,
	SWITCH_CATCH_KICK_PITCH: number,
	SWITCH_SWAP_AT: number,
	SWITCH_READY_EPS: number,
	SWITCH_RAISE_TIME: number,
	SWITCH_DROP: number,
	SWITCH_SIDE: number,
	SWITCH_PITCH_DEG: number,
	SWITCH_ROLL_DEG: number,
	WHIP_IMPULSE: number,
	WHIP_SWAP_IMPULSE: number,
	WHIP_FREQ: number,
	WHIP_DAMPING: number,
	WHIP_ROLL_RATIO: number,
	WHIP_MAX_DEG: number,
	-- Switching (server, WeaponService)
	SWITCH_MIN_INTERVAL: number,
	SWITCH_FIRE_TOLERANCE: number,
	SWITCH_RESYNC_AFTER: number,
	-- Holding
	STRAFE_TILT_DEG: number,
	STRAFE_TILT_FREQ: number,
	STRAFE_TILT_DAMPING: number,
	STRAFE_TILT_ADS_MULT: number,
	BOB_FADE_TAU: number,
	BOB_SPEED_REF: number,
	BOB_MAX_MULT: number,
	VM_BOB_PHASE_MULT: number,
	VM_BOB_SPRINT_MULT: number,
	LAND_DIP_SCALE: number,
	SLIDE_ROLL_SCALE: number,
	POSE_LOWER_TIME: number,
	POSE_TAC_SPRINT: PoseKey,
	POSE_SLIDE: PoseKey,
	-- Recoil kick on the viewmodel (the camera recoil itself is per gun in WeaponConfig)
	KICK_BACK: number,
	KICK_BACK_MAX: number,
	KICK_PITCH_DEG: number,
	KICK_PITCH_MAX: number,
	KICK_FREQ: number,
	KICK_DAMPING: number,
	KICK_ADS_MULT: number,
}

local WeaponFeelConfig: WeaponFeelConfig = {
	-- 2 slots (primary / secondary) — owner request 2026-12-02 — [ROBLOX]
	SLOT_COUNT = 3, -- 2026-12-05: 2 normally, the 3rd only with the Spare Holster perk (Player attribute SlotLimit)

	-- 7 Hz — [ROBLOX] HYPOTHESIS: lower spring (D-051: was 5; snappier drop, "Warzone-fast" spam switching)
	SWITCH_LOWER_FREQ = 7,
	-- 4 Hz — [ROBLOX] HYPOTHESIS: raise spring
	SWITCH_RAISE_FREQ = 4,
	-- 1.0 — [ROBLOX] HYPOTHESIS: damping ratio of the lower spring (1 = no bounce)
	SWITCH_DAMPING = 1.0,
	-- 0.55 — [ROBLOX] HYPOTHESIS (D-051): raise spring damping; < 1 so the new gun overshoots a little and "lands" in the hands
	SWITCH_RAISE_DAMPING = 0.55,
	-- -0.45 studs — [ROBLOX] HYPOTHESIS (D-051): the new gun rises from this side (old gun leaves to +SWITCH_SIDE)
	SWITCH_ENTER_SIDE = -0.45,
	-- -30 deg — [ROBLOX] HYPOTHESIS (D-051): counter-roll of the incoming gun (it rolls into place the other way)
	SWITCH_ENTER_ROLL_DEG = -30,
	-- 0.12 studs — [ROBLOX] HYPOTHESIS (D-051): backward "catch" kick when the new gun appears (weight in the hands)
	SWITCH_CATCH_KICK_Z = 0.12,
	-- -4 deg — [ROBLOX] HYPOTHESIS (D-051): muzzle dip on the catch (springs back up with the kick spring)
	SWITCH_CATCH_KICK_PITCH = -4,
	-- 0.5 — [ROBLOX] HYPOTHESIS: lowered fraction at which the model swaps to the other gun (D-051: was 0.6)
	SWITCH_SWAP_AT = 0.5,
	-- 0.08 — [ROBLOX] HYPOTHESIS: lowered fraction below which the gun counts as up
	SWITCH_READY_EPS = 0.08,
	-- 0.25 s — [ROBLOX] HYPOTHESIS: time from the swap until the new gun may fire (client and server)
	SWITCH_RAISE_TIME = 0.25,
	-- 1.1 studs — [ROBLOX] HYPOTHESIS: how far the gun drops when fully lowered
	SWITCH_DROP = 1.1,
	-- 0.25 studs — [ROBLOX] HYPOTHESIS: sideways drift when lowered
	SWITCH_SIDE = 0.25,
	-- 40 deg — [ROBLOX] HYPOTHESIS: nose-down pitch when lowered
	SWITCH_PITCH_DEG = 40,
	-- 25 deg — [ROBLOX] HYPOTHESIS: roll when lowered
	SWITCH_ROLL_DEG = 25,
	-- 900 deg/s — [ROBLOX] HYPOTHESIS: whip (yaw) velocity kick when a switch interrupts another one (the "flick")
	WHIP_IMPULSE = 900,
	-- 250 deg/s — [ROBLOX] HYPOTHESIS: smaller whip kick on a normal swap
	WHIP_SWAP_IMPULSE = 250,
	-- 7 Hz — [ROBLOX] HYPOTHESIS: whip spring frequency
	WHIP_FREQ = 7,
	-- 0.45 — [ROBLOX] HYPOTHESIS: whip spring damping (< 1 = snaps past and back)
	WHIP_DAMPING = 0.45,
	-- 0.6 — [ROBLOX] HYPOTHESIS: roll added per degree of whip yaw
	WHIP_ROLL_RATIO = 0.6,
	-- 35 deg — [ROBLOX] HYPOTHESIS: clamp on the whip angle
	WHIP_MAX_DEG = 35,

	-- 0.03 s — [ROBLOX] HYPOTHESIS: server minimum time between accepted SwitchWeapon requests (faster ones are rejected; the
	-- client re-sends after SWITCH_RESYNC_AFTER if the server's WeaponSlot disagrees)
	SWITCH_MIN_INTERVAL = 0.03,
	-- 0.1 s — [ROBLOX] HYPOTHESIS: server accepts a shot this early before SWITCH_RAISE_TIME has passed (packet jitter)
	SWITCH_FIRE_TOLERANCE = 0.1,
	-- 0.5 s — [ROBLOX] HYPOTHESIS: client re-sends its slot when the server's WeaponSlot still disagrees after this long
	SWITCH_RESYNC_AFTER = 0.5,

	-- 4 deg — [ROBLOX] HYPOTHESIS: viewmodel roll at full strafe input
	STRAFE_TILT_DEG = 4,
	-- 5 Hz — [ROBLOX] HYPOTHESIS
	STRAFE_TILT_FREQ = 5,
	-- 0.8 — [ROBLOX] HYPOTHESIS
	STRAFE_TILT_DAMPING = 0.8,
	-- 0.25 x — [ROBLOX] HYPOTHESIS: strafe tilt kept in ADS
	STRAFE_TILT_ADS_MULT = 0.25,
	-- 0.1 s — [ROBLOX] HYPOTHESIS: bob amplitude fade
	BOB_FADE_TAU = 0.1,
	-- 24 studs/s — [ROBLOX] HYPOTHESIS: speed that gives bob amplitude 1 (= sprint speed)
	BOB_SPEED_REF = 24,
	-- 1.3 x — [ROBLOX] HYPOTHESIS: bob amplitude cap (tactical sprint / momentum bob a bit harder)
	BOB_MAX_MULT = 1.3,
	-- 0.55 x — owner feedback 2026-12-04 ("the gun bounces like a dwarf running"): the gun bobs at 55 % of the footstep
	-- rate (sprint: ~2.6 Hz sideways / ~5.3 Hz vertical instead of ~4.8 / ~9.6). Camera bob unchanged. [ROBLOX] HYPOTHESIS
	VM_BOB_PHASE_MULT = 0.55,
	-- 0.55 x — owner feedback 2026-12-04: smaller gun bob while sprinting (walk / crouch unchanged). [ROBLOX] HYPOTHESIS
	VM_BOB_SPRINT_MULT = 0.55,
	-- 0.8 x — [ROBLOX] HYPOTHESIS: landing dip passed from the camera to the gun
	LAND_DIP_SCALE = 0.8,
	-- 0.6 x — [ROBLOX] HYPOTHESIS: share of the camera slide tilt added to the gun
	SLIDE_ROLL_SCALE = 0.6,
	-- 0.2 s — [ROBLOX] HYPOTHESIS: blend time into / out of the sprint, tactical sprint and slide poses
	POSE_LOWER_TIME = 0.2,
	-- tactical sprint: gun swung further across the body — [ROBLOX] HYPOTHESIS
	POSE_TAC_SPRINT = { t = 0, px = 0.05, py = -0.45, pz = 0.1, rx = -28, ry = 55, rz = 18 },
	-- slide: gun tucked in, rolled inward — [ROBLOX] HYPOTHESIS
	POSE_SLIDE = { t = 0, px = -0.2, py = -0.2, pz = 0.25, rx = 6, ry = 12, rz = -32 },

	-- 0.07 studs per shot — [ROBLOX] HYPOTHESIS: backward kick
	KICK_BACK = 0.07,
	-- 0.16 studs — [ROBLOX] HYPOTHESIS
	KICK_BACK_MAX = 0.16,
	-- 1.1 deg per shot — [ROBLOX] HYPOTHESIS: muzzle-up kick
	KICK_PITCH_DEG = 1.1,
	-- 3 deg — [ROBLOX] HYPOTHESIS
	KICK_PITCH_MAX = 3,
	-- 14 Hz — [ROBLOX] HYPOTHESIS: kick recovery spring
	KICK_FREQ = 14,
	-- 0.55 — [ROBLOX] HYPOTHESIS
	KICK_DAMPING = 0.55,
	-- 0.6 x — [ROBLOX] HYPOTHESIS: kick kept in ADS
	KICK_ADS_MULT = 0.6,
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

return deepFreeze(WeaponFeelConfig)
