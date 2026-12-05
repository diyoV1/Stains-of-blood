--!strict
-- PeekConfig (D-042): shoulder peek / lean. Owner request 2026-12-03 (Q = left, E = right).
-- Q is used for left because A is already strafe-left. Client camera only: shots already start at the camera, so a
-- peek moves where you shoot from (the server's origin check allows WeaponConfig.ORIGIN_MAX_OFFSET = 4 studs, more
-- than OFFSET). [ROBLOX] HYPOTHESIS feel values. Pure data, frozen.

local PeekConfig = table.freeze({
	KEY_LEFT = "Q", -- Enum.KeyCode name
	KEY_RIGHT = "E", -- Enum.KeyCode name
	-- gap step 25 (2026-12-05): no gamepad peek — the D-pad is full (Wrath, adrenaline, hexball, flashlight); "" = none
	GAMEPAD_LEFT = "",
	GAMEPAD_RIGHT = "",
	-- "hold" = lean while the key is held; "toggle" = press once to lean, again (or the other key) to switch / stop.
	-- Default only: the Settings "PEEK Q / E" option (MenuSettings.peekMode, D-049) decides at run time.
	MODE = "hold",
	OFFSET = 1.4, -- studs the camera slides sideways at full lean
	ROLL_DEG = 11, -- camera roll at full lean
	SPEED = 9, -- 1/s: how fast the lean comes in and goes out (exponential)
	WALL_GAP = 0.6, -- studs kept between the camera and a wall on the lean side
	-- movement states that cancel the lean
	BLOCKED_STATES = table.freeze({ Sprint = true, Slide = true, Air = true, Mantle = true, Locked = true }),
	-- D-048: other players see the lean as a body tilt. [ROBLOX] HYPOTHESIS feel / network values.
	SEND_STEPS = 10, -- lean is sent as a whole number -10..10
	SEND_INTERVAL = 0.1, -- s: the client sends at most this often, and only on change
	SERVER_MIN_INTERVAL = 0.05, -- s: faster messages are dropped by the server
	BODY_LEAN_DEG = 16, -- waist roll at full lean (third person)
	HEAD_COUNTER = 0.5, -- the neck rolls back this share so the head stays nearer level
	BODY_SPEED = 10, -- 1/s smoothing on the watching clients
	LEAN_ATTRIBUTE = "Lean", -- character attribute written by the server (-1..1)
	REMOTE_NAME = "LeanIntent", -- UnreliableRemoteEvent in ReplicatedStorage.LeanRemotes (created by LeanService)
	REMOTES_FOLDER = "LeanRemotes",
	-- D-049: walking speed at full lean (you move slower while peeking; a client-side slowdown only, so the server
	-- movement check, which allows the full speed, is unaffected). [ROBLOX] HYPOTHESIS feel value.
	LEAN_SPEED_MULT = 0.8,
	-- D-049: on-screen lean buttons on touch screens (pixels from the bottom-right corner, like the other action buttons)
	TOUCH_LEFT_POSITION = { -410, -230 },
	TOUCH_RIGHT_POSITION = { -330, -230 },
	TOUCH_SIZE = 64,
})

return PeekConfig
