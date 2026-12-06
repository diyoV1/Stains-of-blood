--!strict
-- Unit tests for implementation/shared/BannerConfig.luau (D-109 profile banners).

local TestHarness = require("../TestHarness")
local Banner = require("../../implementation/shared/BannerConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local C, L = Banner.config, Banner.logic

	describe("BannerConfig", function()
		it("has unique ids, a free default, and both tiers", function()
			local seen, normal, legendary = {}, 0, 0
			for _, b in C.BANNERS do
				expect(seen[b.id]).toBe(nil)
				seen[b.id] = true
				expect(#b.colors >= 2).toBe(true)
				if b.legendary then
					legendary += 1
				else
					normal += 1
				end
			end
			local d = L.get(C.DEFAULT)
			expect(d ~= nil and d.need == nil).toBe(true)
			expect(normal >= 10).toBe(true)
			expect(legendary >= 5).toBe(true)
		end)
		it("facts count gold / ultra / devil guns from camo bests", function()
			local camo = { a = { best = 58 }, b = { best = 56 }, c = { best = 10 } }
			local f = L.facts({ Kills = 300, Story1 = 1 }, 22, camo, function(s: any): number
				return s.best
			end, 56, 57, 58)
			expect(f.Kills).toBe(300)
			expect(f.Headshots).toBe(0)
			expect(f.Rank).toBe(22)
			expect(f.GoldGuns).toBe(2)
			expect(f.UltraGuns).toBe(1)
			expect(f.DevilGuns).toBe(1)
		end)
		it("unlocks by facts and falls back to the default when locked or unknown", function()
			local f = { Kills = 300, Rank = 5, GoldGuns = 0 }
			expect(L.unlocked(L.get(3) :: any, f)).toBe(true) -- 250 kills
			expect(L.unlocked(L.get(4) :: any, f)).toBe(false) -- 1000 kills
			expect(L.shown(3, f)).toBe(3)
			expect(L.shown(4, f)).toBe(C.DEFAULT)
			expect(L.shown(9999, f)).toBe(C.DEFAULT)
			expect(L.shown("x", f)).toBe(C.DEFAULT)
			local have, need = L.progress(L.get(4) :: any, f)
			expect(have).toBe(300)
			expect(need).toBe(1000)
		end)
	end)
end
