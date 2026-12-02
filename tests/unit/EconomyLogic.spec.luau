--!strict
-- Unit tests for implementation/shared/EconomyLogic.luau and EconomyConfig (D-023; research/economy/points-economy.md,
-- parity with tests/reference-model/bo3_formulas.py).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local EconomyConfig = require("../../implementation/shared/EconomyConfig")
local EconomyLogic = require("../../implementation/shared/EconomyLogic")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local logic = EconomyLogic.new(EconomyConfig)

	describe("EconomyLogic", function()
		it("config matches the researched values", function()
			expect(EconomyConfig.START_POINTS).toBe(500)
			expect(EconomyConfig.HIT_POINTS).toBe(10)
			expect(EconomyConfig.KILL_BASE).toBe(50)
			expect(EconomyConfig.KILL_BONUS.head).toBe(50)
			expect(EconomyConfig.KILL_BONUS.neck).toBe(20)
			expect(EconomyConfig.KILL_BONUS.torso_upper).toBe(10)
			expect(EconomyConfig.KILL_BONUS_MELEE).toBe(80)
			expect(EconomyConfig.DOWN_PENALTY).toBe(0.05)
		end)

		it("round_up_score truncates first, then rounds up to 10", function()
			expect(logic.roundUpScore(10.9, 10)).toBe(10)
			expect(logic.roundUpScore(12, 10)).toBe(20)
			expect(logic.roundUpScore(20, 10)).toBe(20)
			expect(logic.roundUpScore(0, 10)).toBe(0)
			expect(logic.roundUpScore(1, 10)).toBe(10)
		end)

		it("hit pays 10 (20 with double points)", function()
			expect(logic.hitPoints()).toBe(10)
			expect(logic.hitPoints(2)).toBe(20)
		end)

		it("kill pays base + location bonus, melee replaces location", function()
			expect(logic.killPoints("other")).toBe(50)
			expect(logic.killPoints(nil)).toBe(50)
			expect(logic.killPoints("torso_upper")).toBe(60)
			expect(logic.killPoints("neck")).toBe(70)
			expect(logic.killPoints("head")).toBe(100)
			expect(logic.killPoints("head", true)).toBe(130)
			expect(logic.killPoints("head", false, 2)).toBe(200)
		end)

		it("down penalty is 5% rounded up to 10", function()
			expect(logic.downPenalty(1000)).toBe(50)
			expect(logic.downPenalty(1234)).toBe(70) -- int(61.7)=61 -> 70
			expect(logic.downPenalty(0)).toBe(0)
		end)

		it("canAfford rejects bad costs and short balances", function()
			expect(logic.canAfford(750, 750)).toBeTruthy()
			expect(logic.canAfford(740, 750)).toBeFalsy()
			expect(logic.canAfford(500, -10)).toBeFalsy()
			expect(logic.canAfford(500, 0 / 0)).toBeFalsy()
		end)
	end)
end
