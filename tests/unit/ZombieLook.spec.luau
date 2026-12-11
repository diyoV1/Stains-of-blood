--!strict
-- Unit tests for implementation/shared/ZombieLookConfig.luau (owner request 2026-12-04: varied zombie looks).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local ZombieLookConfig = require("../../implementation/shared/ZombieLookConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("ZombieLookConfig", function()
		it("gives the same look for the same zombie id", function()
			local a, b = ZombieLookConfig.pick(42), ZombieLookConfig.pick(42)
			expect(a.outfit).toBe(b.outfit)
			expect(a.skin[1]).toBe(b.skin[1])
			expect(a.shirt[2]).toBe(b.shirt[2])
		end)
		it("uses every outfit and many different combinations over 400 zombies", function()
			local outfits: { [string]: boolean } = {}
			local combos: { [string]: boolean } = {}
			local comboCount = 0
			for id = 1, 400 do
				local l = ZombieLookConfig.pick(id)
				outfits[l.outfit] = true
				local key = l.outfit
					.. table.concat(l.skin, ",")
					.. table.concat(l.shirt, ",")
					.. table.concat(l.pants, ",")
				if not combos[key] then
					combos[key] = true
					comboCount += 1
				end
			end
			for _, o in ZombieLookConfig.OUTFITS do
				expect(outfits[o.id] == true).toBeTruthy()
			end
			expect(comboCount >= 40).toBeTruthy()
		end)
		it("wounds: same id same wounds, never too many, gear covers some, every kind shows up (D-140)", function()
			local seen: { [string]: boolean } = {}
			for id = 1, 400 do
				local w = ZombieLookConfig.wounds(id, {})
				expect(table.concat(w, ",")).toBe(table.concat(ZombieLookConfig.wounds(id, {}), ","))
				expect(#w <= ZombieLookConfig.WOUND_MAX).toBe(true)
				for _, k in w do
					seen[k] = true
				end
				expect(table.find(ZombieLookConfig.wounds(id, { "vest" }), "ribs")).toBe(nil)
				expect(table.find(ZombieLookConfig.wounds(id, { "gasmask" }), "maw")).toBe(nil)
			end
			for _, w in ZombieLookConfig.WOUNDS do
				expect(seen[w.id]).toBe(true)
			end
		end)
		it("only uses colours in the 0-255 range", function()
			for id = 1, 100 do
				local l = ZombieLookConfig.pick(id)
				for _, c in { l.skin, l.shirt, l.pants, l.gearColor } do
					for _, v in c do
						expect(v >= 0 and v <= 255).toBeTruthy()
					end
				end
			end
		end)
	end)
end
