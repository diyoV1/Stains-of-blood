--!strict
-- Lune unit tests for src/shared/BenchStats.luau (architecture/npc-benchmark.md test plan item 1).
-- Registered by tests/run.luau. Deltas use binary-exact values (0.25, 0.5) to avoid float noise.

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../../../tests/TestHarness")
local BenchStats = require("../src/shared/BenchStats")

local function rep(value: number, count: number, into: { number }?): { number }
	local out = into or {}
	for _ = 1, count do
		table.insert(out, value)
	end
	return out
end

local function range(first: number, last: number): { number }
	local out = {}
	for i = first, last do
		table.insert(out, i)
	end
	return out
end

-- The runner passes in its harness instance (avoids relying on module-cache identity).
return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("BenchStats", function()
		it("mean / min / max on a known array", function()
			expect(BenchStats.mean({ 1, 2, 3, 4 })).toBe(2.5)
			expect(BenchStats.min({ 3, 1, 2 })).toBe(1)
			expect(BenchStats.max({ 3, 1, 2 })).toBe(3)
		end)

		it("returns 0 for every statistic on empty input", function()
			expect(BenchStats.mean({})).toBe(0)
			expect(BenchStats.min({})).toBe(0)
			expect(BenchStats.max({})).toBe(0)
			expect(BenchStats.percentile({}, 95)).toBe(0)
			expect(BenchStats.lowPercentMean({}, 1)).toBe(0)
			expect(BenchStats.rateFromDeltas({})).toBe(0)
			expect(BenchStats.minWindowRate({}, 1)).toBe(0)
			local s = BenchStats.summarize({})
			expect(s).toEqual({ count = 0, mean = 0, p95 = 0, min = 0, max = 0 })
		end)

		it("percentile uses nearest rank", function()
			local hundred = range(1, 100)
			expect(BenchStats.percentile(hundred, 95)).toBe(95)
			expect(BenchStats.percentile(hundred, 100)).toBe(100)
			expect(BenchStats.percentile(hundred, 0)).toBe(1)
			local five = { 50, 10, 40, 20, 30 }
			expect(BenchStats.percentile(five, 95)).toBe(50) -- rank ceil(4.75) = 5
			expect(BenchStats.percentile(five, 50)).toBe(30) -- rank ceil(2.5) = 3
		end)

		it("does not mutate the input array", function()
			local values = { 3, 1, 2 }
			BenchStats.percentile(values, 50)
			BenchStats.lowPercentMean(values, 50)
			expect(values).toEqual({ 3, 1, 2 })
		end)

		it("lowPercentMean averages the lowest ceil(p% * n) samples, at least one", function()
			expect(BenchStats.lowPercentMean(range(1, 200), 1)).toBe(1.5) -- lowest 2
			expect(BenchStats.lowPercentMean(range(1, 10), 1)).toBe(1) -- lowest 1
		end)

		it("rateFromDeltas = frames / total time, skipping non-positive deltas", function()
			expect(BenchStats.rateFromDeltas(rep(0.25, 8))).toBe(4)
			expect(BenchStats.rateFromDeltas({ 0.5, 0, -1, 0.5 })).toBe(2)
		end)

		it("ratesFromDeltas converts to 1/dt and skips non-positive deltas", function()
			expect(BenchStats.ratesFromDeltas({ 0.25, 0, 0.5 })).toEqual({ 4, 2 })
		end)

		it("minWindowRate returns the lowest complete 1 s window", function()
			-- 2 s at 4 Hz then 2 s at 2 Hz -> windows 4, 4, 2, 2
			local deltas = rep(0.5, 4, rep(0.25, 8))
			expect(BenchStats.minWindowRate(deltas, 1)).toBe(2)
		end)

		it("minWindowRate falls back to the average when no window completes", function()
			expect(BenchStats.minWindowRate({ 0.25, 0.25 }, 1)).toBe(4)
		end)

		it("summarize gives count/mean/p95/min/max", function()
			local s = BenchStats.summarize(range(1, 100))
			expect(s.count).toBe(100)
			expect(s.mean).toBe(50.5)
			expect(s.p95).toBe(95)
			expect(s.min).toBe(1)
			expect(s.max).toBe(100)
		end)

		it("summarizeFrames gives avg, min-1s and 1 % low", function()
			-- 99 frames at 4 Hz, 1 frame at 2 Hz
			local deltas = rep(0.5, 1, rep(0.25, 99))
			local f = BenchStats.summarizeFrames(deltas)
			expect(f.avg).toBeCloseTo(100 / 25.25, 1e-12)
			expect(f.low1).toBe(2) -- lowest ceil(1) = 1 rate
			-- windows: 24 x (4 frames @ 0.25 = 1 s) -> 4 Hz; remainder 3 x 0.25 + 0.5 = 1.25 s / 4 frames = 3.2 Hz
			expect(f.minWindow).toBeCloseTo(3.2, 1e-12)
		end)
	end)
end
