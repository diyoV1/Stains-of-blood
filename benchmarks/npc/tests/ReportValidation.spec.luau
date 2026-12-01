--!strict
-- Lune unit tests for src/server/ReportValidation.luau (BenchClientReport validation, spec §5 and
-- test plan item 4: wrong types, NaN/inf, huge numbers, wrong RunId, oversized strings, rate limit).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../../../tests/TestHarness")
local ReportValidation = require("../src/server/ReportValidation")

local LIMITS = { runId = "M5", runIdMaxLength = 16, maxNumber = 100000 }

local function args(...: any): ({ any }, number)
	local packed = table.pack(...)
	return packed, packed.n
end

local function check(...: any): (any, string?)
	local a, n = args(...)
	return ReportValidation.validate(LIMITS, a, n)
end

-- The runner passes in its harness instance (avoids relying on module-cache identity).
return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("ReportValidation.validate", function()
		it("accepts a well-formed report", function()
			local report, reason = check("M5", 60, 45.5, 40, 12.5, 30, 900)
			expect(reason).toBeNil()
			expect(report).toEqual({
				fpsAvg = 60,
				fpsMin = 45.5,
				fpsLow1 = 40,
				recvKbps = 12.5,
				physRecvKbps = 30,
				memMb = 900,
			})
		end)

		it("rejects a wrong argument count, including trailing nils", function()
			expect(check("M5", 60, 45, 40, 12, 30)).toBeNil()
			expect(check("M5", 60, 45, 40, 12, 30, 900, 1)).toBeNil()
			expect(check("M5", 60, 45, 40, 12, 30, 900, nil)).toBeNil()
		end)

		it("rejects wrong types", function()
			expect(check(5, 60, 45, 40, 12, 30, 900)).toBeNil()
			expect(check("M5", "60", 45, 40, 12, 30, 900)).toBeNil()
			expect(check("M5", 60, 45, 40, 12, 30, {})).toBeNil()
			expect(check("M5", 60, nil, 40, 12, 30, 900)).toBeNil()
		end)

		it("rejects NaN, +inf, -inf, negatives and numbers above 100000", function()
			expect(check("M5", 0 / 0, 45, 40, 12, 30, 900)).toBeNil()
			expect(check("M5", 60, math.huge, 40, 12, 30, 900)).toBeNil()
			expect(check("M5", 60, 45, -math.huge, 12, 30, 900)).toBeNil()
			expect(check("M5", 60, 45, 40, -1, 30, 900)).toBeNil()
			expect(check("M5", 60, 45, 40, 12, 100000.5, 900)).toBeNil()
			expect(check("M5", 60, 45, 40, 12, 30, 100000)).toBeTruthy() -- boundary is inclusive
		end)

		it("rejects a wrong, empty or oversized RunId", function()
			expect(check("M6", 60, 45, 40, 12, 30, 900)).toBeNil()
			expect(check("", 60, 45, 40, 12, 30, 900)).toBeNil()
			expect(check(string.rep("M", 17), 60, 45, 40, 12, 30, 900)).toBeNil()
		end)
	end)

	describe("ReportValidation token bucket", function()
		it("allows one report, then one more per 5 s", function()
			local bucket = ReportValidation.newBucket(0)
			-- binary-exact timestamps (0.5 + 0.5 tokens) so the refill reaches exactly 1
			expect(ReportValidation.take(bucket, 0, 5)).toBe(true)
			expect(ReportValidation.take(bucket, 2.5, 5)).toBe(false)
			expect(ReportValidation.take(bucket, 5, 5)).toBe(true)
			expect(ReportValidation.take(bucket, 5, 5)).toBe(false)
		end)

		it("does not accumulate more than one token", function()
			local bucket = ReportValidation.newBucket(0)
			expect(ReportValidation.take(bucket, 100, 5)).toBe(true)
			expect(ReportValidation.take(bucket, 100, 5)).toBe(false)
		end)
	end)
end
