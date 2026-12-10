--!strict
-- Unit tests for implementation/shared/LiveConfig.luau (D-134).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local C = require("../../implementation/shared/LiveConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = C.logic
	local function utc(y: number, m: number, d: number): number
		return os.time({ year = y, month = m, day = d, hour = 12 })
	end
	describe("LiveConfig", function()
		it("codes: forgiving about case and spaces, nothing else", function()
			expect(L.code(" first blood ")).toBe("FIRSTBLOOD")
			expect(L.code("nope")).toBe(nil)
			expect(L.code(5)).toBe(nil)
		end)
		it("every code has its own bit", function()
			local seen = {}
			for _, c in C.CODES do
				expect(seen[c.bit]).toBe(nil)
				seen[c.bit] = true
			end
		end)
		it("bit mask marks once", function()
			local m = L.mark(0, 2)
			expect(m).toBe(4)
			expect(L.mark(m, 2)).toBe(4)
			expect(L.used(m, 2)).toBe(true)
			expect(L.used(m, 1)).toBe(false)
		end)
		it("dates are right", function()
			local m, d, w = L.date(utc(2026, 12, 10))
			expect(m).toBe(12)
			expect(d).toBe(10)
			expect(w).toBe(4)
			m, d = L.date(utc(2028, 2, 29))
			expect(m).toBe(2)
			expect(d).toBe(29)
		end)
		it("events: winter wraps over New Year, weekends otherwise", function()
			expect((L.event(utc(2026, 12, 25)) :: any).id).toBe("winter")
			expect((L.event(utc(2027, 1, 2)) :: any).id).toBe("winter")
			expect((L.event(utc(2026, 12, 12)) :: any).id).toBe("weekend")
			expect(L.event(utc(2026, 12, 10))).toBe(nil)
		end)
		it("vote-kick needs three players and a majority of the others", function()
			expect(L.kickPasses(1, 1)).toBe(false)
			expect(L.kickPasses(2, 2)).toBe(true)
			expect(L.kickPasses(1, 3)).toBe(false)
			expect(L.kickPasses(2, 3)).toBe(true)
		end)
		it("map vote: most votes wins, a tie keeps the first pick", function()
			expect(L.mapWinner({ a = "X", b = "Y" }, "X")).toBe("X")
			expect(L.mapWinner({ a = "X", b = "Y", c = "Y" }, "X")).toBe("Y")
		end)
	end)
end
