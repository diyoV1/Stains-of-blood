--!strict
-- Unit tests for MapExtrasConfig (D-137).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local C = require("../../implementation/shared/MapExtrasConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = C.logic
	describe("MapExtrasConfig", function()
		it("turret: fires, rests, is ready again", function()
			expect((L.turretPhase(nil))).toBe("ready")
			expect((L.turretPhase(1))).toBe("active")
			expect((L.turretPhase(C.TURRET_TIME + 1))).toBe("cooldown")
			expect((L.turretPhase(C.TURRET_TIME + C.TURRET_COOLDOWN))).toBe("ready")
		end)
		it("turret damage keeps up with the round", function()
			expect(L.turretDamage(10)).toBe(C.TURRET_MIN)
			expect(L.turretDamage(10000)).toBe(1200)
		end)
		it("gates go to the two places farthest apart", function()
			local a, b = L.farthest({ { 0, 0, 0 }, { 5, 0, 0 }, { 50, 0, 1 } })
			expect(a).toBe(1)
			expect(b).toBe(3)
			expect((L.farthest({ { 0, 0, 0 } }))).toBe(nil)
		end)
	end)
end
