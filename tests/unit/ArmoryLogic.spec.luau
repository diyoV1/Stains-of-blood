--!strict
-- D-041 Reliquary + Blood Forge rules (ArmoryLogic, ArmoryConfig, forged weapons in WeaponConfig).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local ArmoryConfig = require("../../implementation/shared/ArmoryConfig")
local ArmoryLogic = require("../../implementation/shared/ArmoryLogic")
local WeaponConfig = require("../../implementation/shared/WeaponConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	local function seq(values: { number }): () -> number
		local i = 0
		return function()
			i = i % #values + 1
			return values[i]
		end
	end

	describe("ArmoryLogic", function()
		it("rolls by weight and never a held gun", function()
			local c = { { id = "a", rarity = "common" }, { id = "b", rarity = "legendary" } }
			local w = { common = 1, legendary = 3 }
			expect(ArmoryLogic.rollWeapon(c, w, {}, seq({ 0 }))).toBe("a")
			expect(ArmoryLogic.rollWeapon(c, w, {}, seq({ 0.24 }))).toBe("a")
			expect(ArmoryLogic.rollWeapon(c, w, {}, seq({ 0.26 }))).toBe("b")
			expect(ArmoryLogic.rollWeapon(c, w, { b = true }, seq({ 0.9 }))).toBe("a")
			expect(ArmoryLogic.rollWeapon(c, w, { a = true, b = true }, seq({ 0.5 }))).toBe(nil)
			expect(ArmoryLogic.rollWeapon(c, { common = 0 }, {}, seq({ 0.5 }))).toBe(nil)
		end)

		it("moves only after the minimum rolls, to another spot", function()
			expect(ArmoryLogic.shouldMove(3, 4, 1, seq({ 0 }))).toBe(false)
			expect(ArmoryLogic.shouldMove(4, 4, 0.18, seq({ 0.1 }))).toBe(true)
			expect(ArmoryLogic.shouldMove(4, 4, 0.18, seq({ 0.5 }))).toBe(false)
			for _, r in { 0, 0.3, 0.6, 0.99 } do
				local n = ArmoryLogic.nextSpot(2, 4, seq({ r }))
				expect(n ~= 2 and n >= 1 and n <= 4).toBeTruthy()
			end
			expect(ArmoryLogic.nextSpot(1, 1, seq({ 0.5 }))).toBe(1)
			expect(ArmoryLogic.cycleInterval(1) > ArmoryLogic.cycleInterval(0)).toBeTruthy()
		end)

		it("box weights cover every rarity tier except the quest-only mythic tier (D-045)", function()
			for tier in WeaponConfig.RARITY :: any do
				if tier == "mythic" then
					expect((ArmoryConfig.BOX_WEIGHTS :: any)[tier]).toBeNil()
				else
					expect(((ArmoryConfig.BOX_WEIGHTS :: any)[tier] or 0) > 0).toBeTruthy()
				end
			end
		end)

		it("every real weapon has a stronger forged twin; forged and test guns cannot be forged", function()
			for _, id in WeaponConfig.ids() do
				local d = WeaponConfig.get(id) :: any
				if id == "grinder" or id == "grave_howler" then
					-- gap step 12: the Grinder power-up gun is no forged twin; FORGED only keeps it out of box and forge
					expect(WeaponConfig.forgedOf(id)).toBe(nil)
					expect(d.WALL_PRICE).toBe(0)
				elseif string.sub(id, 1, 5) == "test_" then
					expect(WeaponConfig.forgedOf(id)).toBe(nil)
				elseif d.FORGED then
					expect(WeaponConfig.forgedOf(id)).toBe(nil)
					local base = WeaponConfig.get(d.BASE_ID) :: any
					expect(base ~= nil).toBeTruthy()
					expect(d.DAMAGE).toBe(base.DAMAGE * 2)
					expect(d.WALL_PRICE).toBe(0)
					expect(d.MAG_SIZE >= base.MAG_SIZE).toBeTruthy()
				else
					local fid = WeaponConfig.forgedOf(id)
					expect(fid).toBe(id .. "_forged")
					expect(ArmoryLogic.canForge(fid)).toBe(true)
				end
			end
			expect((WeaponConfig.get("sunder_rl_forged") :: any).EXPLOSION_RADIUS).toBe(20)
			expect((WeaponConfig.get("lumen_lance_forged") :: any).PIERCE).toBe(8)
			expect((WeaponConfig.get("nightcleaver_forged") :: any).MAG_SIZE).toBe(1)
		end)
	end)
end
