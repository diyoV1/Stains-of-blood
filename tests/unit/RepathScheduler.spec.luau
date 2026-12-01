--!strict
-- Unit tests for implementation/shared/RepathScheduler.luau (stagger, fixed grid, budgets, stale results).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local RepathScheduler = require("../../implementation/shared/RepathScheduler")

local function make(starts: number?, inFlight: number?): RepathScheduler.Scheduler
	return RepathScheduler.new({ interval = 1, maxStartsPerTick = starts or 5, maxInFlight = inFlight or 16 })
end

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("RepathScheduler", function()
		it("staggers offsets across the interval", function()
			expect(RepathScheduler.staggerOffset(1, 4, 1)).toBe(0)
			expect(RepathScheduler.staggerOffset(3, 4, 1)).toBe(0.5)
			expect(RepathScheduler.staggerOffset(1, 0, 1)).toBe(0)
		end)

		it("starts a due zombie once and waits for completion", function()
			local s = make()
			s.add(1, 0)
			local starts = s.tick(0)
			expect(#starts).toBe(1)
			expect(starts[1].kind).toBe("scheduled")
			expect(#s.tick(1)).toBe(0) -- still in flight
			expect(s.complete(starts[1].requestId)).toBeTruthy()
			expect(#s.tick(1)).toBe(1) -- next grid slot
		end)

		it("keeps a fixed grid despite late ticks", function()
			local s = make()
			s.add(1, 0)
			local a = s.tick(0.05)
			s.complete(a[1].requestId)
			expect(#s.tick(0.9)).toBe(0)
			expect(#s.tick(1.0)).toBe(1) -- grid slot 1.0, not 1.05
		end)

		it("restarts the grid after a saturated delay", function()
			local s = make()
			s.add(1, 0)
			local a = s.tick(5) -- slot 1 long past
			s.complete(a[1].requestId)
			expect(#s.tick(5.5)).toBe(0)
			expect(#s.tick(6)).toBe(1)
		end)

		it("respects the per-tick start budget and FIFO order", function()
			local s = make(2)
			for id = 1, 5 do
				s.add(id, 0)
			end
			local first = s.tick(0)
			expect(#first).toBe(2)
			expect(first[1].id).toBe(1)
			expect(first[2].id).toBe(2)
			expect(s.queueLength()).toBe(3)
			local second = s.tick(0.1)
			expect(second[1].id).toBe(3)
		end)

		it("respects max in flight", function()
			local s = make(5, 2)
			for id = 1, 4 do
				s.add(id, 0)
			end
			local first = s.tick(0)
			expect(#first).toBe(2)
			expect(#s.tick(0.1)).toBe(0)
			s.complete(first[1].requestId)
			expect(#s.tick(0.2)).toBe(1)
			expect(s.inFlightCount()).toBe(2)
		end)

		it("blocked and forced requests start early", function()
			local s = make()
			s.add(1, 100)
			s.requestNow(1, "blocked")
			local a = s.tick(1)
			expect(a[1].kind).toBe("blocked")
			s.complete(a[1].requestId)
			expect(#s.tick(1.5)).toBe(0) -- re-armed at now + interval
			s.requestNow(1)
			local b = s.tick(1.5)
			expect(b[1].kind).toBe("forced")
		end)

		it("a start that is due and forced counts as scheduled", function()
			local s = make()
			s.add(1, 0)
			s.requestNow(1)
			expect(s.tick(0)[1].kind).toBe("scheduled")
		end)

		it("ignores requestNow while in flight", function()
			local s = make()
			s.add(1, 0)
			local a = s.tick(0)
			s.requestNow(1)
			s.complete(a[1].requestId)
			expect(#s.tick(0.1)).toBe(0)
		end)

		it("reports stale results for removed zombies and frees the slot", function()
			local s = make()
			s.add(1, 0)
			local a = s.tick(0)
			s.remove(1)
			expect(s.complete(a[1].requestId)).toBeFalsy()
			expect(s.inFlightCount()).toBe(0)
			expect(s.complete(999)).toBeFalsy()
		end)

		it("skips queued zombies removed before dispatch", function()
			local s = make(1)
			s.add(1, 0)
			s.add(2, 0)
			s.tick(0) -- starts 1, queues 2
			s.remove(2)
			s.complete(1)
			expect(#s.tick(0.1)).toBe(0)
		end)
	end)
end
