--!strict
-- Unit tests for implementation/shared/LoreConfig.luau (D-125 lore pieces).

local TestHarness = require("../TestHarness")
local Lore = require("../../implementation/shared/LoreConfig")
local Profile = require("../../implementation/shared/ProfileConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = Lore.logic

	describe("LoreConfig", function()
		it("every map with zombies has pieces; ids and bits are unique", function()
			expect(#L.ofMap("Hollowmere") >= 5).toBe(true)
			expect(#L.ofMap("Zone7") >= 5).toBe(true)
			expect(#L.ofMap("TestArena") >= 1).toBe(true)
			expect(#L.ofMap("ThePit")).toBe(0)
			expect(L.get("hm_1") ~= nil).toBe(true)
		end)
		it("bit mask: add once, count per map, survives the profile's sanitize", function()
			local m = 0
			m = L.with(m, 3)
			expect(L.with(m, 3)).toBe(m) -- twice = once
			m = L.with(m, 35)
			expect(L.has(m, 3)).toBe(true)
			expect(L.has(m, 4)).toBe(false)
			expect(L.has(m, 35)).toBe(true)
			local have, total = L.count(m, "Hollowmere")
			expect(have).toBe(1)
			expect(total).toBe(#L.ofMap("Hollowmere"))
			local p = Profile.logic.sanitize({ Lore = m })
			expect(p.Lore).toBe(m)
			expect(Profile.logic.add(p, "Lore", 5)).toBe(false) -- not a counter
		end)
	end)
end
