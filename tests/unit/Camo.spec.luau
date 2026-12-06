--!strict
-- Unit tests for implementation/shared/CamoConfig.luau (D-100 weapon camos).

local TestHarness = require("../TestHarness")
local C = require("../../implementation/shared/CamoConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = C.logic

	describe("CamoConfig", function()
		it("tiers unlock in order at their kill counts", function()
			expect(L.tier(0)).toBe(0)
			expect(L.tier(C.TIERS[1].kills - 1)).toBe(0)
			expect(L.tier(C.TIERS[1].kills)).toBe(1)
			expect(L.tier(C.TIERS[#C.TIERS].kills)).toBe(#C.TIERS)
			expect(L.tier(1e8)).toBe(#C.TIERS)
			for i = 2, #C.TIERS do
				expect(C.TIERS[i].kills > C.TIERS[i - 1].kills).toBe(true)
			end
		end)
		it("forged twins count for the base gun", function()
			expect(L.baseId("bastion_ar_forged")).toBe("bastion_ar")
			expect(L.baseId("bastion_ar")).toBe("bastion_ar")
			expect(L.baseId("_forged")).toBe("_forged")
		end)
		it("sanitize keeps only clean counts", function()
			local s = L.sanitize({ a = 5.7, b = -1, c = "x", [3] = 4 })
			expect(s.a).toBe(5)
			expect(s.b).toBe(nil)
			expect(s.c).toBe(nil)
			expect(L.sanitize(nil).a).toBe(nil)
		end)
	end)
end
