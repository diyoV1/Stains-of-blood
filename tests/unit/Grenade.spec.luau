--!strict
-- Unit tests for implementation/shared/GrenadeConfig.luau (frag grenades, 2026-12-04).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local Grenade = require("../../implementation/shared/GrenadeConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local C, L = Grenade.config, Grenade.logic

	describe("Grenades", function()
		it("refills by REFILL_PER_ROUND up to MAX_COUNT", function()
			expect(L.refill(0)).toBe(C.REFILL_PER_ROUND)
			expect(L.refill(C.MAX_COUNT)).toBe(C.MAX_COUNT)
			expect(L.refill(C.MAX_COUNT - 1)).toBe(C.MAX_COUNT)
			expect(L.refill(-5)).toBe(C.REFILL_PER_ROUND)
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
