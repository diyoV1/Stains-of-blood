--!strict
-- Unit tests for implementation/shared/TurnedConfig.luau (D-139 Chapter 4: the players as the monster).

local TestHarness = require("../TestHarness")
local Turned = require("../../implementation/shared/TurnedConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local C, L = Turned.config, Turned.logic

	describe("TurnedConfig", function()
		it("powers have cooldowns; unknown names are refused", function()
			for _, name in C.POWER_ORDER do
				expect(C.POWERS[name] ~= nil and C.POWER_NAMES[name] ~= nil).toBe(true)
			end
			expect(L.ready("leap", 10, nil)).toBe(true)
			expect(L.ready("leap", 10, 8)).toBe(false)
			expect(L.ready("leap", 10, 5)).toBe(true)
			expect(L.ready("fly", 10, nil)).toBe(false)
			expect(L.ready(5, 10, nil)).toBe(false)
		end)
		it("a husk is hurt but never killed", function()
			expect(L.huskDamage(100, 6)).toBe(6)
			expect(L.huskDamage(14, 6)).toBe(2)
			expect(L.huskDamage(10, 6)).toBe(0)
		end)
		it("the boss bar always runs out, but never at once", function()
			for players = 1, 4 do
				local full = L.bossHealth(players)
				local bar, t = full, 0
				local shooters = C.BOSS.alive + players - 1
				while bar > 0 and t < 1000 do
					-- half of them see somebody at any moment, and a survivor falls every 4 s
					bar -= shooters * 0.5 * C.BOSS.hitChance / C.BOSS.shotEvery * L.bossHit(t)
					if bar > 0 and t % 4 == 0 then
						bar = math.min(full, bar + C.BOSS.killHeal)
					end
					t += 1
				end
				expect(t < 400).toBe(true)
				expect(t > 25).toBe(true)
			end
		end)
		it("lines come once each, in order", function()
			expect(L.linesDue(1, 0)).toBe(0)
			expect(L.linesDue(0.6, 0)).toBe(2)
			expect(L.linesDue(0.6, 2)).toBe(2)
			expect(L.linesDue(0, 2)).toBe(#C.BOSS.lines)
		end)
		it("claws only when turned", function()
			expect(L.clawed("husk") and L.clawed("boss")).toBe(true)
			expect(L.clawed("fever")).toBe(false)
			expect(L.clawed(nil)).toBe(false)
		end)
	end)
end
