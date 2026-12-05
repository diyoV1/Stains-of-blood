--!strict
-- Unit tests for implementation/shared/LootConfig.luau (drops, inventory limits, kevlar, 2026-12-04).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local LootConfig = require("../../implementation/shared/LootConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("LootConfig", function()
		it("drops rarely, and every item can drop", function()
			local seen: { [string]: number } = {}
			local none = 0
			for i = 0, 9999 do
				local id = LootConfig.rollDrop(i / 10000)
				if id then
					seen[id] = (seen[id] or 0) + 1
				else
					none += 1
				end
			end
			expect(seen.bandage ~= nil and seen.medkit ~= nil and seen.vest ~= nil).toBeTruthy()
			expect(none > 9000).toBeTruthy()
			expect(seen.bandage > seen.medkit and seen.medkit > seen.vest).toBeTruthy()
		end)
		it("kevlar soaks ARMOR_ABSORB of a hit until it runs out", function()
			local armor, through = LootConfig.absorb(100, 50)
			expect(armor).toBe(100 - 50 * LootConfig.ARMOR_ABSORB)
			expect(through).toBe(50 - 50 * LootConfig.ARMOR_ABSORB)
			armor, through = LootConfig.absorb(5, 50)
			expect(armor).toBe(0)
			expect(through).toBe(45)
			armor, through = LootConfig.absorb(0, 50)
			expect(armor).toBe(0)
			expect(through).toBe(50)
		end)
		it("respects stack limits and full armor", function()
			expect(LootConfig.canTake("bandage", 0, 0)).toBeTruthy()
			expect(LootConfig.canTake("bandage", LootConfig.ITEMS.bandage.max, 0)).toBe(false)
			expect(LootConfig.canTake("vest", 0, LootConfig.ARMOR_MAX)).toBe(false)
			expect(LootConfig.canTake("vest", 0, 10)).toBeTruthy()
			expect(LootConfig.canTake("rocket", 0, 0)).toBe(false)
		end)
		it("heals by the item amount, capped at max", function()
			expect(LootConfig.healed("bandage", 30, 100)).toBe(70)
			expect(LootConfig.healed("bandage", 90, 100)).toBe(100)
			expect(LootConfig.healed("medkit", 1, 200)).toBe(200)
		end)
	end)
end
