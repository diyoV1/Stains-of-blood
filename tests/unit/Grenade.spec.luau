--!strict
-- Unit tests for implementation/shared/GrenadeConfig.luau (frag grenades, 2026-12-04).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local Grenade = require("../../implementation/shared/GrenadeConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local C, L = Grenade.config, Grenade.logic

	describe("Grenades", function()
		it("refills with the BO3 table (0 -> 2, 1 -> 3, 2+ -> 4)", function()
			expect(L.refill(0)).toBe(2)
			expect(L.refill(1)).toBe(3)
			expect(L.refill(2)).toBe(4)
			expect(L.refill(4)).toBe(4)
			expect(L.refill(-5)).toBe(2)
		end)
		it("cooking shortens the fuse and a full cook goes off in the hand", function()
			local f, hand = L.fuseAfterCook(0)
			expect(f).toBe(C.FUSE)
			expect(hand).toBe(false)
			f = L.fuseAfterCook(1)
			expect(f).toBe(C.FUSE - 1)
			f = L.fuseAfterCook(C.FUSE - 0.1)
			expect(f).toBe(C.COOK_MIN_FUSE)
			local _, inHand = L.fuseAfterCook(C.FUSE + 5)
			expect(inHand).toBe(true)
			expect((L.fuseAfterCook(0 / 0))).toBe(C.FUSE)
		end)
		it("starts with fewer than the max", function()
			expect(C.START_COUNT > 0 and C.START_COUNT <= C.MAX_COUNT).toBeTruthy()
		end)
		it("kills a round-1 crowd at the centre and grows with the round, capped", function()
			expect(L.centreDamage(1) >= 150).toBeTruthy()
			expect(L.centreDamage(10) > L.centreDamage(1)).toBeTruthy()
			expect(L.centreDamage(1000)).toBe(C.DAMAGE_MAX)
			expect(L.centreDamage(0)).toBe(L.centreDamage(1))
		end)
	end)
end
