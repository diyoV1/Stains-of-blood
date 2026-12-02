--!strict
-- Unit tests for implementation/shared/HazardLogic.luau (D-029; Zone-7 plan §7.2 values).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local HazardConfig = require("../../implementation/shared/HazardConfig")
local HazardLogic = require("../../implementation/shared/HazardLogic")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local cfg = HazardConfig

	describe("HazardLogic", function()
		it("no damage during the entry grace, then one tick per TICK", function()
			local s = HazardLogic.new()
			expect((HazardLogic.step(s, "fire", 0, cfg))).toBe(0)
			expect((HazardLogic.step(s, "fire", 0.4, cfg))).toBe(0)
			expect((HazardLogic.step(s, "fire", 0.5, cfg))).toBe(0.08)
			expect((HazardLogic.step(s, "fire", 0.7, cfg))).toBe(0)
			expect((HazardLogic.step(s, "fire", 1.0, cfg))).toBe(0.08)
		end)

		it("fire stops on leaving, radiation lingers 1.5 s", function()
			local f = HazardLogic.new()
			HazardLogic.step(f, "fire", 0, cfg)
			HazardLogic.step(f, "fire", 0.5, cfg)
			local dmg, kind = HazardLogic.step(f, nil, 1.0, cfg)
			expect(dmg).toBe(0)
			expect(kind).toBeNil()

			local r = HazardLogic.new()
			HazardLogic.step(r, "radiation", 0, cfg)
			HazardLogic.step(r, "radiation", 0.5, cfg)
			local d1, k1 = HazardLogic.step(r, nil, 1.0, cfg)
			expect(d1).toBe(0.04)
			expect(k1).toBe("radiation")
			local d2, k2 = HazardLogic.step(r, nil, 2.1, cfg)
			expect(d2).toBe(0)
			expect(k2).toBeNil()
		end)

		it("damage never pushes health under the floor", function()
			expect(HazardLogic.clampDamage(100, 100, 0.08, 0.1)).toBe(8)
			expect(HazardLogic.clampDamage(12, 100, 0.08, 0.1)).toBe(2)
			expect(HazardLogic.clampDamage(10, 100, 0.08, 0.1)).toBe(0)
		end)
	end)
end
