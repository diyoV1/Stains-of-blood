--!strict
-- Unit tests for implementation/shared/ShieldConfig.luau (gap step 14, Coffin Lid).

local TestHarness = require("../TestHarness")
local Shield = require("../../implementation/shared/ShieldConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = Shield.logic

	describe("ShieldConfig.blocks (stowed on the back)", function()
		it("blocks an attacker straight behind", function()
			expect(L.blocks(0, -1, 0, 1)).toBe(true)
		end)
		it("does not block an attacker in front", function()
			expect(L.blocks(0, -1, 0, -1)).toBe(false)
		end)
		it("does not block an attacker at the side", function()
			expect(L.blocks(0, -1, 1, 0)).toBe(false)
		end)
		it("ignores zero vectors", function()
			expect(L.blocks(0, 0, 0, 1)).toBe(false)
		end)
	end)

	describe("ShieldConfig.absorb", function()
		it("takes the whole hit while it has health", function()
			local h, through = L.absorb(100, 45)
			expect(h).toBe(55)
			expect(through).toBe(0)
		end)
		it("breaks and lets the rest through", function()
			local h, through = L.absorb(20, 45)
			expect(h).toBe(0)
			expect(through).toBe(25)
		end)
	end)
end
