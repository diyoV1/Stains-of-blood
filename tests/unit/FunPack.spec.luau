--!strict
-- Unit tests for the "fun pack" rules: ZombieVariantLogic (D-044), WeaponMath chain + Arc Caster (D-045),
-- QuestLogic (D-046), ComboLogic (D-047), PeekLogic lean sync (D-048).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local ComboConfig = require("../../implementation/shared/ComboConfig")
local ComboLogic = require("../../implementation/shared/ComboLogic")
local PeekLogic = require("../../implementation/shared/PeekLogic")
local QuestConfig = require("../../implementation/shared/QuestConfig")
local QuestLogic = require("../../implementation/shared/QuestLogic")
local WeaponConfig = require("../../implementation/shared/WeaponConfig")
local WeaponMath = require("../../implementation/shared/WeaponMath")
local ZombieVariantConfig = require("../../implementation/shared/ZombieVariantConfig")
local ZombieVariantLogic = require("../../implementation/shared/ZombieVariantLogic")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("ZombieVariantLogic", function()
		it("no specials before START_ROUND; chance grows and caps", function()
			expect(ZombieVariantLogic.chance(2, ZombieVariantConfig)).toBe(0)
			expect(ZombieVariantLogic.chance(3, ZombieVariantConfig)).toBeCloseTo(0.06, 1e-9)
			expect(ZombieVariantLogic.chance(5, ZombieVariantConfig)).toBeCloseTo(0.09, 1e-9)
			expect(ZombieVariantLogic.chance(100, ZombieVariantConfig)).toBe(ZombieVariantConfig.MAX_CHANCE)
		end)

		it("only unlocked variants are picked, by weight", function()
			expect(ZombieVariantLogic.pick(1, ZombieVariantConfig, 0, 0)).toBeNil()
			expect(ZombieVariantLogic.pick(3, ZombieVariantConfig, 0, 0.99)).toBe("sprinter") -- only one unlocked
			expect(ZombieVariantLogic.pick(3, ZombieVariantConfig, 0.5, 0)).toBeNil() -- roll above the chance
			-- round 8: weights sprinter 5, bloater 3, ironhide 2, spitter 3 (total 13)
			expect(ZombieVariantLogic.pick(8, ZombieVariantConfig, 0, 0.38)).toBe("sprinter")
			expect(ZombieVariantLogic.pick(8, ZombieVariantConfig, 0, 0.5)).toBe("bloater")
			expect(ZombieVariantLogic.pick(8, ZombieVariantConfig, 0, 0.7)).toBe("ironhide")
			expect(ZombieVariantLogic.pick(8, ZombieVariantConfig, 0, 0.9)).toBe("spitter")
			-- round 5: no spitter yet (minRound 6)
			expect(ZombieVariantLogic.pick(5, ZombieVariantConfig, 0, 0.99)).toBe("bloater")
		end)

		it("D-127 map specials appear only on their map; a robber never steals more than you have", function()
			local cfg = ZombieVariantConfig
			local seen: { [string]: boolean } = {}
			for i = 0, 99 do
				local h = ZombieVariantLogic.pick(10, cfg, 0, i / 100, "Hollowmere")
				local z = ZombieVariantLogic.pick(10, cfg, 0, i / 100, "Zone7")
				local none = ZombieVariantLogic.pick(10, cfg, 0, i / 100, nil)
				seen["h:" .. tostring(h)] = true
				seen["z:" .. tostring(z)] = true
				expect(none ~= "graverobber" and none ~= "hotone").toBe(true)
				expect(h ~= "hotone").toBe(true)
				expect(z ~= "graverobber").toBe(true)
			end
			expect(seen["h:graverobber"]).toBe(true)
			expect(seen["z:hotone"]).toBe(true)
			expect(ZombieVariantLogic.steal(40, cfg)).toBe(40)
			expect(ZombieVariantLogic.steal(5000, cfg)).toBe(cfg.STEAL_POINTS)
			expect(ZombieVariantLogic.steal(-3, cfg)).toBe(0)
		end)
		it("D-095 spitter: spits only in range, with sight, off cooldown", function()
			local c = ZombieVariantConfig
			expect(ZombieVariantLogic.canSpit(20, true, c.SPIT_COOLDOWN, c)).toBe(true)
			expect(ZombieVariantLogic.canSpit(20, false, c.SPIT_COOLDOWN, c)).toBe(false)
			expect(ZombieVariantLogic.canSpit(c.SPIT_MIN - 1, true, 99, c)).toBe(false)
			expect(ZombieVariantLogic.canSpit(c.SPIT_MAX + 1, true, 99, c)).toBe(false)
			expect(ZombieVariantLogic.canSpit(20, true, c.SPIT_COOLDOWN - 0.1, c)).toBe(false)
			expect(ZombieVariantLogic.spitFlight(1, c)).toBe(0.5)
			expect(ZombieVariantLogic.spitFlight(c.SPIT_SPEED * 2, c)).toBeCloseTo(2, 1e-9)
		end)

		it("burst damage falls off to the edge and is 0 outside", function()
			expect(ZombieVariantLogic.burstDamage(0, ZombieVariantConfig)).toBe(45)
			expect(ZombieVariantLogic.burstDamage(9, ZombieVariantConfig)).toBe(14) -- 45 x 0.3 = 13.5 -> 14
			expect(ZombieVariantLogic.burstDamage(9.01, ZombieVariantConfig)).toBe(0)
			expect(ZombieVariantLogic.burstDamage(0 / 0, ZombieVariantConfig)).toBe(0)
		end)
	end)

	describe("Arc Caster chain", function()
		it("jumps to the nearest unused zombie within the radius of the LAST victim", function()
			local cands = {
				{ id = 1, pos = { x = 10, y = 0, z = 0 } },
				{ id = 2, pos = { x = 5, y = 0, z = 0 } },
				{ id = 3, pos = { x = 50, y = 0, z = 0 } },
			}
			local order = WeaponMath.chainTargets({ x = 0, y = 0, z = 0 }, cands, 6, 5)
			expect(order).toEqual({ 2, 1 }) -- 3 is 40 studs from victim 1
			expect(WeaponMath.chainTargets({ x = 0, y = 0, z = 0 }, cands, 6, 1)).toEqual({ 2 })
			expect(WeaponMath.chainTargets({ x = 0, y = 0, z = 0 }, cands, 6, 0)).toEqual({})
		end)

		it("damage falls by CHAIN_FALLOFF per jump", function()
			local def = WeaponConfig.get("arc_caster") :: any
			expect(def ~= nil).toBeTruthy()
			expect(WeaponMath.chainDamage(def, 1)).toBe(math.floor(def.DAMAGE * def.CHAIN_FALLOFF + 0.5))
			expect(WeaponMath.chainDamage(def, 2) < WeaponMath.chainDamage(def, 1)).toBeTruthy()
		end)

		it("is quest-only (mythic, no wall price) and its forged twin jumps further", function()
			local def = WeaponConfig.get("arc_caster") :: any
			expect(def.ATTACK).toBe("chain")
			expect(def.RARITY).toBe("mythic")
			expect(WeaponConfig.priceOf("arc_caster")).toBe(0)
			local forged = WeaponConfig.get("arc_caster_forged") :: any
			expect(forged.CHAIN_JUMPS).toBe(def.CHAIN_JUMPS + 3)
			-- every other gun has no chain
			expect((WeaponConfig.get("cinder_p9") :: any).CHAIN_JUMPS).toBe(0)
		end)
	end)

	describe("QuestLogic", function()
		it("cells -> charge -> charging -> done -> one claim per player", function()
			local s = QuestLogic.new()
			expect(QuestLogic.startCharge(s)).toBeFalsy()
			expect(QuestLogic.takeCell(s, 1, 3)).toBeTruthy()
			expect(QuestLogic.takeCell(s, 1, 3)).toBeFalsy() -- already taken
			expect(QuestLogic.takeCell(s, 4, 3)).toBeFalsy() -- out of range
			QuestLogic.takeCell(s, 2, 3)
			expect(s.stage).toBe("cells")
			QuestLogic.takeCell(s, 3, 3)
			expect(s.stage).toBe("charge")
			expect(QuestLogic.claim(s, 7)).toBeFalsy()
			expect(QuestLogic.startCharge(s)).toBeTruthy()
			expect(QuestLogic.tick(s, QuestConfig.CHARGE_TIME / 2, true, QuestConfig)).toBeFalsy()
			expect(s.charge).toBeCloseTo(0.5, 1e-9)
			QuestLogic.tick(s, 4, false, QuestConfig) -- nobody near: drains at CHARGE_DRAIN
			expect(s.charge).toBeCloseTo(0.5 - 4 / QuestConfig.CHARGE_TIME * QuestConfig.CHARGE_DRAIN, 1e-9)
			expect(QuestLogic.tick(s, QuestConfig.CHARGE_TIME, true, QuestConfig)).toBeTruthy()
			expect(s.stage).toBe("done")
			expect(QuestLogic.claim(s, 7)).toBeTruthy()
			expect(QuestLogic.claim(s, 7)).toBeFalsy()
			expect(QuestLogic.claim(s, 8)).toBeTruthy()
		end)

		it("pickDistinct never repeats and stops at n", function()
			local picks = QuestLogic.pickDistinct(5, 3, function(_k: number): number
				return 1
			end)
			expect(picks).toEqual({ 1, 2, 3 })
			expect(#QuestLogic.pickDistinct(2, 3, function(k: number): number
				return k
			end)).toBe(2)
		end)
	end)

	describe("ComboLogic", function()
		local function kill(s: ComboLogic.State, now: number, shot: number, head: boolean?, hp: number?)
			return ComboLogic.onKill(s, {
				now = now,
				shotId = shot,
				headshot = head == true,
				melee = false,
				healthShare = hp or 1,
			}, ComboConfig)
		end

		it("a streak of 5 quick kills pays BLOODLUST; a pause resets it", function()
			local s = ComboLogic.new()
			for i = 1, 4 do
				expect(#kill(s, i, i)).toBe(0)
			end
			local r = kill(s, 5, 5)
			expect(r[1].label).toBe("BLOODLUST")
			expect(r[1].bonus).toBe(50)
			kill(s, 20, 6) -- 15 s later
			expect(s.streak).toBe(1)
		end)

		it("multi-kill: extra kills by the same shot", function()
			local s = ComboLogic.new()
			kill(s, 0, 42)
			local r = kill(s, 0, 42)
			expect(r[1].label).toBe("DOUBLE KILL")
			expect(r[1].bonus).toBe(ComboConfig.MULTI_BONUS_PER_EXTRA)
			r = kill(s, 0, 42)
			expect(r[1].label).toBe("TRIPLE KILL")
			kill(s, 0, 42)
			r = kill(s, 0, 42)
			-- the 5th kill of the streak also hits BLOODLUST, listed first
			expect(r[1].label).toBe("BLOODLUST")
			expect(r[2].label).toBe(ComboConfig.MULTI_LABEL_MAX)
		end)

		it("3 headshot kills in a row = DEADEYE; a body kill resets", function()
			local s = ComboLogic.new()
			kill(s, 0, 1, true)
			kill(s, 10, 2, false)
			kill(s, 20, 3, true)
			kill(s, 30, 4, true)
			local r = kill(s, 40, 5, true)
			expect(r[1].label).toBe("DEADEYE")
		end)

		it("close call at low health, with a cooldown; reset clears the streak", function()
			local s = ComboLogic.new()
			local r = kill(s, 0, 1, false, 0.2)
			expect(r[1].label).toBe("CLOSE CALL")
			expect(#kill(s, 1, 2, false, 0.2)).toBe(0) -- cooldown
			ComboLogic.reset(s)
			expect(s.streak).toBe(0)
		end)
	end)

	describe("PeekLogic lean sync", function()
		it("quantizes to whole steps and rejects bad client values", function()
			expect(PeekLogic.quantize(0.54, 10)).toBe(5)
			expect(PeekLogic.quantize(-1.5, 10)).toBe(-10)
			expect(PeekLogic.quantize(0 / 0, 10)).toBe(0)
			expect(PeekLogic.sanitize(7, 10)).toBe(7)
			expect(PeekLogic.sanitize(11, 10)).toBeNil()
			expect(PeekLogic.sanitize(0.5, 10)).toBeNil()
			expect(PeekLogic.sanitize(0 / 0, 10)).toBeNil()
			expect(PeekLogic.sanitize("3", 10)).toBeNil()
			expect(PeekLogic.sanitize(math.huge, 10)).toBeNil()
		end)
	end)
end
