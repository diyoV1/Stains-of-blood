--!strict
-- Unit tests for implementation/shared/GumConfig.luau (Hexball machine, 2026-12-04).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local GumConfig = require("../../implementation/shared/GumConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("GumConfig", function()
		it("accepts exactly PACK_SIZE distinct known hexballs", function()
			expect(GumConfig.sanitizePack(GumConfig.DEFAULT_PACK) ~= nil).toBeTruthy()
			local four = { "deep_pockets", "blood_money", "thick_skin", "nimble_fingers" }
			expect(GumConfig.sanitizePack(four) == nil).toBeTruthy()
			local dup = { "deep_pockets", "deep_pockets", "thick_skin", "nimble_fingers", "hair_trigger" }
			expect(GumConfig.sanitizePack(dup) == nil).toBeTruthy()
			local unknown = { "deep_pockets", "nuke_everything", "thick_skin", "nimble_fingers", "hair_trigger" }
			expect(GumConfig.sanitizePack(unknown) == nil).toBeTruthy()
			expect(GumConfig.sanitizePack("deep_pockets") == nil).toBeTruthy()
			expect(GumConfig.sanitizePack({ 1, 2, 3, 4, 5 }) == nil).toBeTruthy()
		end)
		it("prices 500 / 1000 / 2000, then sold out for the round", function()
			-- gap step 16: BO3 machine price (round 1-9: 500 / 1500 / 3000; round 10-19: 500 / 2500 / 5000)
			expect(GumConfig.price(500, 0)).toBe(500)
			expect(GumConfig.price(500, 1)).toBe(1500)
			expect(GumConfig.price(500, 2)).toBe(3000)
			expect(GumConfig.price(500, 1, 9)).toBe(1500)
			expect(GumConfig.price(500, 1, 10)).toBe(2500)
			expect(GumConfig.price(500, 2, 25)).toBe(2 * (500 + 1000 * 4))
			expect(GumConfig.price(500, 0, 40)).toBe(500)
			expect(GumConfig.price(500, 3) == nil).toBeTruthy()
		end)
		it("picks from the pack and never repeats the last one", function()
			local pack = GumConfig.DEFAULT_PACK
			for i = 0, 99 do
				local id = GumConfig.pick(pack, pack[1], i / 100)
				expect(id ~= pack[1]).toBeTruthy()
				expect(table.find(pack, id) ~= nil).toBeTruthy()
			end
		end)
		it("has a name, blurb and known kind for every hexball", function()
			for _, g in GumConfig.GUMS do
				expect(#g.name > 0 and #g.blurb > 0).toBeTruthy()
				expect(
					g.kind == "instant" or g.kind == "rounds" or g.kind == "until_used" or g.kind == "activated"
				).toBeTruthy()
				if g.kind == "rounds" then
					expect(g.rounds > 0).toBeTruthy()
				end
				if g.kind == "activated" then
					expect(type(g.uses) == "number" and (g.uses :: number) >= 1).toBeTruthy()
				end
			end
			expect(#GumConfig.GUMS > GumConfig.PACK_SIZE).toBeTruthy()
		end)
	end)
end
