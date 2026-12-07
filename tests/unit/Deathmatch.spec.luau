--!strict
-- Unit tests for implementation/shared/DeathmatchConfig.luau (D-090 PvP free-for-all).

local TestHarness = require("../TestHarness")
local DM = require("../../implementation/shared/DeathmatchConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = DM.logic

	describe("DeathmatchConfig.primaryFor (D-119 main gun)", function()
		it("uses the main gun when it is a regular gun, else the random pick", function()
			expect(L.primaryFor("bulwark_lmg", "bastion_ar")).toBe("bulwark_lmg")
			expect(L.primaryFor("arc_caster", "bastion_ar")).toBe("bastion_ar")
			expect(L.primaryFor("nightcleaver", "bastion_ar")).toBe("bastion_ar")
			expect(L.primaryFor(nil, "gravel_12")).toBe("gravel_12")
		end)
		it("every allowed main gun is a real primary (not the sidearm)", function()
			for _, id in DM.MAIN_GUN_OK do
				expect(id == DM.SIDEARM).toBe(false)
			end
			for _, id in DM.PRIMARIES do
				expect(table.find(DM.MAIN_GUN_OK, id) ~= nil).toBe(true)
			end
		end)
	end)
	describe("DeathmatchConfig.damage", function()
		it("head hits do more than body, body more than limbs", function()
			local head, body, limb = L.damage(38, 1, "head"), L.damage(38, 1, "torso_upper"), L.damage(38, 1, "legs")
			expect(head > body).toBe(true)
			expect(body > limb).toBe(true)
		end)
		it("an assault rifle (38) needs 3 body shots on 100 health", function()
			local per = L.damage(38, 1, "torso_upper")
			expect(math.ceil(DM.MAX_HEALTH / per)).toBe(3)
		end)
		it("falloff scales damage", function()
			expect(L.damage(40, 0.5, "torso_upper")).toBe(20)
		end)
	end)
	describe("DeathmatchConfig.pickSpawn", function()
		it("picks the spawn farthest from every enemy", function()
			local spawns = { { 0, 0, 0 }, { 100, 0, 0 }, { 50, 0, 0 } }
			expect(L.pickSpawn(spawns, { { 5, 0, 0 } }, 1)).toBe(2)
			expect(L.pickSpawn(spawns, { { 95, 0, 0 } }, 1)).toBe(1)
		end)
		it("uses the fallback with no enemies, 0 with no spawns", function()
			expect(L.pickSpawn({ { 0, 0, 0 }, { 1, 0, 0 } }, {}, 2)).toBe(2)
			expect(L.pickSpawn({}, {}, 1)).toBe(0)
		end)
	end)
	describe("DeathmatchConfig.leader", function()
		it("most kills, then fewest deaths, then name", function()
			local s = {
				{ name = "b", kills = 5, deaths = 2 },
				{ name = "a", kills = 5, deaths = 2 },
				{ name = "c", kills = 5, deaths = 1 },
				{ name = "d", kills = 3, deaths = 0 },
			}
			expect((L.leader(s) :: any).name).toBe("c")
			table.remove(s, 3)
			expect((L.leader(s) :: any).name).toBe("a")
			expect(L.leader({})).toBe(nil)
		end)
	end)
	describe("DeathmatchConfig.isOver", function()
		it("ends on the kill limit or the time limit", function()
			expect(L.isOver(DM.KILL_LIMIT, 10)).toBe(true)
			expect(L.isOver(DM.KILL_LIMIT - 1, DM.TIME_LIMIT)).toBe(true)
			expect(L.isOver(DM.KILL_LIMIT - 1, 10)).toBe(false)
		end)
	end)
	describe("Gun Game (D-103)", function()
		it("rules ids are checked, and the limit is the ladder length", function()
			expect(L.isRules("gungame")).toBe(true)
			expect(L.isRules("ffa")).toBe(true)
			expect(L.isRules("GUNGAME")).toBe(false)
			expect(L.isRules(nil)).toBe(false)
			expect(L.killLimit("gungame")).toBe(#DM.GUN_GAME)
			expect(L.killLimit("ffa")).toBe(DM.KILL_LIMIT)
			expect(L.isOver(#DM.GUN_GAME, 10, L.killLimit("gungame"))).toBe(true)
			expect(L.isOver(#DM.GUN_GAME - 1, 10, L.killLimit("gungame"))).toBe(false)
		end)
		it("each kill moves one gun along; the last gun stays", function()
			expect(L.gunFor(0)).toBe(DM.GUN_GAME[1])
			expect(L.gunFor(1)).toBe(DM.GUN_GAME[2])
			expect(L.gunFor(#DM.GUN_GAME - 1)).toBe(DM.GUN_GAME[#DM.GUN_GAME])
			expect(L.gunFor(99)).toBe(DM.GUN_GAME[#DM.GUN_GAME])
			expect(L.gunFor(-3)).toBe(DM.GUN_GAME[1])
		end)
		it("the ladder has no repeats", function()
			local seen = {}
			for _, id in DM.GUN_GAME do
				expect(seen[id]).toBe(nil)
				seen[id] = true
			end
		end)
	end)
end
