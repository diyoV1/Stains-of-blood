--!strict
-- Unit tests for implementation/shared/GuideConfig.luau (gap step 21, next goal line).

local TestHarness = require("../TestHarness")
local Guide = require("../../implementation/shared/GuideConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = Guide.logic

	local function base(): any
		return {
			guns = 2,
			points = 0,
			powerKnown = true,
			powerOn = true,
			perks = 1,
			shieldParts = nil,
			shieldBuilt = false,
			hasShield = false,
			forged = true,
			round = 5,
		}
	end

	describe("GuideConfig.nextGoal", function()
		it("is empty outside a game", function()
			local s = base()
			s.round = 0
			expect(L.nextGoal(s)).toBe("")
		end)
		it("asks for a wall gun first", function()
			local s = base()
			s.guns = 1
			expect(L.nextGoal(s)).toBe("Next: earn 500 points for a wall gun")
			s.points = 600
			expect(L.nextGoal(s)).toBe("Next: buy a gun from a wall")
		end)
		it("then power, perks, shield, forge", function()
			local s = base()
			s.powerOn = false
			expect(L.nextGoal(s)).toBe("Next: find the power switch")
			s.powerOn = true
			s.perks = 0
			expect(L.nextGoal(s)).toBe("Next: drink a perk")
			s.perks = 1
			s.shieldParts = 2
			expect(L.nextGoal(s)).toBe("Next: find the Coffin Lid parts (2 / 3)")
			s.shieldBuilt = true
			expect(L.nextGoal(s)).toBe("Next: take the Coffin Lid from the bench")
			s.hasShield = true
			s.forged = false
			expect(L.nextGoal(s)).toBe("Next: forge your gun at the Blood Forge")
			s.forged = true
			expect(L.nextGoal(s)).toBe("Survive")
		end)
	end)
end
