--!strict
-- Lune unit tests for src/shared/ChaseLogic.luau (QA-01, tests/reports/npc-benchmark-qa.md):
-- a path that ran out is an "exhausted" tick, not a "no-path" tick (spec §6 "No-path ticks %", T4).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../../../tests/TestHarness")
local ChaseLogic = require("../src/shared/ChaseLogic")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("ChaseLogic.steerMode (QA-01)", function()
		it("no path yet -> noPath (the only case counted toward T4)", function()
			expect(ChaseLogic.steerMode(false, 1, 0)).toBe("noPath")
			expect(ChaseLogic.steerMode(false, 1, 5)).toBe("noPath")
		end)

		it("unreached waypoint -> follow", function()
			expect(ChaseLogic.steerMode(true, 1, 5)).toBe("follow")
			expect(ChaseLogic.steerMode(true, 5, 5)).toBe("follow")
		end)

		it("path ran out -> exhausted, not noPath", function()
			expect(ChaseLogic.steerMode(true, 6, 5)).toBe("exhausted")
			expect(ChaseLogic.steerMode(true, 1, 0)).toBe("exhausted")
		end)
	end)
end
