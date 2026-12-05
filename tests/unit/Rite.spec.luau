--!strict
-- Unit tests for implementation/shared/RiteConfig.luau (gap step 15, Forge rites).

local TestHarness = require("../TestHarness")
local Rite = require("../../implementation/shared/RiteConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = Rite.logic

	describe("RiteConfig (BO3 alternate ammo chances / cooldowns)", function()
		it("has the BO3 numbers", function()
			local ember = L.get("ember") :: any
			local storm = L.get("storm") :: any
			local gale = L.get("gale") :: any
			expect(ember.chance).toBe(0.15)
			expect(ember.cooldown).toBe(15)
			expect(storm.chance).toBe(0.2)
			expect(storm.globalCooldown).toBe(2)
			expect(gale.chance).toBe(0.25)
			expect(gale.cooldown).toBe(10)
			expect(Rite.REPACK_COST).toBe(2500)
		end)
		it("never re-rolls the same rite", function()
			for i = 0, 9 do
				expect(L.pickNew("storm", i / 10) ~= "storm").toBeTruthy()
			end
		end)
		it("respects chance and cooldowns", function()
			local storm = L.get("storm") :: any
			expect(L.triggers(storm, 0.1, 100, nil, nil)).toBe(true)
			expect(L.triggers(storm, 0.3, 100, nil, nil)).toBe(false)
			expect(L.triggers(storm, 0.1, 100, 97, nil)).toBe(false) -- own cooldown 5 s
			expect(L.triggers(storm, 0.1, 100, 90, 99)).toBe(false) -- global 2 s
			expect(L.triggers(storm, 0.1, 100, 90, 97)).toBe(true)
		end)
	end)
end
