--!strict
-- Unit tests for implementation/shared/CamoConfig.luau (D-100 camos, rebuilt as D-105: 54 base + mastery ladder).

local TestHarness = require("../TestHarness")
local C = require("../../implementation/shared/CamoConfig")

local function kill(head: boolean?, special: boolean?, multi: boolean?, distance: number?)
	return { head = head == true, special = special == true, multi = multi == true, distance = distance or 20 }
end

-- stats with every base track maxed
local function allBase(): { [string]: number }
	local s = {}
	for _, t in C.TRACKS do
		s[t.id] = t.steps[#t.steps]
	end
	return s
end

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = C.logic

	describe("CamoConfig", function()
		it("has more than 50 base camos, unique names, then Silver, Gold, Ultra, Devil", function()
			expect(C.BASE_COUNT >= 50).toBe(true)
			expect(#C.CAMOS).toBe(C.BASE_COUNT + 5 + 5 + 1) -- + GOAT, + 5 elemental (2026-12-06), + Satan's Blood (D-140)
			expect(C.CAMOS[C.SILVER].name).toBe("Silver")
			expect(C.CAMOS[C.GOLD].name).toBe("Gold")
			expect(C.CAMOS[C.ULTRA].name).toBe("Ultra")
			expect(C.CAMOS[C.DEVIL].name).toBe("Devil")
			local seen = {}
			for i, camo in C.CAMOS do
				expect(camo.index).toBe(i)
				expect(seen[camo.name]).toBe(nil)
				seen[camo.name] = true
			end
			for _, t in C.TRACKS do
				for i = 2, #t.steps do
					expect(t.steps[i] > t.steps[i - 1]).toBe(true)
				end
			end
		end)
		it("elemental camos come after Devil, each needing the one before and more kills after Ultra", function()
			expect(#C.ELEMENTS).toBe(5)
			local full: { [string]: number } = { g = C.GOLD_NEED, u = C.ULTRA_NEED, d = C.DEVIL_NEED }
			for _, t in C.TRACKS do
				full[t.id] = t.steps[#t.steps]
			end
			expect(L.unlocked(full, C.DEVIL)).toBe(true)
			expect(L.unlocked(full, C.ELEMENTS[1])).toBe(false)
			full.d = C.ELEMENT_NEED[1]
			expect(L.unlocked(full, C.ELEMENTS[1])).toBe(true)
			expect(L.unlocked(full, C.ELEMENTS[2])).toBe(false)
			full.d = C.ELEMENT_NEED[5]
			for i = 1, 5 do
				expect(L.unlocked(full, C.ELEMENTS[i])).toBe(true)
			end
			expect(L.best(full)).toBe(C.ELEMENTS[5])
			local have, need = L.progress(full, C.ELEMENTS[3])
			expect(have).toBe(need)
			local none = { d = 5000 } -- no Devil: elemental counters show 0
			expect(L.unlocked(none, C.ELEMENTS[1])).toBe(false)
			expect((L.progress(none, C.ELEMENTS[1]))).toBe(0)
		end)
		it("Satan's Blood is last, needs the finished story and beats every other camo", function()
			expect(C.SATAN).toBe(#C.CAMOS)
			expect(L.unlocked({ d = 99999, G = 1 }, C.SATAN)).toBe(false)
			expect(L.best({ G = 1, B = 1 })).toBe(C.SATAN)
			expect(L.satanEarned(nil, false)).toBe(false)
			expect(L.satanEarned(0, false)).toBe(false)
			expect(L.satanEarned(1, false)).toBe(true)
			expect(L.satanEarned(nil, true)).toBe(true)
			expect(L.sanitize({ gun = { B = 1 } }).gun.B).toBe(1)
		end)
		it("a track step unlocks at its count", function()
			local s = { k = 24 }
			expect(L.unlocked(s, 1)).toBe(false)
			s.k = 25
			expect(L.unlocked(s, 1)).toBe(true)
			expect(L.unlocked(s, 2)).toBe(false)
			expect(L.best(s)).toBe(1)
			expect(L.best({})).toBe(0)
		end)
		it("record counts each track and returns new unlocks", function()
			local s = { k = 24 }
			local new = L.record(s, kill(true, true, true, 3))
			expect(s.k).toBe(25)
			expect(s.h).toBe(1)
			expect(s.s).toBe(1)
			expect(s.m).toBe(1)
			expect(s.c).toBe(1)
			expect(s.l).toBe(nil)
			expect(#new).toBe(1)
			expect(new[1]).toBe(1)
			L.record(s, kill(false, false, false, C.LONG + 1))
			expect(s.l).toBe(1)
		end)
		it("Silver needs all base camos; mastery counters only run after the camo before", function()
			local s = allBase()
			s.k -= 1
			expect(L.unlocked(s, C.SILVER)).toBe(false)
			-- headshots before Silver do not count toward Gold
			L.record(s, kill(true))
			expect(L.unlocked(s, C.SILVER)).toBe(true)
			expect(s.g).toBe(nil)
			local have, need = L.progress(s, C.GOLD)
			expect(have).toBe(0)
			expect(need).toBe(C.GOLD_NEED)
			s.g = C.GOLD_NEED - 1
			local new = L.record(s, kill(true))
			expect(new[1]).toBe(C.GOLD)
			-- Ultra: multi-kills after Gold, Devil: kills after Ultra
			expect(L.unlocked(s, C.ULTRA)).toBe(false)
			s.u = C.ULTRA_NEED
			expect(L.unlocked(s, C.ULTRA)).toBe(true)
			expect(L.unlocked(s, C.DEVIL)).toBe(false)
			s.d = C.DEVIL_NEED - 1
			new = L.record(s, kill())
			expect(new[1]).toBe(C.DEVIL)
			expect(L.best(s)).toBe(C.DEVIL)
		end)
		it("worn camo for the owner: the pick even when not unlocked (GOAT stuck fix)", function()
			local s = { G = 1, eq = 2 }
			expect(L.worn(s)).toBe(L.best(s)) -- a normal player falls back to the best
			expect(L.worn(s, true)).toBe(2)
			s.eq = -1
			expect(L.worn(s, true)).toBe(0)
			s.eq = 9999
			expect(L.worn(s, true)).toBe(L.best(s))
		end)
		it("worn camo: the pick when unlocked, else the best; -1 = none", function()
			local s = { k = 100, h = 10 }
			expect(L.worn(s)).toBe(L.best(s))
			s.eq = 1
			expect(L.worn(s)).toBe(1)
			s.eq = C.DEVIL -- locked: falls back to the best
			expect(L.worn(s)).toBe(L.best(s))
			s.eq = -1
			expect(L.worn(s)).toBe(0)
		end)
		it("multi-kill chain fires once on the third chained kill", function()
			local st = { last = -100, count = 0 }
			expect(L.chain(st, 0)).toBe(false)
			expect(L.chain(st, 0.5)).toBe(false)
			expect(L.chain(st, 1.2)).toBe(true)
			expect(L.chain(st, 1.5)).toBe(false) -- 4th in the same chain
			expect(L.chain(st, 5)).toBe(false) -- broken, new chain
		end)
		it("forged twins count for the base gun", function()
			expect(L.baseId("bastion_ar_forged")).toBe("bastion_ar")
			expect(L.baseId("bastion_ar")).toBe("bastion_ar")
			expect(L.baseId("_forged")).toBe("_forged")
		end)
		it("sanitize reads the old kills save and cleans the new one", function()
			local s = L.sanitize({ old = 57.6, bad = -1, x = "y", [3] = 4 })
			expect(s.old.k).toBe(57)
			expect(s.bad).toBe(nil)
			expect(s.x).toBe(nil)
			local n = L.sanitize({ gun = { k = 5, h = 2.9, zz = 4, eq = 999, d = 0 / 0 } })
			expect(n.gun.k).toBe(5)
			expect(n.gun.h).toBe(2)
			expect(n.gun.zz).toBe(nil)
			expect(n.gun.eq).toBe(nil)
			expect(n.gun.d).toBe(nil)
			expect(next(L.sanitize(nil))).toBe(nil)
		end)
	end)
end
