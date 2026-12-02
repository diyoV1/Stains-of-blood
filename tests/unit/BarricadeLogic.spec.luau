--!strict
-- Unit tests for implementation/shared/BarricadeLogic.luau, BarricadeConfig and the window entry stages (D-026;
-- research/zombies/barricades.md).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local BarricadeConfig = require("../../implementation/shared/BarricadeConfig")
local BarricadeLogic = require("../../implementation/shared/BarricadeLogic")
local ZombieAILogic = require("../../implementation/shared/ZombieAILogic")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local cfg = BarricadeConfig

	describe("BarricadeLogic", function()
		it("researched values", function()
			expect(cfg.REPAIR_REWARD).toBe(10)
			expect(cfg.REPAIR_INTERVAL).toBe(1)
			expect(cfg.CAP_PER_ROUND).toBe(50)
			expect(cfg.CAP_MAX).toBe(500)
		end)

		it("counts and picks boards", function()
			local boards = { true, false, true, false }
			expect(BarricadeLogic.closedCount(boards)).toBe(2)
			expect(BarricadeLogic.pickBoard(boards, true, function()
				return 2
			end)).toBe(3)
			expect(BarricadeLogic.pickBoard(boards, false, function()
				return 1
			end)).toBe(2)
			expect(BarricadeLogic.pickBoard({ true, true }, false, function()
				return 1
			end)).toBeNil()
		end)

		it("repair cap = min(50 x round, 500)", function()
			expect(BarricadeLogic.repairCap(1, 50, 500)).toBe(50)
			expect(BarricadeLogic.repairCap(2, 50, 500)).toBe(100)
			expect(BarricadeLogic.repairCap(10, 50, 500)).toBe(500)
			expect(BarricadeLogic.repairCap(25, 50, 500)).toBe(500)
		end)

		it("round 1 pays 4 boards (40), round 10+ pays 49 (490): total first, then strictly below the cap", function()
			local function paidBoards(round: number): number
				local cap = BarricadeLogic.repairCap(round, 50, 500)
				local total, paid = 0, 0
				for _ = 1, 100 do
					local pay
					pay, total = BarricadeLogic.repairReward(total, 10, cap)
					if pay then
						paid += 1
					end
				end
				return paid
			end
			expect(paidBoards(1)).toBe(4)
			expect(paidBoards(2)).toBe(9)
			expect(paidBoards(10)).toBe(49)
		end)

		it("window entry: tear while boards remain, then climb through", function()
			expect(ZombieAILogic.advanceEntry("approach", 1, 2.5, 6)).toBe("tear")
			expect(ZombieAILogic.advanceEntry("approach", 1, 2.5, 0)).toBe("through")
			expect(ZombieAILogic.advanceEntry("tear", 1, 2.5, 3)).toBe("tear")
			expect(ZombieAILogic.advanceEntry("tear", 1, 2.5, 0)).toBe("through")
			expect(ZombieAILogic.advanceEntry("approach", 1, 2.5)).toBe("through") -- no BarricadeService: old behaviour
		end)
	end)
end
