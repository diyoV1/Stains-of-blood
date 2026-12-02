--!strict
-- Unit tests for implementation/shared/RoundLogic.luau and RoundConfig (D-022; research/zombies/round-management.md).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local RoundConfig = require("../../implementation/shared/RoundConfig")
local RoundLogic = require("../../implementation/shared/RoundLogic")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("RoundLogic", function()
		it("a round is over only when nothing is left to spawn AND no zombie is alive", function()
			expect(RoundLogic.roundOver(0, 0)).toBeTruthy()
			expect(RoundLogic.roundOver(1, 0)).toBeFalsy()
			expect(RoundLogic.roundOver(0, 1)).toBeFalsy()
			expect(RoundLogic.roundOver(-1, 0)).toBeTruthy() -- budget can never go negative, but never blocks the end
		end)

		it("zombies left = budget left + alive, never negative", function()
			expect(RoundLogic.zombiesLeft(5, 3)).toBe(8)
			expect(RoundLogic.zombiesLeft(-2, 0)).toBe(0)
		end)

		it("all down: needs at least one counted player and none alive", function()
			expect(RoundLogic.allDown({})).toBeFalsy()
			expect(RoundLogic.allDown({ false })).toBeTruthy()
			expect(RoundLogic.allDown({ false, true })).toBeFalsy()
			expect(RoundLogic.allDown({ false, false })).toBeTruthy()
		end)

		it("budget players are clamped", function()
			expect(RoundLogic.budgetPlayers(0, 1, 4)).toBe(1)
			expect(RoundLogic.budgetPlayers(6, 1, 4)).toBe(4)
			expect(RoundLogic.budgetPlayers(3, 1, 4)).toBe(3)
		end)

		it("config: research timings and frozen", function()
			expect(RoundConfig.BETWEEN_ROUND_TIME).toBe(10)
			expect(RoundConfig.ROUND_END_POLL).toBe(1)
			expect(RoundConfig.STATE_FOLDER).toBe("GameState")
			expect(table.isfrozen(RoundConfig)).toBeTruthy()
		end)
	end)
end
