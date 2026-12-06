--!strict
-- Unit tests for implementation/shared/AdrenalineLogic.luau + AdrenalineConfig (architecture/adrenaline.md, D-021).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local AdrenalineConfig = require("../../implementation/shared/AdrenalineConfig")
local AdrenalineLogic = require("../../implementation/shared/AdrenalineLogic")

local C = AdrenalineConfig
local L = AdrenalineLogic.new(C)

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("AdrenalineLogic", function()
		it("starts with START_COUNT (clamped to MAX_CARRIED) and no phase", function()
			local s = L.initial()
			expect(s.count).toBe(math.min(C.START_COUNT, C.MAX_CARRIED))
			expect(L.phaseAt(s, 100)).toBeNil()
			expect(L.initial(99).count).toBe(C.MAX_CARRIED)
		end)

		it("phases run Inject -> Boost -> Crash -> none at the configured times", function()
			local s = L.use(L.initial(), 10)
			expect(s.count).toBe(math.min(C.START_COUNT, C.MAX_CARRIED) - 1)
			local p, e = L.phaseAt(s, 10)
			expect(p).toBe("Inject")
			expect(e).toBeCloseTo(10 + C.INJECT_TIME)
			expect((L.phaseAt(s, 10 + C.INJECT_TIME + 0.01))).toBe("Boost")
			expect((L.phaseAt(s, 10 + C.INJECT_TIME + C.BOOST_TIME + 0.01))).toBe("Crash")
			expect(L.phaseAt(s, 10 + C.INJECT_TIME + C.BOOST_TIME + C.CRASH_TIME + 0.01)).toBeNil()
		end)

		it("multipliers: boost faster with more stamina, crash slower, otherwise 1", function()
			expect(L.speedMult("Boost")).toBe(C.BOOST_SPEED_MULT)
			expect(L.speedMult("Crash")).toBe(C.CRASH_SPEED_MULT)
			expect(L.speedMult("Inject")).toBe(1)
			expect(L.speedMult(nil)).toBe(1)
			expect(L.staminaMult("Boost")).toBe(C.BOOST_STAMINA_MULT)
			expect(L.staminaMult("Crash")).toBe(1)
			expect(C.BOOST_SPEED_MULT > 1 and C.CRASH_SPEED_MULT < 1).toBeTruthy()
		end)

		it("canUse: dead, rate, empty, cooldown and active phase are refused", function()
			local s = L.initial()
			expect((L.canUse(s, 0, true))).toBeTruthy()
			local _, r1 = L.canUse(s, 0, false)
			expect(r1).toBe("dead")
			local rated = table.clone(s)
			rated.lastRequest = 0
			local _, r2 = L.canUse(rated, C.USE_MIN_INTERVAL / 2, true)
			expect(r2).toBe("rate")
			local empty = table.clone(s)
			empty.count = 0
			local _, r3 = L.canUse(empty, 0, true)
			expect(r3).toBe("empty")
			local used = L.use(s, 0)
			local _, r4 = L.canUse(used, 1, true)
			expect(r4).toBe("cooldown")
			expect((L.canUse(used, C.COOLDOWN + 0.01, true))).toBeTruthy()
		end)

		it("cooldown is longer than the whole effect, so a phase is never re-entered while active", function()
			expect(C.COOLDOWN >= C.INJECT_TIME + C.BOOST_TIME + C.CRASH_TIME).toBeTruthy()
		end)

		it("heal: HEAL up to max health, nothing when dead or invalid", function()
			expect(L.healAmount(20, 100)).toBe(C.HEAL)
			expect(L.healAmount(90, 100)).toBe(10)
			expect(L.healAmount(100, 100)).toBe(0)
			expect(L.healAmount(0, 100)).toBe(0)
			expect(L.healAmount(0 / 0, 100)).toBe(0)
		end)

		it("addCount clamps to 0..MAX_CARRIED", function()
			local s = L.initial(0)
			expect(L.addCount(s, 5).count).toBe(C.MAX_CARRIED)
			expect(L.addCount(s, -5).count).toBe(0)
		end)

		it("config is frozen with empty sound slots and key G", function()
			expect(table.isfrozen(C)).toBeTruthy()
			expect(C.KEY).toBe("G")
			expect(string.sub(C.SOUND_INJECT, 1, 13)).toBe("rbxassetid://")
			expect(string.sub(C.SOUND_HEARTBEAT, 1, 13)).toBe("rbxassetid://")
		end)
	end)
end
