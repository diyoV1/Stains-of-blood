--!strict
-- Unit tests for implementation/shared/SpecialistConfig.luau (gap step 17, Wrath meter).

local TestHarness = require("../TestHarness")
local Specialist = require("../../implementation/shared/SpecialistConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = Specialist.logic

	describe("SpecialistConfig (BO3 hero power: +2 per kill, 0..100)", function()
		it("fills in 50 kills", function()
			local p = 0
			for _ = 1, 49 do
				p = L.afterKill(p, false)
			end
			expect(L.ready(p)).toBe(false)
			p = L.afterKill(p, false)
			expect(L.ready(p)).toBe(true)
			expect(L.afterKill(p, false)).toBe(100)
		end)
		it("does not charge while wielding", function()
			expect(L.afterKill(40, true)).toBe(40)
		end)
		it("drains over the wield time", function()
			expect(L.draining(Specialist.config.WIELD_TIME)).toBe(100)
			expect(L.draining(0)).toBe(0)
			expect(L.draining(Specialist.config.WIELD_TIME / 2)).toBe(50)
		end)
	end)
end
