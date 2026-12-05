--!strict
-- Unit tests for implementation/shared/TrapConfig.luau (gap step 13, Shock Gate).

local TestHarness = require("../TestHarness")
local Trap = require("../../implementation/shared/TrapConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = Trap.logic
	local C = Trap.config

	describe("TrapConfig.phase (BO3 electric trap 40 s on, 60 s cooldown)", function()
		it("is ready when never bought", function()
			expect((L.phase(100, nil))).toBe("ready")
		end)
		it("runs, cools down, then is ready again", function()
			local p, left = L.phase(10, 0)
			expect(p).toBe("active")
			expect(left).toBe(C.ACTIVE_TIME - 10)
			expect((L.phase(C.ACTIVE_TIME + 1, 0))).toBe("cooldown")
			expect((L.phase(C.ACTIVE_TIME + C.COOLDOWN, 0))).toBe("ready")
		end)
	end)

	describe("TrapConfig.shock", function()
		it("downs a player without the health perk", function()
			expect((L.shock(false, 250))).toBe("down")
		end)
		it("hurts a player with the perk and health to spare", function()
			local r, dmg = L.shock(true, 250)
			expect(r).toBe("hurt")
			expect(dmg).toBe(C.PERK_DAMAGE)
		end)
		it("downs a perk player at 100 health or less", function()
			expect((L.shock(true, 100))).toBe("down")
		end)
	end)
end
