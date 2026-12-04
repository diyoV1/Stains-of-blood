--!strict
-- Unit tests for implementation/shared/PowerupLogic.luau + PowerupConfig (D-043; research/zombies/powerups.md).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local PowerupConfig = require("../../implementation/shared/PowerupConfig")
local PowerupLogic = require("../../implementation/shared/PowerupLogic")

local function noShuffle(_list: { string }) end

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("PowerupLogic", function()
		it("researched values (S01 _zm_powerups.gsc)", function()
			expect(PowerupConfig.DROP_INCREMENT).toBe(2000)
			expect(PowerupConfig.INCREMENT_GROWTH).toBe(1.14)
			expect(PowerupConfig.MAX_PER_ROUND).toBe(4)
			expect(PowerupConfig.DURATION).toBe(30)
			expect(PowerupConfig.NUKE_POINTS).toBe(400)
			expect(PowerupConfig.CARPENTER_POINTS).toBe(200)
			expect(PowerupConfig.DOUBLE_POINTS_SCALAR).toBe(2)
		end)

		it("first threshold = players x start points + 2000, then grows x1.14", function()
			local s = PowerupLogic.newDropState(2, 500, PowerupConfig)
			expect(s.scoreToDrop).toBe(3000)
			expect(PowerupLogic.updateScore(s, 3000, PowerupConfig)).toBeFalsy() -- needs strictly more
			expect(PowerupLogic.updateScore(s, 3001, PowerupConfig)).toBeTruthy()
			expect(s.dropItem).toBeTruthy()
			expect(s.increment).toBeCloseTo(2280, 1e-6)
			expect(s.scoreToDrop).toBeCloseTo(3001 + 2280, 1e-6)
		end)

		it("3 % of kills drop without the flag; the rest need it", function()
			local s = PowerupLogic.newDropState(1, 500, PowerupConfig)
			local drop, why = PowerupLogic.wantsDrop(s, PowerupConfig, 0.0)
			expect(drop).toBeTruthy()
			expect(why).toBe("random")
			drop, why = PowerupLogic.wantsDrop(s, PowerupConfig, 0.029)
			expect(why).toBe("random")
			drop, why = PowerupLogic.wantsDrop(s, PowerupConfig, 0.03)
			expect(drop).toBeFalsy()
			expect(why).toBe("no_flag")
			s.dropItem = true
			drop, why = PowerupLogic.wantsDrop(s, PowerupConfig, 0.5)
			expect(drop).toBeTruthy()
			expect(why).toBe("score")
		end)

		it("committing lowers the flag; 4 per round, reset on round start", function()
			local s = PowerupLogic.newDropState(1, 500, PowerupConfig)
			s.dropItem = true
			PowerupLogic.commitDrop(s)
			expect(s.dropItem).toBeFalsy()
			for _ = 1, 3 do
				PowerupLogic.commitDrop(s)
			end
			local drop, why = PowerupLogic.wantsDrop(s, PowerupConfig, 0)
			expect(drop).toBeFalsy()
			expect(why).toBe("cap")
			PowerupLogic.roundStart(s)
			drop = PowerupLogic.wantsDrop(s, PowerupConfig, 0)
			expect(drop).toBeTruthy()
		end)

		it("bag walks every id, skips disallowed ones and wraps", function()
			local bag = PowerupLogic.newBag({ "a", "b", "c" }, noShuffle)
			local function all(_id: string): boolean
				return true
			end
			expect(PowerupLogic.nextFromBag(bag, all, noShuffle)).toBe("a")
			expect(PowerupLogic.nextFromBag(bag, function(id: string): boolean
				return id ~= "b"
			end, noShuffle)).toBe("c")
			expect(PowerupLogic.nextFromBag(bag, all, noShuffle)).toBe("a")
			expect(PowerupLogic.nextFromBag(bag, function(_id: string): boolean
				return false
			end, noShuffle)).toBeNil()
		end)

		it("26.5 s on the ground: solid 15 s, then blinks", function()
			expect(PowerupLogic.lifetime(PowerupConfig)).toBeCloseTo(26.5, 1e-9)
			local v, gone = PowerupLogic.visibleAt(10, PowerupConfig)
			expect(v).toBeTruthy()
			expect(gone).toBeFalsy()
			v = PowerupLogic.visibleAt(15.2, PowerupConfig) -- blink 0: shown
			expect(v).toBeTruthy()
			v = PowerupLogic.visibleAt(15.7, PowerupConfig) -- blink 1: hidden
			expect(v).toBeFalsy()
			v, gone = PowerupLogic.visibleAt(26.6, PowerupConfig)
			expect(v).toBeFalsy()
			expect(gone).toBeTruthy()
		end)

		it("timed power-ups reset to 30 s instead of stacking; scalar x2 only while running", function()
			expect(PowerupLogic.timerEnd(100, 0, PowerupConfig)).toBe(130)
			expect(PowerupLogic.timerEnd(100, 120, PowerupConfig)).toBe(130)
			expect(PowerupLogic.pointScalar(100, 130, PowerupConfig)).toBe(2)
			expect(PowerupLogic.pointScalar(131, 130, PowerupConfig)).toBe(1)
		end)

		it("Rebuild needs 5 torn-down windows", function()
			expect(PowerupLogic.carpenterAllowed(4, PowerupConfig)).toBeFalsy()
			expect(PowerupLogic.carpenterAllowed(5, PowerupConfig)).toBeTruthy()
		end)

		it("every power-up has a name, a short tag and a colour", function()
			for _, id in PowerupConfig.ORDER do
				local def = PowerupConfig.POWERUPS[id]
				expect(def ~= nil).toBeTruthy()
				expect(#def.short > 0).toBeTruthy()
				expect(#def.color).toBe(3)
			end
		end)
	end)
end
