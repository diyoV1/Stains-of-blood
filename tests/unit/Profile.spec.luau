--!strict
-- Unit tests for implementation/shared/ProfileConfig.luau (gap step 20, saved stats).

local TestHarness = require("../TestHarness")
local Profile = require("../../implementation/shared/ProfileConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local L = Profile.logic

	describe("ProfileConfig", function()
		it("sanitizes stored data", function()
			local p = L.sanitize({ Kills = 12.7, Downs = -3, Revives = "x", Evil = 5, HighestRound = 0 / 0 }) :: any
			expect(p.Kills).toBe(12)
			expect(p.Downs).toBe(0)
			expect(p.Revives).toBe(0)
			expect(p.Evil).toBe(nil)
			expect(p.HighestRound).toBe(0)
			expect(L.sanitize(nil).Games).toBe(0)
		end)
		it("adds per-game stats but not the game-end ones", function()
			local p = L.defaults()
			expect(L.add(p, "Kills", 3)).toBe(true)
			expect(p.Kills).toBe(3)
			expect(L.add(p, "HighestRound", 50)).toBe(false)
			expect(L.add(p, "Nope", 1)).toBe(false)
		end)
		it("records games and the highest round", function()
			local p = L.defaults()
			expect(L.endGame(p, 7, false)).toBe(true)
			expect(L.endGame(p, 5, true)).toBe(false)
			expect(p.Games).toBe(2)
			expect(p.Victories).toBe(1)
			expect(p.HighestRound).toBe(7)
		end)
		it("earns badges by thresholds", function()
			local p = L.defaults()
			expect(#L.earned(p)).toBe(0)
			p.Kills = 100
			p.HighestRound = 10
			local keys = {}
			for _, b in L.earned(p) do
				keys[b.key] = true
			end
			expect(keys.first_blood).toBe(true)
			expect(keys.hundred).toBe(true)
			expect(keys.round_10).toBe(true)
			expect(keys.thousand).toBe(nil)
		end)
	end)
	describe("D-140 achievements", function()
		local C = Profile.config
		it("unique keys, real stats, sane numbers", function()
			local seen: { [string]: boolean } = {}
			local blank = L.defaults() :: any
			for _, b in C.BADGES do
				expect(seen[b.key]).toBe(nil)
				seen[b.key] = true
				expect(blank[b.stat] ~= nil or b.stat == "LoreFound" or b.stat == "Level").toBe(true)
				expect(b.atLeast > 0 and b.xp > 0 and #b.text > 0).toBe(true)
			end
		end)
		it("works out ranks and lore", function()
			local p = L.defaults()
			p.Lore = 21 -- 10101
			p.Prestige = 1
			local function get(n: string): number
				return (p :: any)[n]
			end
			expect(L.stat(get, "LoreFound")).toBe(3)
			expect(L.stat(get, "Level")).toBe(C.XP.MAX_LEVEL)
			expect(L.stat(get, "Kills")).toBe(0)
		end)
	end)
	describe("D-098 XP and ranks", function()
		local C = Profile.config
		it("level 1 at 0 XP, level 2 at LEVEL_BASE", function()
			expect(L.xpForLevel(1)).toBe(0)
			expect(L.xpForLevel(2)).toBe(C.XP.LEVEL_BASE)
			local lvl, into, need = L.level(0)
			expect(lvl).toBe(1)
			expect(into).toBe(0)
			expect(need).toBe(C.XP.LEVEL_BASE)
			expect((L.level(C.XP.LEVEL_BASE))).toBe(2)
			expect((L.level(C.XP.LEVEL_BASE - 1))).toBe(1)
		end)
		it("levels only go up with XP and cap at MAX_LEVEL", function()
			local last = 1
			for xp = 0, 400000, 997 do
				local lvl = L.level(xp)
				expect(lvl >= last).toBe(true)
				last = lvl
			end
			local top, into, need = L.level(1e9)
			expect(top).toBe(C.XP.MAX_LEVEL)
			expect(into).toBe(0)
			expect(need).toBe(0)
		end)
		it("titles every 10 levels, the max title at the top", function()
			expect(L.title(1)).toBe(C.XP.TITLES[1])
			expect(L.title(10)).toBe(C.XP.TITLES[1])
			expect(L.title(11)).toBe(C.XP.TITLES[2])
			expect(L.title(C.XP.MAX_LEVEL)).toBe(C.XP.MAX_TITLE)
		end)
		it("round XP grows with the round; XP is saved and sanitized", function()
			expect(L.roundXp(10) > L.roundXp(1)).toBe(true)
			expect(L.sanitize({ XP = 1234 }).XP).toBe(1234)
			expect(L.sanitize({ XP = -5 }).XP).toBe(0)
			local p = L.defaults()
			expect(L.add(p, "XP", 50)).toBe(true)
			expect(p.XP).toBe(50)
		end)
	end)
end
