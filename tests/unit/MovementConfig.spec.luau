--!strict
-- Unit tests for implementation/shared/MovementConfig.luau: single source of player speeds, frozen, sound slots empty,
-- debug flag off, zombie speed derivation (architecture/movement.md section 8) consistent with Config.

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local Config = require("../../implementation/shared/Config")
local MovementConfig = require("../../implementation/shared/MovementConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("MovementConfig", function()
		it("Config player speeds match MovementConfig (single source)", function()
			expect(Config.PLAYER_WALK_SPEED).toBe(MovementConfig.WALK_SPEED)
			expect(Config.PLAYER_SPRINT_SPEED).toBe(MovementConfig.SPRINT_SPEED)
		end)

		it("zombie speeds derive from the player speeds by the D-014 ratios", function()
			expect(Config.ZOMBIE_WALK_SPEED).toBeCloseTo(Config.ZOMBIE_WALK_SPEED_RATIO * MovementConfig.WALK_SPEED)
			expect(Config.ZOMBIE_RUN_SPEED).toBeCloseTo(Config.ZOMBIE_RUN_SPEED_RATIO * MovementConfig.WALK_SPEED)
			expect(Config.ZOMBIE_SPRINT_SPEED).toBeCloseTo(
				Config.ZOMBIE_SPRINT_SPEED_RATIO * MovementConfig.SPRINT_SPEED
			)
		end)

		it("has the spec section 9/10 defaults", function()
			expect(MovementConfig.WALK_SPEED).toBe(16)
			expect(MovementConfig.SPRINT_SPEED).toBe(24)
			expect(MovementConfig.CROUCH_SPEED).toBe(8)
			expect(MovementConfig.SLIDE_SPEED_CAP).toBe(40)
			expect(MovementConfig.SLIDE_JUMP_SPEED_CAP).toBe(32)
			expect(MovementConfig.JUMP_HEIGHT).toBe(5)
			expect(MovementConfig.COYOTE_TIME).toBe(0.12)
			expect(MovementConfig.JUMP_BUFFER).toBe(0.15)
			expect(MovementConfig.STAMINA_MAX).toBe(6.4) -- owner tuning 2026-12-02 (+60 %)
			expect(MovementConfig.MANTLE_MIN_HEIGHT).toBe(2)
			expect(MovementConfig.MANTLE_MAX_HEIGHT).toBe(4.5)
			expect(MovementConfig.GUARD_SAMPLE_HZ).toBe(10)
		end)

		it("keeps debug off, sound slots empty or a Roblox id, Toggle sprint by default and Shift bound", function()
			expect(MovementConfig.DEBUG_MOVEMENT_HUD).toBe(false)
			expect(MovementConfig.SPRINT_MODE).toBe("Toggle")
			for key, value in MovementConfig :: any do
				if string.sub(key, 1, 6) == "SOUND_" then
					local ok = value == "" or string.sub(value, 1, 8) == "rbxasset"
					expect(ok).toBe(true)
				end
			end
			expect(MovementConfig.BINDINGS.SPRINT_KEYS[1]).toBe("LeftShift")
		end)

		it("tactical sprint stays under the guard's speed limit and above sprint", function()
			expect(MovementConfig.TAC_SPRINT_SPEED > MovementConfig.SPRINT_SPEED).toBeTruthy()
			expect(MovementConfig.TAC_SPRINT_SPEED <= MovementConfig.SLIDE_SPEED_CAP).toBeTruthy()
			expect(MovementConfig.SLIDE_SPRINT_GRACE).toBe(0.25)
			expect(MovementConfig.OVERSPEED_DECEL).toBe(40) -- sprint -> walk in 0.2 s
		end)

		it("is frozen", function()
			expect(table.isfrozen(MovementConfig)).toBeTruthy()
			expect(table.isfrozen(MovementConfig.BINDINGS)).toBeTruthy()
			expect(table.isfrozen(MovementConfig.BINDINGS.SPRINT_KEYS)).toBeTruthy()
		end)
	end)
end
