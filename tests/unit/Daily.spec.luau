--!strict
-- Unit tests for implementation/shared/DailyConfig.luau (D-099 daily challenges).

local TestHarness = require("../TestHarness")
local D = require("../../implementation/shared/DailyConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = D.logic

	describe("DailyConfig.pick", function()
		it("COUNT distinct challenges, the same for the same day", function()
			local a, b = L.pick(20000), L.pick(20000)
			expect(#a).toBe(D.COUNT)
			local seen = {}
			for i, c in a do
				expect(c.id).toBe(b[i].id)
				expect(seen[c.id]).toBe(nil)
				seen[c.id] = true
			end
		end)
		it("changes between days (at least once in a week)", function()
			local first = L.pick(20000)[1].id
			local changed = false
			for d = 20001, 20007 do
				if L.pick(d)[1].id ~= first then
					changed = true
				end
			end
			expect(changed).toBe(true)
		end)
		it("dayOf is whole days of unix time", function()
			expect(L.dayOf(0)).toBe(0)
			expect(L.dayOf(86399)).toBe(0)
			expect(L.dayOf(86400)).toBe(1)
		end)
	end)
	describe("DailyConfig.advance", function()
		local kills = { id = "k", text = "Kill %d", stat = "kill", goal = 3, xp = 10 }
		local round = { id = "r", text = "Reach %d", stat = "round", goal = 5, xp = 10, best = true }
		it("sums progress and finishes once", function()
			local s = L.sanitize(nil, 1)
			expect(#L.advance(s, { kills }, "kill", 2)).toBe(0)
			expect(#L.advance(s, { kills }, "kill", 2)).toBe(1)
			expect(s.progress.k).toBe(3)
			expect(#L.advance(s, { kills }, "kill", 5)).toBe(0)
		end)
		it("best-type challenges keep the best, not a sum", function()
			local s = L.sanitize(nil, 1)
			L.advance(s, { round }, "round", 3)
			L.advance(s, { round }, "round", 2)
			expect(s.progress.r).toBe(3)
			expect(#L.advance(s, { round }, "round", 5)).toBe(1)
		end)
		it("other stats and other days are ignored", function()
			local s = L.sanitize({ day = 0, progress = { k = 2 }, done = {} }, 1)
			expect(s.progress.k).toBe(nil)
			local t = L.sanitize({ day = 1, progress = { k = 2, bad = -4 }, done = { k = true, x = 3 } }, 1)
			expect(t.progress.k).toBe(2)
			expect(t.progress.bad).toBe(nil)
			expect(t.done.k).toBe(true)
			expect(t.done.x).toBe(nil)
			expect(#L.advance(t, { kills }, "headshot", 9)).toBe(0)
		end)
		it("labels fill in the goal", function()
			expect(L.label(kills)).toBe("Kill 3")
			expect(L.label({ id = "s", text = "Break it", stat = "skulls", goal = 1, xp = 1 })).toBe("Break it")
		end)
	end)
end
