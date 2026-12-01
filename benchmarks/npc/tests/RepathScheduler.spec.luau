--!strict
-- Lune unit tests for src/shared/RepathScheduler.luau (architecture/npc-benchmark.md test plan item 1):
-- stagger gives N / interval starts per second (+-1), budget caps respected, FIFO queue, stale discard.
-- Tick times use multiples of 0.125 s (8 Hz) so time arithmetic is binary-exact.

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../../../tests/TestHarness")
local RepathScheduler = require("../src/shared/RepathScheduler")

local function ids(starts: { RepathScheduler.Start }): { number }
	local out = {}
	for _, s in starts do
		table.insert(out, s.npcId)
	end
	return out
end

local function kinds(starts: { RepathScheduler.Start }): { string }
	local out = {}
	for _, s in starts do
		table.insert(out, s.kind)
	end
	return out
end

-- Simulates `seconds` of ticks at `hz` with `count` staggered NPCs. Calls complete after
-- `latencyTicks` ticks. Returns starts per whole second (index 1 = [0, 1) s).
local function simulate(count: number, interval: number, hz: number, seconds: number, latencyTicks: number): { number }
	local sched = RepathScheduler.new({
		interval = interval,
		maxStartsPerTick = RepathScheduler.defaultStartsPerTick(count, interval, hz),
		maxInFlight = 16,
	})
	for i = 1, count do
		sched:add(i, RepathScheduler.staggerOffset(i, count, interval))
	end
	local perSecond: { number } = table.create(seconds, 0)
	local pending: { { due: number, requestId: number } } = {}
	for k = 0, seconds * hz - 1 do
		local now = k / hz
		-- complete calls whose latency has elapsed
		local still = {}
		for _, p in pending do
			if p.due <= k then
				sched:complete(p.requestId)
			else
				table.insert(still, p)
			end
		end
		pending = still
		local starts = sched:tick(now)
		local second = math.floor(now) + 1
		perSecond[second] += #starts
		for _, s in starts do
			table.insert(pending, { due = k + latencyTicks, requestId = s.requestId })
		end
	end
	return perSecond
end

