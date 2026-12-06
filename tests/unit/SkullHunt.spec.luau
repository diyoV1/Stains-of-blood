--!strict
-- Unit tests for implementation/shared/SkullHuntConfig.luau (D-097 The Watching Skulls).

local TestHarness = require("../TestHarness")
local S = require("../../implementation/shared/SkullHuntConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = S.logic

	describe("SkullHuntConfig.breakSkull", function()
		it("counts each skull once and reports the last one", function()
			local broken = {}
			local n, last = L.breakSkull(broken, 2, 3)
			expect(n).toBe(1)
			expect(last).toBe(false)
			n, last = L.breakSkull(broken, 2, 3) -- the same skull again
			expect(n).toBe(1)
			expect(last).toBe(false)
			L.breakSkull(broken, 1, 3)
			n, last = L.breakSkull(broken, 3, 3)
			expect(n).toBe(3)
			expect(last).toBe(true)
		end)
		it("ignores bad indices", function()
			local broken = {}
			expect((L.breakSkull(broken, 0, 3))).toBe(0)
			expect((L.breakSkull(broken, 4, 3))).toBe(0)
			expect((L.breakSkull(broken, 1.5, 3))).toBe(0)
		end)
	end)
	describe("SkullHuntConfig.height", function()
		it("stays between the min and max", function()
			expect(L.height(0)).toBe(S.HEIGHT_MIN)
			expect(L.height(1)).toBe(S.HEIGHT_MAX)
			expect(L.height(5)).toBe(S.HEIGHT_MAX)
		end)
	end)
end
