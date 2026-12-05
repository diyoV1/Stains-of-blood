--!strict
-- Unit tests for implementation/shared/AimAssistConfig.luau (controller / touch aim assist, 2026-12-05).

local TestHarness = require("../TestHarness")
local AimAssist = require("../../implementation/shared/AimAssistConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = AimAssist.logic

	describe("AimAssistConfig.pick", function()
		it("picks the zombie nearest the crosshair inside the cone", function()
			expect(L.pick({ { angle = 6, distance = 20 }, { angle = 2, distance = 60 } }, 8, 150)).toBe(2)
		end)
		it("ignores zombies outside the cone or too far", function()
			expect(L.pick({ { angle = 12, distance = 20 }, { angle = 1, distance = 400 } }, 8, 150)).toBe(nil)
		end)
	end)
	describe("AimAssistConfig.snapStep", function()
		it("spreads the turn over the snap time and ends on the last frame", function()
			expect(math.abs(L.snapStep(0, 0.05, 0.15) - 1 / 3) < 1e-9).toBe(true)
			expect(L.snapStep(0.12, 0.05, 0.15)).toBe(1)
		end)
	end)
	describe("AimAssistConfig.eligible", function()
		it("only for gamepad and touch with the setting on", function()
			expect(L.eligible("Gamepad", "On")).toBe(true)
			expect(L.eligible("Touch", "On")).toBe(true)
			expect(L.eligible("Mouse", "On")).toBe(false)
			expect(L.eligible("Gamepad", "Off")).toBe(false)
		end)
	end)
end
