--!strict
-- Unit tests for RewindLogic (D-135 PvP lag compensation).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local L = require("../../implementation/shared/RewindLogic")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	describe("RewindLogic", function()
		it("never rewinds past the cap", function()
			expect(L.rewind(5)).toBe(L.MAX_REWIND)
			expect(L.rewind(-1)).toBe(L.INTERP)
		end)
		it("finds the place between two samples", function()
			local s = { { t = 0, p = { 0, 0, 0 } }, { t = 1, p = { 10, 0, 0 } } }
			expect((L.at(s, 0.5) :: any)[1]).toBe(5)
			expect((L.at(s, 9) :: any)[1]).toBe(10)
			expect((L.at(s, -9) :: any)[1]).toBe(0)
			expect(L.at({}, 0)).toBe(nil)
		end)
		it("a level ray at the head is a head hit, at the chest a body hit, beside is a miss", function()
			local dir = { 1, 0, 0 }
			expect((L.hitBody({ 0, 1.8, 0 }, dir, { 20, 0, 0 }))).toBe("Head")
			expect((L.hitBody({ 0, 0.2, 0 }, dir, { 20, 0, 0 }))).toBe("UpperTorso")
			expect((L.hitBody({ 0, 0, 3 }, dir, { 20, 0, 0 }))).toBe(nil)
			expect((L.hitBody({ 0, 0, 0 }, dir, { -20, 0, 0 }))).toBe(nil)
		end)
	end)
end
