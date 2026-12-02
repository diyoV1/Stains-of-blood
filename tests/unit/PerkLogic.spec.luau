--!strict
-- Unit tests for implementation/shared/PerkLogic.luau and PerkConfig (D-028; research/zombies/perks.md).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local PerkConfig = require("../../implementation/shared/PerkConfig")
local PerkLogic = require("../../implementation/shared/PerkLogic")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("PerkLogic", function()
		it("researched values", function()
			expect(PerkConfig.LIMIT).toBe(4)
			expect(PerkConfig.HEALTH_BONUS).toBe(100)
			expect(PerkConfig.REVIVE_SOLO_COST).toBe(500)
			expect(PerkConfig.REVIVE_SOLO_MAX).toBe(3)
			expect(PerkConfig.REVIVE_TIME_MULT).toBe(0.5)
		end)

		it("encodes and decodes the Perks attribute", function()
			expect(PerkLogic.encode({ "perk_health", "perk_reload" })).toBe("perk_health,perk_reload")
			expect(PerkLogic.decode("perk_health,perk_reload")).toEqual({ "perk_health", "perk_reload" })
			expect(PerkLogic.decode(nil)).toEqual({})
			expect(PerkLogic.decode("")).toEqual({})
		end)

		it("refuses owned perks, the 5th perk and the 4th solo Second Wind", function()
			expect(PerkLogic.refusal("perk_health", {}, 4, false, 0, 3)).toBeNil()
			expect(PerkLogic.refusal("perk_health", { "perk_health" }, 4, false, 0, 3)).toBe("owned")
			expect(PerkLogic.refusal("perk_x", { "a", "b", "c", "d" }, 4, false, 0, 3)).toBe("limit")
			expect(PerkLogic.refusal("perk_revive", {}, 4, true, 3, 3)).toBe("solo_limit")
			expect(PerkLogic.refusal("perk_revive", {}, 4, false, 3, 3)).toBeNil() -- co-op: no buy limit
		end)

		it("Second Wind costs 500 in solo, the slot price otherwise", function()
			expect(PerkLogic.price("perk_revive", 1500, true, 500)).toBe(500)
			expect(PerkLogic.price("perk_revive", 1500, false, 500)).toBe(1500)
			expect(PerkLogic.price("perk_health", 2500, true, 500)).toBe(2500)
		end)

		it("effects follow the owned perks", function()
			local bonus, reload, rate, revive = PerkLogic.effects({}, PerkConfig)
			expect(bonus).toBe(0)
			expect(reload).toBe(1)
			expect(rate).toBe(1)
			expect(revive).toBe(1)
			bonus, reload, rate, revive =
				PerkLogic.effects({ "perk_health", "perk_reload", "perk_firerate", "perk_revive" }, PerkConfig)
			expect(bonus).toBe(100)
			expect(reload).toBe(PerkConfig.RELOAD_MULT)
			expect(rate).toBe(PerkConfig.FIRE_RATE_MULT)
			expect(revive).toBe(0.5)
		end)

		it("every perk has a name, a short tag and a colour", function()
			for _, id in PerkConfig.ORDER do
				local def = PerkConfig.PERKS[id]
				expect(def ~= nil).toBeTruthy()
				expect(#def.short > 0).toBeTruthy()
				expect(#def.color).toBe(3)
			end
		end)
	end)
end
