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
end