-- The runner passes in its harness instance (avoids relying on module-cache identity).
return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("RepathScheduler", function()
		it("defaultStartsPerTick = ceil(N / (interval * hz)) + 2", function()
			expect(RepathScheduler.defaultStartsPerTick(24, 1, 10)).toBe(5)
			expect(RepathScheduler.defaultStartsPerTick(48, 0.5, 10)).toBe(12)
			expect(RepathScheduler.defaultStartsPerTick(24, 2, 10)).toBe(4)
		end)

		it("staggerOffset spreads N NPCs evenly over one interval", function()
			expect(RepathScheduler.staggerOffset(1, 24, 1)).toBe(0)
			expect(RepathScheduler.staggerOffset(13, 24, 1)).toBe(0.5)
			expect(RepathScheduler.staggerOffset(5, 8, 2)).toBe(1)
		end)

		it("stagger gives N / interval starts per second (+-1), instant completion", function()
			local perSecond = simulate(24, 1, 8, 10, 0)
			for second = 2, 10 do
				expect(perSecond[second]).toBeGreaterThanOrEqual(23)
				expect(perSecond[second]).toBeLessThanOrEqual(25)
			end
		end)

		it("stagger holds with 1-tick latency and interval 0.5 s (48 NPCs -> 96/s)", function()
			local perSecond = simulate(48, 0.5, 8, 10, 1)
			for second = 2, 10 do
				expect(perSecond[second]).toBeGreaterThanOrEqual(95)
				expect(perSecond[second]).toBeLessThanOrEqual(97)
			end
		end)

		it("never starts more than maxStartsPerTick per tick; the rest waits FIFO", function()
			local sched = RepathScheduler.new({ interval = 1, maxStartsPerTick = 3, maxInFlight = 100 })
			for i = 1, 10 do
				sched:add(i, 0)
			end
			local first = sched:tick(0)
			expect(ids(first)).toEqual({ 1, 2, 3 })
			expect(sched:queueLength()).toBe(7)
			local second = sched:tick(0.125)
			expect(ids(second)).toEqual({ 4, 5, 6 })
			expect(sched:queueLength()).toBe(4)
		end)

		it("QA-06: queueBeforeDispatch is the queue length before this tick's starts", function()
			local sched = RepathScheduler.new({ interval = 1, maxStartsPerTick = 3, maxInFlight = 100 })
			expect(sched.queueBeforeDispatch).toBe(0)
			for i = 1, 10 do
				sched:add(i, 0)
			end
			sched:tick(0)
			expect(sched.queueBeforeDispatch).toBe(10)
			expect(sched:queueLength()).toBe(7)
			sched:tick(0.125)
			expect(sched.queueBeforeDispatch).toBe(7)
			expect(sched:queueLength()).toBe(4)
		end)

		it("QA-04: a scheduled start re-arms on its due-time grid, not from the (late) tick time", function()
			local sched = RepathScheduler.new({ interval = 1, maxStartsPerTick = 5, maxInFlight = 5 })
			sched:add(1, 0)
			local started = sched:tick(0.125) -- tick lands 0.125 s after the due time
			expect(kinds(started)).toEqual({ "scheduled" })
			sched:complete(started[1].requestId)
			expect(#sched:tick(0.875)).toBe(0)
			local again = sched:tick(1) -- due at 0 + 1, not 0.125 + 1
			expect(ids(again)).toEqual({ 1 })
			sched:complete(again[1].requestId)
			expect(#sched:tick(1.875)).toBe(0)
			expect(#sched:tick(2)).toBe(1)
		end)

		it("QA-04: a forced start re-arms from the start time (now + interval)", function()
			local sched = RepathScheduler.new({ interval = 1, maxStartsPerTick = 5, maxInFlight = 5 })
			sched:add(1, 0)
			sched:complete(sched:tick(0)[1].requestId) -- next due 1.0
			sched:requestNow(1)
			local forced = sched:tick(0.25)
			expect(kinds(forced)).toEqual({ "forced" })
			sched:complete(forced[1].requestId)
			expect(#sched:tick(1)).toBe(0) -- moved to 0.25 + 1
			expect(kinds(sched:tick(1.25))).toEqual({ "scheduled" })
		end)

		it("QA-04: a start delayed by more than one interval drops the missed slot (no back-to-back call)", function()
			local sched = RepathScheduler.new({ interval = 1, maxStartsPerTick = 5, maxInFlight = 1 })
			sched:add(2, 0)
			sched:add(1, 0)
			local first = sched:tick(0)
			expect(ids(first)).toEqual({ 2 }) -- NPC 1 waits in the queue (in-flight cap)
			sched:complete(first[1].requestId)
			local late = sched:tick(1.5) -- NPC 1 starts 1.5 s after its due time
			expect(ids(late)).toEqual({ 1 })
			sched:complete(late[1].requestId)
			local nextStarts = sched:tick(2.375)
			expect(ids(nextStarts)).toEqual({ 2 }) -- NPC 1 is not due again yet
			sched:complete(nextStarts[1].requestId)
			expect(ids(sched:tick(2.5))).toEqual({ 1 }) -- 1.5 + 1
		end)

		it("QA-01: starts carry their cause: scheduled, forced or blocked", function()
			local sched = RepathScheduler.new({ interval = 10, maxStartsPerTick = 5, maxInFlight = 5 })
			sched:add(1, 0)
			sched:add(2, 100)
			sched:add(3, 100)
			sched:requestNow(2)
			sched:requestNow(3, "blocked")
			expect(kinds(sched:tick(0))).toEqual({ "scheduled", "forced", "blocked" })
		end)

		it("QA-01: a forced request on an NPC that is also due counts as scheduled; first reason kept", function()
			local sched = RepathScheduler.new({ interval = 10, maxStartsPerTick = 5, maxInFlight = 5 })
			sched:add(1, 0)
			sched:add(2, 100)
			sched:requestNow(1)
			sched:requestNow(2, "blocked")
			sched:requestNow(2, "forced")
			expect(kinds(sched:tick(0))).toEqual({ "scheduled", "blocked" })
		end)

		it("never exceeds maxInFlight concurrent calls", function()
			local sched = RepathScheduler.new({ interval = 1, maxStartsPerTick = 5, maxInFlight = 2 })
			for i = 1, 5 do
				sched:add(i, 0)
			end
			local first = sched:tick(0)
			expect(#first).toBe(2)
			expect(sched:inFlightCount()).toBe(2)
			expect(#sched:tick(0.125)).toBe(0)
			expect(sched:complete(first[1].requestId)).toBe(true)
			local third = sched:tick(0.25)
			expect(ids(third)).toEqual({ 3 })
			expect(sched:inFlightCount()).toBe(2)
		end)

		it("serves the queue in FIFO order, forced requests join at the back", function()
			local sched = RepathScheduler.new({ interval = 10, maxStartsPerTick = 1, maxInFlight = 100 })
			for i = 1, 3 do
				sched:add(i, 0)
			end
			sched:add(9, 100)
			expect(ids(sched:tick(0))).toEqual({ 1 })
			sched:requestNow(9)
			expect(ids(sched:tick(0.125))).toEqual({ 2 })
			expect(ids(sched:tick(0.25))).toEqual({ 3 })
			expect(ids(sched:tick(0.375))).toEqual({ 9 })
		end)

		it("discards stale results of removed NPCs and frees the slot", function()
			local sched = RepathScheduler.new({ interval = 1, maxStartsPerTick = 5, maxInFlight = 1 })
			sched:add(1, 0)
			sched:add(2, 0)
			local started = sched:tick(0)
			expect(ids(started)).toEqual({ 1 })
			sched:remove(1)
			expect(sched:complete(started[1].requestId)).toBe(false)
			expect(sched:inFlightCount()).toBe(0)
			expect(ids(sched:tick(0.125))).toEqual({ 2 })
		end)

		it("a result is fresh once; unknown or repeated completions are rejected", function()
			local sched = RepathScheduler.new({ interval = 1, maxStartsPerTick = 5, maxInFlight = 5 })
			sched:add(1, 0)
			local started = sched:tick(0)
			expect(sched:complete(started[1].requestId)).toBe(true)
			expect(sched:complete(started[1].requestId)).toBe(false)
			expect(sched:complete(12345)).toBe(false)
			expect(sched:inFlightCount()).toBe(0)
		end)

		it("re-schedules interval seconds after the start, not after completion", function()
			local sched = RepathScheduler.new({ interval = 1, maxStartsPerTick = 5, maxInFlight = 5 })
			sched:add(1, 0)
			local started = sched:tick(0)
			sched:complete(started[1].requestId)
			expect(#sched:tick(0.875)).toBe(0)
			expect(#sched:tick(1)).toBe(1)
		end)

		it("requestNow is ignored while a call is in flight", function()
			local sched = RepathScheduler.new({ interval = 1, maxStartsPerTick = 5, maxInFlight = 5 })
			sched:add(1, 0)
			local started = sched:tick(0)
			sched:requestNow(1)
			expect(#sched:tick(0.125)).toBe(0)
			sched:complete(started[1].requestId)
			expect(#sched:tick(0.25)).toBe(0) -- next due at 1.0
		end)

		it("requestNow makes an idle NPC due immediately", function()
			local sched = RepathScheduler.new({ interval = 1, maxStartsPerTick = 5, maxInFlight = 5 })
			sched:add(1, 50)
			expect(#sched:tick(0)).toBe(0)
			sched:requestNow(1)
			expect(ids(sched:tick(0.125))).toEqual({ 1 })
		end)

		it("skips queued NPCs that were removed", function()
			local sched = RepathScheduler.new({ interval = 1, maxStartsPerTick = 1, maxInFlight = 5 })
			sched:add(1, 0)
			sched:add(2, 0)
			expect(ids(sched:tick(0))).toEqual({ 1 })
			expect(sched:queueLength()).toBe(1)
			sched:remove(2)
			expect(sched:queueLength()).toBe(0)
			expect(#sched:tick(0.125)).toBe(0)
		end)
	end)
end
