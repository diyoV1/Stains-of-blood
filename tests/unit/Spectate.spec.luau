--!strict
-- Unit tests for implementation/shared/SpectateConfig.luau (D-140).

local TestHarness = require("../TestHarness")
local Spectate = require("../../implementation/shared/SpectateConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = Spectate.Logic

	describe("SpectateConfig", function()
		it("cycles views both ways and every view has a name", function()
			expect(L.nextMode("shoulder", 1)).toBe("eyes")
			expect(L.nextMode("shoulder", -1)).toBe("free")
			expect(L.nextMode("free", 1)).toBe("shoulder")
			for _, m in Spectate.MODES do
				expect(Spectate.NAMES[m] ~= nil).toBe(true)
			end
		end)
		it("cycles players and copes with none", function()
			expect(L.cycle(0, 3, 1)).toBe(1)
			expect(L.cycle(0, 3, -1)).toBe(3)
			expect(L.cycle(3, 3, 1)).toBe(1)
			expect(L.cycle(1, 3, -1)).toBe(3)
			expect(L.cycle(5, 2, 1)).toBe(1)
			expect(L.cycle(1, 0, 1)).toBe(0)
		end)
		it("keeps the free camera near and the pitch sane", function()
			local p = L.clampFree({ 1000, 0, 0 }, { 0, 0, 0 })
			expect(math.abs(p[1] - Spectate.FREE_RANGE) < 1e-6).toBe(true)
			expect(L.clampFree({ 5, 5, 5 }, { 0, 0, 0 })[1]).toBe(5)
			expect(L.clampPitch(9)).toBe(Spectate.PITCH_LIMIT)
		end)
		it("health line", function()
			expect(L.healthText(71.2, 100, "Alive")).toBe("72 / 100")
			expect(L.healthText(0, 100, "Downed")).toBe("DOWN - REVIVE THEM")
		end)
	end)
end
