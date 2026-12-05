--!strict
-- Unit tests for implementation/shared/MineConfig.luau (D-091 Grave Charge).

local TestHarness = require("../TestHarness")
local Mine = require("../../implementation/shared/MineConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = Mine.logic

	describe("MineConfig.damage", function()
		it("is round x 100..200", function()
			expect(L.damage(1, 0)).toBe(100)
			expect(L.damage(1, 0.9999)).toBe(200)
			expect(L.damage(10, 0)).toBe(1000)
		end)
	end)
	describe("MineConfig.triggers", function()
		it("fires for a zombie in front, inside the reach", function()
			expect(L.triggers(0, 3, 0, 1)).toBe(true)
		end)
		it("ignores zombies behind, beside or too far", function()
			expect(L.triggers(0, -3, 0, 1)).toBe(false)
			expect(L.triggers(3, 0, 0, 1)).toBe(false)
			expect(L.triggers(0, 9, 0, 1)).toBe(false)
		end)
		it("fires for a zombie standing on it", function()
			expect(L.triggers(0.2, -0.3, 0, 1)).toBe(true)
		end)
	end)
	describe("MineConfig.refill", function()
		it("tops up to HOLD only for buyers", function()
			expect(L.refill(nil)).toBe(nil)
			expect(L.refill(0)).toBe(Mine.HOLD)
			expect(L.refill(5)).toBe(5)
		end)
	end)
end
