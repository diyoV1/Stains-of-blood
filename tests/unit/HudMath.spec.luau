--!strict
-- Unit tests for implementation/shared/HudMath.luau.

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local HudMath = require("../../implementation/shared/HudMath")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("HudMath.formatPoints", function()
		it("adds thousands separators", function()
			expect(HudMath.formatPoints(0)).toBe("0")
			expect(HudMath.formatPoints(999)).toBe("999")
			expect(HudMath.formatPoints(1000)).toBe("1,000")
			expect(HudMath.formatPoints(12345)).toBe("12,345")
			expect(HudMath.formatPoints(123456)).toBe("123,456")
			expect(HudMath.formatPoints(1234567)).toBe("1,234,567")
		end)

		it("floors fractions and clamps negatives, NaN, inf and non-numbers to safe values", function()
			expect(HudMath.formatPoints(1499.9)).toBe("1,499")
			expect(HudMath.formatPoints(-50)).toBe("0")
			expect(HudMath.formatPoints(0 / 0)).toBe("0")
			expect(HudMath.formatPoints(math.huge)).toBe("0")
			expect(HudMath.formatPoints(nil)).toBe("0")
			expect(HudMath.formatPoints("12")).toBe("0")
			expect(HudMath.formatPoints(1e12)).toBe("999,999,999")
		end)
	end)

	describe("HudMath.healthFraction", function()
		it("returns health / max clamped to 0..1", function()
			expect(HudMath.healthFraction(50, 100)).toBe(0.5)
			expect(HudMath.healthFraction(150, 100)).toBe(1)
			expect(HudMath.healthFraction(-5, 100)).toBe(0)
		end)

		it("is 0 for invalid input or non-positive max", function()
			expect(HudMath.healthFraction(50, 0)).toBe(0)
			expect(HudMath.healthFraction(50, -1)).toBe(0)
			expect(HudMath.healthFraction(nil, 100)).toBe(0)
			expect(HudMath.healthFraction(0 / 0, 100)).toBe(0)
		end)
	end)

	describe("HudMath.damageIntensity", function()
		it("is 0 without damage and scales up to 1", function()
			expect(HudMath.damageIntensity(0, 100, 0.25, 0.5)).toBe(0)
			expect(HudMath.damageIntensity(-3, 100, 0.25, 0.5)).toBe(0)
			expect(HudMath.damageIntensity(1, 100, 0.25, 0.5)).toBeCloseTo(0.265, 1e-6)
			expect(HudMath.damageIntensity(25, 100, 0.25, 0.5)).toBeCloseTo(0.625, 1e-6)
			expect(HudMath.damageIntensity(50, 100, 0.25, 0.5)).toBe(1)
			expect(HudMath.damageIntensity(500, 100, 0.25, 0.5)).toBe(1)
		end)

		it("is 0 for invalid input", function()
			expect(HudMath.damageIntensity(10, 0, 0.25, 0.5)).toBe(0)
			expect(HudMath.damageIntensity(nil, 100, 0.25, 0.5)).toBe(0)
		end)
	end)

	describe("HudMath.isLowAmmo", function()
		it("is true at or below the threshold", function()
			expect(HudMath.isLowAmmo(8, 30, 0.25)).toBeFalsy()
			expect(HudMath.isLowAmmo(7, 30, 0.25)).toBeTruthy()
			expect(HudMath.isLowAmmo(0, 30, 0.25)).toBeTruthy()
			expect(HudMath.isLowAmmo(30, 30, 0.25)).toBeFalsy()
		end)

		it("is false when the magazine size is unknown", function()
			expect(HudMath.isLowAmmo(0, nil, 0.25)).toBeFalsy()
			expect(HudMath.isLowAmmo(0, 0, 0.25)).toBeFalsy()
			expect(HudMath.isLowAmmo(nil, 30, 0.25)).toBeFalsy()
		end)
	end)

	describe("HudMath health trail", function()
		local cfg: HudMath.TrailConfig = { hold = 0.5, fillSpeed = 2, drainSpeed = 0.5 }

		it("approach never overshoots", function()
			expect(HudMath.approach(0, 1, 0.3)).toBeCloseTo(0.3, 1e-9)
			expect(HudMath.approach(0.9, 1, 0.3)).toBe(1)
			expect(HudMath.approach(1, 0.2, 0.3)).toBeCloseTo(0.7, 1e-9)
			expect(HudMath.approach(0.3, 0.2, 0.3)).toBe(0.2)
		end)

		it("keeps the trail while holding, then drains it to the fill", function()
			local s = HudMath.newTrail(1)
			s = HudMath.stepTrail(s, 0.5, 0.1, cfg) -- hit: fill falls at 2/s, trail stays
			expect(s.fill).toBeCloseTo(0.8, 1e-9)
			expect(s.trail).toBe(1)
			expect(s.hold).toBeCloseTo(0.4, 1e-9)
			for _ = 1, 3 do
				s = HudMath.stepTrail(s, 0.5, 0.1, cfg)
			end
			expect(s.fill).toBe(0.5)
			expect(s.trail).toBe(1)
			s = HudMath.stepTrail(s, 0.5, 0.1, cfg) -- hold reaches 0
			expect(s.hold).toBe(0)
			expect(s.trail).toBe(1)
			s = HudMath.stepTrail(s, 0.5, 0.2, cfg) -- drain 0.5/s * 0.2 = 0.1
			expect(s.trail).toBeCloseTo(0.9, 1e-9)
			for _ = 1, 50 do
				s = HudMath.stepTrail(s, 0.5, 0.2, cfg)
			end
			expect(s.trail).toBe(0.5)
		end)

		it("a new hit restarts the hold; healing snaps the trail to the fill", function()
			local s = HudMath.newTrail(1)
			for _ = 1, 30 do
				s = HudMath.stepTrail(s, 0.8, 0.1, cfg)
			end
			expect(s.trail).toBe(0.8)
			s = HudMath.stepTrail(s, 0.4, 0.1, cfg)
			expect(s.hold).toBeCloseTo(0.4, 1e-9) -- restarted at 0.5, then this step's dt is already counted
			s = HudMath.stepTrail(s, 1, 0.1, cfg)
			expect(s.trail).toBeGreaterThanOrEqual(s.fill)
			for _ = 1, 10 do
				s = HudMath.stepTrail(s, 1, 0.1, cfg)
			end
			expect(s.fill).toBe(1)
			expect(s.trail).toBe(1)
		end)

		it("trail is never below the fill", function()
			local s = HudMath.newTrail(0.5)
			for i = 1, 60 do
				s = HudMath.stepTrail(s, if i % 7 < 3 then 0.1 else 0.9, 0.05, cfg)
				expect(s.trail).toBeGreaterThanOrEqual(s.fill)
			end
		end)
	end)

	describe("HudMath minimap projection", function()
		it("fits a wide rectangle centred with padding", function()
			local fit = HudMath.fitBounds(0, 0, 100, 50, 0.1)
			expect(fit.scale).toBeCloseTo(0.008, 1e-9)
			expect(fit.offU).toBeCloseTo(0.1, 1e-9)
			expect(fit.offV).toBeCloseTo(0.1 + (0.8 - 0.4) / 2, 1e-9)
			local u, v = HudMath.project(fit, 0, 0, 100, 50)
			expect(u).toBeCloseTo(0.9, 1e-9)
			expect(v).toBeCloseTo(0.7, 1e-9)
		end)

		it("maps negative world coordinates and the centre", function()
			local fit = HudMath.fitBounds(-50, -50, 50, 50, 0.1)
			local u, v = HudMath.project(fit, -50, -50, 0, 0)
			expect(u).toBeCloseTo(0.5, 1e-9)
			expect(v).toBeCloseTo(0.5, 1e-9)
			u, v = HudMath.project(fit, -50, -50, -50, 50) -- south-west corner is bottom-left
			expect(u).toBeCloseTo(0.1, 1e-9)
			expect(v).toBeCloseTo(0.9, 1e-9)
			expect(HudMath.studsToMap(fit, 100)).toBeCloseTo(0.8, 1e-9)
		end)

		it("survives a degenerate (zero size) rectangle", function()
			local fit = HudMath.fitBounds(5, 5, 5, 5, 0.1)
			local u, v = HudMath.project(fit, 5, 5, 5, 5)
			expect(u == u and v == v).toBeTruthy()
			expect(HudMath.insideMap(u, v)).toBeTruthy()
		end)

		it("insideMap checks the unit square", function()
			expect(HudMath.insideMap(0.5, 0.5)).toBeTruthy()
			expect(HudMath.insideMap(-0.01, 0.5)).toBeFalsy()
			expect(HudMath.insideMap(0.5, 1.01)).toBeFalsy()
		end)

		it("heading: north 0, east 90, south 180, west -90", function()
			expect(HudMath.headingDegrees(0, -1)).toBeCloseTo(0, 1e-9)
			expect(HudMath.headingDegrees(1, 0)).toBeCloseTo(90, 1e-9)
			expect(math.abs(HudMath.headingDegrees(0, 1))).toBeCloseTo(180, 1e-9)
			expect(HudMath.headingDegrees(-1, 0)).toBeCloseTo(-90, 1e-9)
			expect(HudMath.headingDegrees(0, 0)).toBe(0)
		end)

		it("rectangle rotation follows the local +X axis", function()
			expect(HudMath.rectRotationDegrees(1, 0)).toBeCloseTo(0, 1e-9)
			expect(HudMath.rectRotationDegrees(0, 1)).toBeCloseTo(90, 1e-9)
			expect(HudMath.rectRotationDegrees(-1, 0)).toBeCloseTo(180, 1e-9)
			expect(HudMath.rectRotationDegrees(0, 0)).toBe(0)
		end)
	end)
end
