--!strict
-- Unit tests for implementation/shared/LureConfig.luau (gap step 8, Wailing Doll).

local TestHarness = require("../TestHarness")
local Lure = require("../../implementation/shared/LureConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = Lure.logic
	local C = Lure.config

	describe("LureConfig.pick", function()
		it("returns nil with no lures", function()
			expect(L.pick(0, 0, 0, {}, 100)).toBe(nil)
		end)
		it("ignores lures outside the radius", function()
			expect(L.pick(0, 0, 0, { { x = 101, y = 0, z = 0 } }, 100)).toBe(nil)
		end)
		it("takes a lure on the radius edge", function()
			expect(L.pick(0, 0, 0, { { x = 100, y = 0, z = 0 } }, 100)).toBe(1)
		end)
		it("picks the nearest of several", function()
			local lures = { { x = 50, y = 0, z = 0 }, { x = 0, y = 0, z = -20 }, { x = 0, y = 90, z = 0 } }
			expect(L.pick(0, 0, 0, lures, 100)).toBe(2)
		end)
	end)

	describe("LureConfig.afterPickup", function()
		it("refills to the box count", function()
			expect(L.afterPickup(0)).toBe(C.COUNT_FROM_BOX)
			expect(L.afterPickup(1)).toBe(C.COUNT_FROM_BOX)
		end)
		it("never goes above the max", function()
			expect(L.afterPickup(99)).toBe(C.MAX_COUNT)
		end)
	end)

	describe("LureConfig.settled", function()
		it("lands when slow", function()
			expect(L.settled(C.SETTLE_SPEED, 0.1)).toBe(true)
			expect(L.settled(C.SETTLE_SPEED + 5, 0.1)).toBe(false)
		end)
		it("lands after the max settle time", function()
			expect(L.settled(50, C.MAX_SETTLE_TIME)).toBe(true)
		end)
	end)
end
