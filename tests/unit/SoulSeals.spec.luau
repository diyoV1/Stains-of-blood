--!strict
-- Unit tests for implementation/shared/SoulSealsConfig.luau (D-114 Soul Seals mission).

local TestHarness = require("../TestHarness")
local S = require("../../implementation/shared/SoulSealsConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local C, L = S.config, S.logic

	describe("SoulSealsConfig", function()
		it("five seals with unique ids, items and an uploaded model each", function()
			expect(#C.SEALS).toBe(5)
			local seen = {}
			for _, s in C.SEALS do
				expect(seen[s.id]).toBe(nil)
				seen[s.id] = true
				expect(type(C.ITEM_ASSETS[s.itemKey])).toBe("number")
			end
		end)
		it("waves grow with the wave, the players and the seals already broken", function()
			expect(L.waveSize(1, 1, 0)).toBe(C.WAVE_BASE)
			expect(L.waveSize(2, 1, 0) > L.waveSize(1, 1, 0)).toBe(true)
			expect(L.waveSize(1, 3, 0) > L.waveSize(1, 1, 0)).toBe(true)
			expect(L.waveSize(1, 1, 4) > L.waveSize(1, 1, 0)).toBe(true)
			expect(L.waveSize(1, 0, 0)).toBe(C.WAVE_BASE) -- never fewer than one player
		end)
		it("warden health scales with players; companion kills a zombie in three shots", function()
			expect(L.wardenHealth(100, 2)).toBe(100 * C.WARDEN_HEALTH_MULT * 2)
			expect(L.companionDamage(1000) * 3 >= 1000).toBe(true)
			expect(L.companionDamage(10)).toBe(C.COMPANION_DAMAGE_MIN)
		end)
		it("taken items bitmask", function()
			local m = 0
			expect(L.count(m)).toBe(0)
			m = L.add(m, 3)
			expect(L.has(m, 3)).toBe(true)
			expect(L.has(m, 2)).toBe(false)
			m = L.add(m, 3)
			expect(L.count(m)).toBe(1)
			for i = 1, 5 do
				m = L.add(m, i)
			end
			expect(L.complete(m)).toBe(true)
		end)
	end)
end
