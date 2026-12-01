--!strict
-- BenchStats: pure statistics helpers for the NPC benchmark (architecture/npc-benchmark.md, D-009).
-- No Roblox APIs: unit-tested under Lune (benchmarks/npc/tests/BenchStats.spec.luau).
--
-- Conventions (documented here because the spec names the metrics but not the exact formulas):
--   mean          arithmetic mean; 0 for empty input
--   percentile    nearest-rank method: value at rank ceil(p/100 * n) of the ascending sort; 0 for empty
--   lowPercentMean  mean of the lowest ceil(p/100 * n) samples ("1 % low" = lowPercentMean(rates, 1)); 0 for empty
--   rateFromDeltas  frames / total seconds (the correct average rate; NOT the mean of 1/dt)
--   minWindowRate   split the frame-time series into consecutive windows of >= `window` seconds,
--                   rate = frames / window duration; returns the lowest complete-window rate
--                   (the "min-1s" metric). Falls back to rateFromDeltas when no window completes.

local BenchStats = {}

function BenchStats.mean(values: { number }): number
	local n = #values
	if n == 0 then
		return 0
	end
	local sum = 0
	for _, v in values do
		sum += v
	end
	return sum / n
end

function BenchStats.min(values: { number }): number
	if #values == 0 then
		return 0
	end
	local result = math.huge
	for _, v in values do
		if v < result then
			result = v
		end
	end
	return result
end

function BenchStats.max(values: { number }): number
	if #values == 0 then
		return 0
	end
	local result = -math.huge
	for _, v in values do
		if v > result then
			result = v
		end
	end
	return result
end

local function sortedCopy(values: { number }): { number }
	local copy = table.clone(values)
	table.sort(copy)
	return copy
end

-- Nearest-rank percentile, p in [0, 100].
function BenchStats.percentile(values: { number }, p: number): number
	local n = #values
	if n == 0 then
		return 0
	end
	local sorted = sortedCopy(values)
	local rank = math.ceil(math.clamp(p, 0, 100) / 100 * n)
	if rank < 1 then
		rank = 1
	end
	return sorted[rank]
end

-- Mean of the lowest ceil(p/100 * n) samples (at least one sample).
function BenchStats.lowPercentMean(values: { number }, p: number): number
	local n = #values
	if n == 0 then
		return 0
	end
	local sorted = sortedCopy(values)
	local count = math.max(1, math.ceil(math.clamp(p, 0, 100) / 100 * n))
	local sum = 0
	for i = 1, count do
		sum += sorted[i]
	end
	return sum / count
end

-- Converts frame deltas (seconds) to instantaneous rates (1/dt); non-positive deltas are skipped.
function BenchStats.ratesFromDeltas(deltas: { number }): { number }
	local rates = table.create(#deltas)
	for _, dt in deltas do
		if dt > 0 then
			table.insert(rates, 1 / dt)
		end
	end
	return rates
end

-- Average rate = frame count / total time.
function BenchStats.rateFromDeltas(deltas: { number }): number
	local total = 0
	local frames = 0
	for _, dt in deltas do
		if dt > 0 then
			total += dt
			frames += 1
		end
	end
	if total <= 0 then
		return 0
	end
	return frames / total
end

-- Lowest rate over consecutive windows of at least `window` seconds.
function BenchStats.minWindowRate(deltas: { number }, window: number): number
	local lowest = math.huge
	local acc = 0
	local frames = 0
	for _, dt in deltas do
		if dt > 0 then
			acc += dt
			frames += 1
			if acc >= window then
				local rate = frames / acc
				if rate < lowest then
					lowest = rate
				end
				acc = 0
				frames = 0
			end
		end
	end
	if lowest == math.huge then
		return BenchStats.rateFromDeltas(deltas)
	end
	return lowest
end

export type Summary = {
	count: number,
	mean: number,
	p95: number,
	min: number,
	max: number,
}

function BenchStats.summarize(values: { number }): Summary
	return {
		count = #values,
		mean = BenchStats.mean(values),
		p95 = BenchStats.percentile(values, 95),
		min = BenchStats.min(values),
		max = BenchStats.max(values),
	}
end

export type RateSummary = {
	avg: number,
	minWindow: number,
	low1: number,
}

-- Heartbeat / FPS summary from frame deltas: average, min over 1 s windows, 1 % low.
function BenchStats.summarizeFrames(deltas: { number }): RateSummary
	return {
		avg = BenchStats.rateFromDeltas(deltas),
		minWindow = BenchStats.minWindowRate(deltas, 1),
		low1 = BenchStats.lowPercentMean(BenchStats.ratesFromDeltas(deltas), 1),
	}
end

return BenchStats
