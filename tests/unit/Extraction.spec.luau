--!strict
-- Unit tests for implementation/shared/ExtractionConfig.luau (D-124 rescue / extraction ending).

local TestHarness = require("../TestHarness")
local Ex = require("../../implementation/shared/ExtractionConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local C, L = Ex.config, Ex.logic

	describe("ExtractionConfig", function()
		it("the radio unlocks at FROM_ROUND and rests a round after an empty rescue", function()
			expect(L.idleState(C.FROM_ROUND - 1, nil)).toBe("Locked")
			expect(L.idleState(C.FROM_ROUND, nil)).toBe("Ready")
			expect(L.idleState(20, 20)).toBe("Cooldown")
			expect(L.idleState(21, 20)).toBe("Ready")
		end)
		it("a call needs Ready and a running game", function()
			expect(L.canCall("Ready", "Active")).toBe(true)
			expect(L.canCall("Ready", "Intermission")).toBe(true)
			expect(L.canCall("Ready", "GameOver")).toBe(false)
			expect(L.canCall("Inbound", "Active")).toBe(false)
		end)
		it("XP grows with the round up to the cap; the circle is flat with a height limit", function()
			expect(L.xpFor(15)).toBe(C.XP_BASE + 15 * C.XP_PER_ROUND)
			expect(L.xpFor(999)).toBe(L.xpFor(C.XP_ROUND_CAP))
			expect(L.inside(C.LZ_RADIUS - 1, 0, 0)).toBe(true)
			expect(L.inside(C.LZ_RADIUS, 0, 1)).toBe(false)
			expect(L.inside(0, 11, 0)).toBe(false)
			expect(L.clock(102)).toBe("1:42")
		end)
	end)
end
