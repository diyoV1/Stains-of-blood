--!strict
-- D-040 boss rules (BossLogic + BossConfig).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local BossConfig = require("../../implementation/shared/BossConfig")
local BossLogic = require("../../implementation/shared/BossLogic")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("BossLogic", function()
		it("final round 25 (owner choice) and sane numbers", function()
			expect(BossConfig.FINAL_ROUND).toBe(25)
			expect(BossConfig.SLAM_RADIUS > 0 and BossConfig.SLAM_WINDUP > 0).toBeTruthy()
			expect(BossConfig.ENRAGE_AT > 0 and BossConfig.ENRAGE_AT < 1).toBeTruthy()
			expect(BossConfig.HORDE_SHARE > 0 and BossConfig.HORDE_SHARE <= 1).toBeTruthy()
			expect(table.isfrozen(BossConfig)).toBeTruthy()
		end)

		it("health scales with the round's zombie health and the player count", function()
			local solo = BossLogic.health(BossConfig, 1000, 1)
			expect(solo).toBe(1000 * BossConfig.HEALTH_MULT)
			expect(BossLogic.health(BossConfig, 1000, 4)).toBe(
				math.floor(1000 * BossConfig.HEALTH_MULT * (1 + 3 * BossConfig.HEALTH_PER_EXTRA_PLAYER) + 0.5)
			)
			expect(BossLogic.health(BossConfig, 1000, 0)).toBe(solo)
		end)

		it("enrages at or below the threshold; slams faster when enraged", function()
			expect(BossLogic.enraged(BossConfig, 100, 100)).toBe(false)
			expect(BossLogic.enraged(BossConfig, 50, 100)).toBe(true)
			expect(BossLogic.enraged(BossConfig, 1, 0)).toBe(false)
			expect(BossLogic.slamInterval(BossConfig, true) < BossLogic.slamInterval(BossConfig, false)).toBeTruthy()
		end)

		it("slam damage falls to the edge multiplier and is 0 outside", function()
			expect(BossLogic.slamDamage(BossConfig, 0)).toBe(BossConfig.SLAM_DAMAGE)
			expect(BossLogic.slamDamage(BossConfig, BossConfig.SLAM_RADIUS)).toBe(
				math.floor(BossConfig.SLAM_DAMAGE * BossConfig.SLAM_EDGE_MULT + 0.5)
			)
			expect(BossLogic.slamDamage(BossConfig, BossConfig.SLAM_RADIUS + 0.01)).toBe(0)
			expect(BossLogic.slamDamage(BossConfig, 0 / 0)).toBe(0)
		end)

		it("vote: restart needs a strict majority, ties keep going", function()
			expect(BossLogic.voteResult(0, 0)).toBe("continue")
			expect(BossLogic.voteResult(1, 1)).toBe("continue")
			expect(BossLogic.voteResult(1, 2)).toBe("restart")
			expect(BossLogic.voteResult(3, 0)).toBe("continue")
		end)
	end)
end
