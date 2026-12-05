--!strict
-- Unit tests for implementation/shared/RitualConfig.luau (D-092 blood rite final boss).

local TestHarness = require("../TestHarness")
local R = require("../../implementation/shared/RitualConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = R.logic

	describe("RitualConfig.starPoints / starLines", function()
		it("five tips on the circle, the first at the top", function()
			local p = L.starPoints(10)
			expect(#p).toBe(5)
			expect(math.abs(p[1][1]) < 1e-9).toBe(true)
			expect(math.abs(p[1][2] + 10) < 1e-9).toBe(true)
			for _, q in p do
				expect(math.abs(math.sqrt(q[1] ^ 2 + q[2] ^ 2) - 10) < 1e-9).toBe(true)
			end
		end)
		it("each line skips one tip, every tip used twice", function()
			local uses = { 0, 0, 0, 0, 0 }
			for _, l in L.starLines() do
				local d = (l[2] - l[1]) % 5
				expect(d == 2 or d == 3).toBe(true)
				uses[l[1]] += 1
				uses[l[2]] += 1
			end
			for _, u in uses do
				expect(u).toBe(2)
			end
		end)
	end)
	describe("RitualConfig.phase", function()
		it("1 above 66 %, 2 above 33 %, then 3", function()
			expect(L.phase(1)).toBe(1)
			expect(L.phase(0.5)).toBe(2)
			expect(L.phase(0.2)).toBe(3)
		end)
	end)
	describe("RitualConfig.health", function()
		it("scales with players", function()
			expect(L.health(100, 1)).toBe(100 * R.HEALTH_MULT)
			expect(L.health(100, 2) > L.health(100, 1)).toBe(true)
		end)
	end)
	describe("RitualConfig.soulSlot", function()
		it("fills an inner ring of 8 before the next ring", function()
			local _, r8 = L.soulSlot(8)
			local _, r9 = L.soulSlot(9)
			expect(r8).toBe(1)
			expect(r9).toBe(2)
			local p = L.soulSlot(1)
			expect(math.abs(math.sqrt(p[1] ^ 2 + p[2] ^ 2) - 6) < 1e-9).toBe(true)
		end)
	end)
	describe("RitualConfig.nearSegment", function()
		it("inside the charge lane only", function()
			expect(L.nearSegment(5, 1, 0, 0, 10, 0, 5)).toBe(true)
			expect(L.nearSegment(5, 4, 0, 0, 10, 0, 5)).toBe(false)
			expect(L.nearSegment(14, 0, 0, 0, 10, 0, 5)).toBe(false)
		end)
	end)
end
