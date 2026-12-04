--!strict
-- Unit tests for implementation/shared/ZombieAILogic.luau (target choice, steering, sprint rule, melee timer,
-- stuck detector, window entry stages).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local Config = require("../../implementation/shared/Config")
local Logic = require("../../implementation/shared/ZombieAILogic")
local RoundFormulas = require("../../implementation/shared/RoundFormulas")

local sprintParams: Logic.SprintParams = {
	minRound = Config.ZOMBIE_LAST_SPRINT_MIN_ROUND,
	maxRound = Config.ZOMBIE_LAST_SPRINT_MAX_ROUND,
	remainingMax = Config.ZOMBIE_LAST_SPRINT_REMAINING_MAX,
}
local melee: Logic.MeleeParams = { range = 4.5, windup = 0.5, cooldown = 1.5 }
local stuckParams: Logic.StuckParams = { distance = 1, repathAfter = 3, despawnAfter = 12 }

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("ZombieAILogic.nearestTarget", function()
		it("returns nil for no candidates", function()
			local i, d = Logic.nearestTarget(0, 0, 0, {})
			expect(i).toBeNil()
			expect(d).toBe(math.huge)
		end)

		it("picks the nearest by straight-line distance", function()
			local i, d = Logic.nearestTarget(0, 0, 0, {
				{ x = 10, y = 0, z = 0 },
				{ x = 3, y = 4, z = 0 },
				{ x = 0, y = 0, z = 6 },
			})
			expect(i).toBe(2)
			expect(d).toBe(5)
		end)

		it("breaks ties toward the earlier candidate", function()
			local i = Logic.nearestTarget(0, 0, 0, { { x = 2, y = 0, z = 0 }, { x = -2, y = 0, z = 0 } })
			expect(i).toBe(1)
		end)
	end)

	describe("ZombieAILogic steering", function()
		it("classifies follow / exhausted / noPath", function()
			expect(Logic.steerMode(false, 1, 0)).toBe("noPath")
			expect(Logic.steerMode(true, 2, 5)).toBe("follow")
			expect(Logic.steerMode(true, 5, 5)).toBe("follow")
			expect(Logic.steerMode(true, 6, 5)).toBe("exhausted")
		end)

		it("does not force a repath with line of sight when direct steering is preferred", function()
			expect(Logic.exhaustedNeedsRepath(true, true)).toBeFalsy()
			expect(Logic.exhaustedNeedsRepath(false, true)).toBeTruthy()
			expect(Logic.exhaustedNeedsRepath(true, false)).toBeTruthy()
			expect(Logic.exhaustedNeedsRepath(false, false)).toBeTruthy()
		end)
	end)

	describe("ZombieAILogic last-zombie sprint (UQ-027 provisional)", function()
		it("applies only in rounds 4-9 with at most 4 left to spawn", function()
			expect(Logic.shouldForceSprint(3, 0, sprintParams)).toBeFalsy()
			expect(Logic.shouldForceSprint(4, 4, sprintParams)).toBeTruthy()
			expect(Logic.shouldForceSprint(4, 5, sprintParams)).toBeFalsy()
			expect(Logic.shouldForceSprint(9, 0, sprintParams)).toBeTruthy()
			expect(Logic.shouldForceSprint(10, 0, sprintParams)).toBeFalsy()
			-- only the LAST zombie sprints (S01 zombie_speed_up)
			expect(Logic.shouldForceSprint(5, 0, sprintParams, 1)).toBeTruthy()
			expect(Logic.shouldForceSprint(5, 0, sprintParams, 3)).toBeFalsy()
			expect(Logic.shouldForceSprint(5, 0, sprintParams, 0)).toBeFalsy()
		end)

		it("agrees with the RoundFormulas round window for rounds 1-12", function()
			local f = RoundFormulas.new(Config)
			for round = 1, 12 do
				expect(Logic.shouldForceSprint(round, 0, sprintParams)).toBe(f.isLastZombieSprintRound(round))
			end
		end)

		it("forced sprint overrides the rolled tier", function()
			expect(Logic.effectiveTier("walk", true)).toBe("sprint")
			expect(Logic.effectiveTier("run", false)).toBe("run")
		end)
	end)

	describe("ZombieAILogic.meleeStep", function()
		it("arms a windup on entering range, hits, then waits the cooldown", function()
			local fire, ready = Logic.meleeStep(true, 10, nil, melee)
			expect(fire).toBeFalsy()
			expect(ready).toBe(10.5)
			fire, ready = Logic.meleeStep(true, 10.4, ready, melee)
			expect(fire).toBeFalsy()
			expect(ready).toBe(10.5)
			fire, ready = Logic.meleeStep(true, 10.5, ready, melee)
			expect(fire).toBeTruthy()
			expect(ready).toBe(12)
			fire, ready = Logic.meleeStep(true, 11.9, ready, melee)
			expect(fire).toBeFalsy()
		end)

		it("clears the timer when out of range", function()
			local fire, ready = Logic.meleeStep(false, 5, 6, melee)
			expect(fire).toBeFalsy()
			expect(ready).toBeNil()
		end)
	end)

	describe("ZombieAILogic stuck detector", function()
		it("repaths once, then despawns", function()
			local s = Logic.newStuck(0, 0, 0)
			expect(Logic.stepStuck(s, 0.2, 0, 2.9, stuckParams)).toBe("ok")
			expect(Logic.stepStuck(s, 0.2, 0, 3, stuckParams)).toBe("repath")
			expect(Logic.stepStuck(s, 0.2, 0, 4, stuckParams)).toBe("ok")
			expect(Logic.stepStuck(s, 0.2, 0, 12, stuckParams)).toBe("despawn")
		end)

		it("progress resets the window", function()
			local s = Logic.newStuck(0, 0, 0)
			expect(Logic.stepStuck(s, 0, 0, 3, stuckParams)).toBe("repath")
			expect(Logic.stepStuck(s, 5, 0, 4, stuckParams)).toBe("ok")
			expect(Logic.stepStuck(s, 5, 0, 6.9, stuckParams)).toBe("ok")
			expect(Logic.stepStuck(s, 5, 0, 7, stuckParams)).toBe("repath")
		end)
	end)

	describe("ZombieAILogic.advanceEntry", function()
		it("moves approach -> through -> done by distance", function()
			expect(Logic.advanceEntry("approach", 5, 2.5)).toBe("approach")
			expect(Logic.advanceEntry("approach", 2.5, 2.5)).toBe("through")
			expect(Logic.advanceEntry("through", 3, 2.5)).toBe("through")
			expect(Logic.advanceEntry("through", 1, 2.5)).toBe("done")
			expect(Logic.advanceEntry("done", 0, 2.5)).toBe("done")
		end)
	end)

	describe("ZombieAI Config values", function()
		it("speed tiers follow the D-014 ratios to the player speeds", function()
			expect(Config.ZOMBIE_WALK_SPEED).toBeCloseTo(0.45 * Config.PLAYER_WALK_SPEED, 1e-9)
			expect(Config.ZOMBIE_RUN_SPEED).toBeCloseTo(0.95 * Config.PLAYER_WALK_SPEED, 1e-9)
			expect(Config.ZOMBIE_SPRINT_SPEED).toBeCloseTo(0.92 * Config.PLAYER_SPRINT_SPEED, 1e-9)
			expect(Config.ZOMBIE_WALK_SPEED).toBeCloseTo(7.2, 1e-9)
			expect(Config.ZOMBIE_RUN_SPEED).toBeCloseTo(15.2, 1e-9)
			expect(Config.ZOMBIE_SPRINT_SPEED).toBeCloseTo(22.08, 1e-9)
		end)

		it("speed tiers are ordered and below the matching player speed", function()
			expect(Config.ZOMBIE_WALK_SPEED < Config.ZOMBIE_RUN_SPEED).toBeTruthy()
			expect(Config.ZOMBIE_RUN_SPEED < Config.ZOMBIE_SPRINT_SPEED).toBeTruthy()
			expect(Config.ZOMBIE_RUN_SPEED < Config.PLAYER_WALK_SPEED).toBeTruthy()
			expect(Config.ZOMBIE_SPRINT_SPEED < Config.PLAYER_SPRINT_SPEED).toBeTruthy()
		end)

		it("path start budget follows the benchmark formula for the alive cap", function()
			local n = math.ceil(Config.ZOMBIE_AI_LIMIT / (Config.ZOMBIE_PATH_INTERVAL * Config.ZOMBIE_AI_TICK_HZ)) + 2
			expect(Config.ZOMBIE_PATH_MAX_STARTS_PER_TICK).toBe(n)
		end)
	end)
end
