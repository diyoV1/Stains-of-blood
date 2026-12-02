--!strict
-- PeekConfig (D-042): shoulder peek / lean. Owner request 2026-12-03 (Q = left, E = right).
-- Q is used for left because A is already strafe-left. Client camera only: shots already start at the camera, so a
-- peek moves where you shoot from (the server's origin check allows WeaponConfig.ORIGIN_MAX_OFFSET = 4 studs, more
-- than OFFSET). [ROBLOX] HYPOTHESIS feel values. Pure data, frozen.

local PeekConfig = table.freeze({
	KEY_LEFT = "Q", -- Enum.KeyCode name
	KEY_RIGHT = "E", -- Enum.KeyCode name
	GAMEPAD_LEFT = "DPadLeft",
	GAMEPAD_RIGHT = "DPadRight",
	-- "hold" = lean while the key is held; "toggle" = press once to lean, again (or the other key) to switch / stop
	MODE = "hold",
	OFFSET = 1.4, -- studs the camera slides sideways at full lean
	ROLL_DEG = 11, -- camera roll at full lean
	SPEED = 9, -- 1/s: how fast the lean comes in and goes out (exponential)
	WALL_GAP = 0.6, -- studs kept between the camera and a wall on the lean side
	-- movement states that cancel the lean
	BLOCKED_STATES = table.freeze({ Sprint = true, Slide = true, Air = true, Mantle = true, Locked = true }),
})

return PeekConfig
