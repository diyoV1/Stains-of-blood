--!strict
-- Unit tests for implementation/shared/FxSettings.luau (run items 5 + 8: Blood & effects, content-rating guard).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local FxSettings = require("../../implementation/shared/FxSettings")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("FxSettings", function()
		it("defaults to Reduced blood and the Moderate label without heavy blood", function()
			expect(FxSettings.DEFAULT_BLOOD).toBe("Reduced")
			expect(FxSettings.TARGET_LABEL).toBe("Moderate")
			expect(FxSettings.HEAVY_BLOOD_ALLOWED).toBe(false)
			expect(FxSettings.normalizeBlood("gore")).toBe("Reduced")
		end)

		it("Off removes all blood; Full never enables pools under the Moderate label", function()
			FxSettings.set("Off", 1)
			expect(FxSettings.bloodScale()).toBe(0)
			expect(FxSettings.particles(10, true)).toBe(0)
			expect(FxSettings.bloodDecalCap()).toBe(0)
			FxSettings.set("Full", 1)
			expect(FxSettings.bloodPools()).toBe(false)
			expect(FxSettings.bloodDecalCap()).toBe(16)
		end)

		it("hard-caps particles and scales decals with density", function()
			FxSettings.set("Full", 1)
			expect(FxSettings.particles(500, true)).toBe(FxSettings.MAX_PARTICLES_PER_BURST)
			expect(FxSettings.decalCap(40)).toBe(40)
			FxSettings.set("Full", 0.35)
			expect(FxSettings.decalCap(40)).toBe(14)
			expect(FxSettings.particles(10, false)).toBe(4)
			FxSettings.set("Reduced", 1, false)
			expect(FxSettings.hitStop()).toBe(false)
			FxSettings.set("Reduced", 1, true)
		end)
	end)
end
