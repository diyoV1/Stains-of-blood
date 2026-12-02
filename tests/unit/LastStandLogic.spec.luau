--!strict
-- Unit tests for implementation/shared/LastStandLogic.luau, LastStandConfig and the economy penalties (D-024;
-- research/multiplayer/last-stand.md, research/economy/points-economy.md).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local EconomyConfig = require("../../implementation/shared/EconomyConfig")
local EconomyLogic = require("../../implementation/shared/EconomyLogic")
local LastStandConfig = require("../../implementation/shared/LastStandConfig")
local LastStandLogic = require("../../implementation/shared/LastStandLogic")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("LastStandLogic", function()
		it("a non-fatal hit hurts, a fatal hit downs", function()
			expect(LastStandLogic.onDamage("Alive", 100, 25)).toBe("hurt")
			expect(LastStandLogic.onDamage("Alive", 25, 25)).toBe("down")
			expect(LastStandLogic.onDamage("Alive", 10, 25)).toBe("down")
		end)

		it("downed / dead players and bad amounts are ignored", function()
			expect(LastStandLogic.onDamage("Downed", 100, 25)).toBe("ignore")
			expect(LastStandLogic.onDamage("Dead", 100, 25)).toBe("ignore")
			expect(LastStandLogic.onDamage("Alive", 100, 0)).toBe("ignore")
			expect(LastStandLogic.onDamage("Alive", 100, 0 / 0)).toBe("ignore")
		end)

		it("only an Alive teammate can revive a Downed player", function()
			expect(LastStandLogic.canRevive("Downed", "Alive", false)).toBeTruthy()
			expect(LastStandLogic.canRevive("Downed", "Alive", true)).toBeFalsy()
			expect(LastStandLogic.canRevive("Downed", "Downed", false)).toBeFalsy()
			expect(LastStandLogic.canRevive("Alive", "Alive", false)).toBeFalsy()
			expect(LastStandLogic.canRevive("Dead", "Alive", false)).toBeFalsy()
		end)

		it("bleed-out time and reach", function()
			expect(LastStandLogic.bleedoutLeft(30, 10)).toBe(20)
			expect(LastStandLogic.bleedoutLeft(30, 40)).toBe(0)
			expect(LastStandLogic.inReach(11, 8, 4)).toBeTruthy()
			expect(LastStandLogic.inReach(13, 8, 4)).toBeFalsy()
			expect(LastStandLogic.inReach(0 / 0, 8, 4)).toBeFalsy()
		end)

		it("config: researched revive time", function()
			expect(LastStandConfig.REVIVE_TIME).toBe(3)
			expect(LastStandConfig.BLEEDOUT_TIME > 0).toBeTruthy()
		end)

		it("penalties match the reference model (score_after_penalty)", function()
			local logic = EconomyLogic.new(EconomyConfig)
			expect(1234 - logic.penalty(1234, EconomyConfig.DOWN_PENALTY)).toBe(1164)
			expect(1000 - logic.penalty(1000, EconomyConfig.DOWN_PENALTY)).toBe(950)
			expect(logic.penalty(1000, EconomyConfig.NO_REVIVE_PENALTY)).toBe(100)
			expect(logic.penalty(5, 0.05)).toBe(0) -- int(0.25)=0
			expect(logic.penalty(3, 1)).toBe(3) -- never more than the player has
		end)
	end)
end
