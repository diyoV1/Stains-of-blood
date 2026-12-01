--!strict
-- Unit tests for implementation/shared/RoundFormulas.luau against the oracle tests/reference-model/bo3_formulas.py.
-- Expected values come from the generated fixture (fixtures/RoundFormulasExpected.luau), not hand-typed numbers,
-- except for a few spot checks that mirror values printed by the oracle itself.

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local Config = require("../../implementation/shared/Config")
local RoundFormulas = require("../../implementation/shared/RoundFormulas")
local Expected = require("./fixtures/RoundFormulasExpected")

local F = RoundFormulas.new(Config)

-- Rounds the agent brief / evidence standard requires explicitly (luau-developer evidence standards).
local CHECK_ROUNDS = { 1, 2, 5, 6, 9, 10, 11, 30, 60, 100 }

local function assertNoMismatches(expect: any, list: { string })
	if #list > 0 then
		local shown = {}
		for i = 1, math.min(#list, 10) do
			shown[i] = list[i]
		end
		error(string.format("%d mismatch(es), first: %s", #list, table.concat(shown, "; ")), 2)
	end
	expect(#list).toBe(0)
end

local function expectError(expect: any, fn: () -> ())
	local ok = pcall(fn)
	expect(ok).toBeFalsy()
end

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("RoundFormulas fixture", function()
		it("covers the expected range", function()
			expect(#Expected.health).toBe(Expected.maxRound)
			expect(#Expected.counts).toBe(Expected.maxRound)
			expect(#Expected.spawnDelay).toBe(Expected.maxRound)
			expect(#Expected.speedRange).toBe(Expected.maxRoundCompleted + 1)
			expect(#Expected.speedClass).toBe(Expected.maxRoll + 1)
			expect(Expected.maxRound >= 100).toBeTruthy()
		end)
	end)

	describe("zombieHealth", function()
		it("matches the oracle for every fixture round (1..maxRound)", function()
			local bad: { string } = {}
			for round = 1, Expected.maxRound do
				local got = F.zombieHealth(round)
				if got ~= Expected.health[round] then
					table.insert(bad, string.format("R%d got %s want %s", round, tostring(got), Expected.health[round]))
				end
			end
			assertNoMismatches(expect, bad)
		end)

		it("spot checks the evidence-standard rounds", function()
			for _, round in CHECK_ROUNDS do
				expect(F.zombieHealth(round)).toBe(Expected.health[round])
			end
			-- Printed by the oracle's sample table.
			expect(F.zombieHealth(10)).toBe(1045)
			expect(F.zombieHealth(20)).toBe(2701)
			expect(F.zombieHealth(100)).toBe(5525295)
		end)

		it("always returns integers", function()
			for round = 1, Expected.maxRound do
				expect(F.zombieHealth(round) % 1).toBe(0)
			end
		end)

		it("UQ-001: truncates each step, so R11+ sits below the community chart (R1-R10 equal)", function()
			for round, community in Expected.communityHealth do
				local got = F.zombieHealth(round)
				if round <= 10 then
					expect(got).toBe(community)
				else
					expect(got < community).toBeTruthy()
					expect((community - got) / community < 0.01).toBeTruthy()
				end
			end
		end)

		it("UQ-003: keeps the previous value once the next step would overflow int32 (R162+)", function()
			expect(F.zombieHealth(162)).toBe(F.zombieHealth(163))
			expect(F.zombieHealth(162)).toBe(F.zombieHealth(500))
			expect(F.zombieHealth(161) < F.zombieHealth(162)).toBeTruthy()
			expect(F.zombieHealth(162) <= Config.ZOMBIE_HEALTH_OVERFLOW_LIMIT).toBeTruthy()
			expect(F.zombieHealth(162)).toBe(Expected.health[162])
			expect(F.zombieHealth(200)).toBe(Expected.health[200])
		end)

		it("rejects invalid rounds", function()
			expectError(expect, function()
				F.zombieHealth(0)
			end)
			expectError(expect, function()
				F.zombieHealth(1.5)
			end)
			expectError(expect, function()
				F.zombieHealth(0 / 0)
			end)
			expectError(expect, function()
				F.zombieHealth(math.huge)
			end)
		end)
	end)

	describe("zombieCount", function()
		it("matches the oracle for rounds 1..maxRound and 1-4 players", function()
			local bad: { string } = {}
			for round = 1, Expected.maxRound do
				for players = 1, 4 do
					local got = F.zombieCount(round, players)
					local want = Expected.counts[round][players]
					if got ~= want then
						table.insert(bad, string.format("R%d %dp got %s want %d", round, players, tostring(got), want))
					end
				end
			end
			assertNoMismatches(expect, bad)
		end)

		it("spot checks the evidence-standard rounds", function()
			for _, round in CHECK_ROUNDS do
				for players = 1, 4 do
					expect(F.zombieCount(round, players)).toBe(Expected.counts[round][players])
				end
			end
			-- Printed by the oracle's sample table.
			expect(F.zombieCount(1, 1)).toBe(6)
			expect(F.zombieCount(1, 4)).toBe(10)
			expect(F.zombieCount(100, 4)).toBe(5424)
		end)

		it("UQ-002: follows the script form, one above the community closed form at exact-integer rounds", function()
			expect(#Expected.countClosedFormDiffs > 0).toBeTruthy()
			for _, row in Expected.countClosedFormDiffs do
				local round, players, closedForm = row[1], row[2], row[3]
				expect(F.zombieCount(round, players)).toBe(closedForm + 1)
			end
			expect(F.zombieCount(30, 1)).toBe(105)
		end)

		it("rejects invalid player counts and rounds", function()
			for _, players in { 0, 5, 1.5, -1, 0 / 0 } do
				expectError(expect, function()
					F.zombieCount(1, players)
				end)
			end
			expectError(expect, function()
				F.zombieCount(0, 1)
			end)
		end)
	end)

	describe("spawnDelay", function()
		it("matches the oracle exactly (float64) for rounds 1..maxRound and 1-4 players", function()
			local bad: { string } = {}
			for round = 1, Expected.maxRound do
				for players = 1, 4 do
					local got = F.spawnDelay(round, players)
					local want = Expected.spawnDelay[round][players]
					if got ~= want then
						table.insert(bad, string.format("R%d %dp got %.17g want %.17g", round, players, got, want))
					end
				end
			end
			assertNoMismatches(expect, bad)
		end)

		it("spot checks the evidence-standard rounds", function()
			for _, round in CHECK_ROUNDS do
				for players = 1, 4 do
					expect(F.spawnDelay(round, players)).toBe(Expected.spawnDelay[round][players])
				end
			end
			expect(F.spawnDelay(1, 1)).toBe(2.0)
			expect(F.spawnDelay(1, 4)).toBe(0.67)
		end)

		it("never goes below the minimum and treats rounds above 60 as 60", function()
			for players = 1, 4 do
				expect(F.spawnDelay(61, players)).toBe(F.spawnDelay(60, players))
				expect(F.spawnDelay(1000, players)).toBe(F.spawnDelay(60, players))
				for round = 1, Expected.maxRound do
					expect(F.spawnDelay(round, players)).toBeGreaterThanOrEqual(Config.ZOMBIE_SPAWN_DELAY_MIN)
				end
			end
		end)

		it("rejects invalid inputs", function()
			expectError(expect, function()
				F.spawnDelay(1, 5)
			end)
			expectError(expect, function()
				F.spawnDelay(0, 1)
			end)
		end)
	end)

	describe("movement speed", function()
		it("moveSpeedRollRange matches the oracle for roundCompleted 0..maxRoundCompleted", function()
			for roundCompleted = 0, Expected.maxRoundCompleted do
				local lo, hi = F.moveSpeedRollRange(roundCompleted)
				local want = Expected.speedRange[roundCompleted + 1]
				expect(lo).toBe(want[1])
				expect(hi).toBe(want[2])
			end
		end)

		it("classifySpeed matches the oracle for rolls 0..maxRoll", function()
			for roll = 0, Expected.maxRoll do
				expect(F.classifySpeed(roll)).toBe(Expected.speedClass[roll + 1])
			end
			expect(F.classifySpeed(10000)).toBe("sprint")
		end)

		it("moveSpeedRollRangeForRound uses the previous round's base, and [1, 36) in round 1", function()
			local lo1, hi1 = F.moveSpeedRollRangeForRound(1)
			expect(lo1).toBe(Config.ZOMBIE_MOVE_SPEED_ROUND_ONE)
			expect(hi1).toBe(Config.ZOMBIE_MOVE_SPEED_ROUND_ONE + Config.ZOMBIE_MOVE_SPEED_ROLL_SPAN)
			for round = 2, Expected.maxRoundCompleted + 1 do
				local lo, hi = F.moveSpeedRollRangeForRound(round)
				local want = Expected.speedRange[round] -- index = (round - 1) completed + 1
				expect(lo).toBe(want[1])
				expect(hi).toBe(want[2])
			end
		end)

		it("round 1 is all walkers under both the oracle's [0, 35) and the init value [1, 36)", function()
			local lo, hi = F.moveSpeedRollRangeForRound(1)
			for roll = lo, hi - 1 do
				expect(F.classifySpeed(roll)).toBe("walk")
			end
			local oLo, oHi = F.moveSpeedRollRange(0)
			for roll = oLo, oHi - 1 do
				expect(F.classifySpeed(roll)).toBe("walk")
			end
		end)

		it("every possible roll is sprint from round 19 (range starts above 70), not before", function()
			local lo18 = F.moveSpeedRollRangeForRound(18)
			expect(F.classifySpeed(lo18)).toBe("run")
			for round = 19, 60 do
				local lo = F.moveSpeedRollRangeForRound(round)
				expect(F.classifySpeed(lo)).toBe("sprint")
			end
		end)

		it("rollSpeedTier passes the inclusive bounds [min, max - 1] to the generator", function()
			local seenMin, seenMax = -1, -1
			local function lowest(min: number, max: number): number
				seenMin, seenMax = min, max
				return min
			end
			local function highest(_min: number, max: number): number
				return max
			end
			expect(F.rollSpeedTier(1, lowest)).toBe("walk")
			expect(seenMin).toBe(1)
			expect(seenMax).toBe(35)
			expect(F.rollSpeedTier(1, highest)).toBe("walk")
			-- Round 10: base = 9 * 4 = 36 -> [36, 70]: all run.
			expect(F.rollSpeedTier(10, lowest)).toBe("run")
			expect(seenMin).toBe(36)
			expect(seenMax).toBe(70)
			expect(F.rollSpeedTier(10, highest)).toBe("run")
			-- Round 11: base 40 -> [40, 74]: run or sprint.
			expect(F.rollSpeedTier(11, lowest)).toBe("run")
			expect(F.rollSpeedTier(11, highest)).toBe("sprint")
		end)

		it("rollSpeedTier rejects a generator that returns out-of-range or non-integer values", function()
			expectError(expect, function()
				F.rollSpeedTier(5, function(_min: number, max: number): number
					return max + 1
				end)
			end)
			expectError(expect, function()
				F.rollSpeedTier(5, function(min: number, _max: number): number
					return min + 0.5
				end)
			end)
		end)

		it("isLastZombieSprintRound is true for rounds 4-9 only", function()
			for round = 1, 30 do
				expect(F.isLastZombieSprintRound(round)).toBe(round >= 4 and round <= 9)
			end
		end)

		it("rejects invalid rounds", function()
			expectError(expect, function()
				F.moveSpeedRollRange(-1)
			end)
			expectError(expect, function()
				F.moveSpeedRollRangeForRound(0)
			end)
			expectError(expect, function()
				F.classifySpeed(0 / 0)
			end)
		end)
	end)
end
