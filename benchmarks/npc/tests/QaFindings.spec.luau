--!strict
-- QA regression tests for defects found in the NPC-benchmark review (tests/reports/npc-benchmark-qa.md).
-- These assert the CORRECT behaviour. QA-03 and QA-04 are fixed, so the file is now also part of the main
-- suite (tests/run.luau); tests/run_qa.luau still runs it on its own.
-- QA-03 was updated by luau-developer with the fix: the client no longer walks straight from the spawn
-- to its loop start but follows ArenaLayout.approachRoute, so the test now checks that route.
-- Owner: qa-engineer. Run from the repo root:  lune run benchmarks/npc/tests/run_qa.luau

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../../../tests/TestHarness")
local ArenaLayout = require("../src/shared/ArenaLayout")
local RepathScheduler = require("../src/shared/RepathScheduler")

-- Same clearance helper as ArenaLayout.spec.luau (player half-width 1 + margin — HYPOTHESIS).
local PATH_CLEARANCE = 1.5

local function footprintDistance(box: ArenaLayout.Box, x: number, z: number): number
	local hx, hz = box.size.x / 2, box.size.z / 2
	local dx = math.max(math.abs(x - box.position.x) - hx, 0)
	local dz = math.max(math.abs(z - box.position.z) - hz, 0)
	return math.sqrt(dx * dx + dz * dz)
end

local function firstBlocked(ax: number, az: number, bx: number, bz: number): string?
	local length = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
	local steps = math.max(1, math.ceil(length / 0.5))
	for s = 0, steps do
		local t = s / steps
		local x, z = ax + (bx - ax) * t, az + (bz - az) * t
		for _, box in ArenaLayout.obstacles do
			if footprintDistance(box, x, z) < PATH_CLEARANCE then
				return string.format("(%.1f, %.1f) hits %s", x, z, box.name)
			end
		end
	end
	return nil
end

-- Deterministic LCG in [0, 1).
local function lcg(seed: number): () -> number
	local state = seed
	return function(): number
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

-- Reproduces Bench.server.luau's Heartbeat accumulator (lines 259-266) with jittered 60 Hz frames, and
-- drives RepathScheduler exactly like BenchAI (tick(now) once per AI tick, instant completion).
-- Returns average starts per second over [warm, seconds).
local function simulateJittered(count: number, interval: number, tickHz: number, seconds: number): number
	local rand = lcg(7)
	local tickDt = 1 / tickHz
	local sched = RepathScheduler.new({
		interval = interval,
		maxStartsPerTick = RepathScheduler.defaultStartsPerTick(count, interval, tickHz),
		maxInFlight = 16,
	})
	for i = 1, count do
		sched:add(i, RepathScheduler.staggerOffset(i, count, interval))
	end
	local now, acc, started = 0, 0, 0
	local warm = 10
	while now < seconds do
		local dt = (1 / 60) * (0.9 + 0.2 * rand()) -- +-10 % frame jitter (HYPOTHESIS: typical Studio server)
		now += dt
		acc += dt
		if acc >= tickDt then
			acc -= tickDt
			if acc > tickDt then
				acc = 0
			end
			local starts = sched:tick(now)
			for _, s in starts do
				sched:complete(s.requestId)
			end
			if now >= warm then
				started += #starts
			end
		end
	end
	return started / (seconds - warm)
end

return function(T: typeof(TestHarness))
	local describe, it = T.describe, T.it

	describe("QA findings", function()
		it("QA-03: every client's route from the SpawnLocation to its loop start is clear", function()
			-- Bench.server.luau assignLoopStart -> ArenaLayout.loopStartFor(joinOrder).
			-- BenchClient.client.luau stepAutopilot: plain Humanoid:MoveTo along ArenaLayout.approachRoute.
			local spawn = ArenaLayout.playerSpawn
			local problems = {}
			for k = 1, 4 do
				local index = ArenaLayout.loopStartFor(k)
				local route = ArenaLayout.approachRoute(index)
				if route[#route] ~= index then
					table.insert(problems, string.format("client %d: route does not end at its loop start", k))
				end
				local fromX, fromZ = spawn.x, spawn.z
				for _, stop in route do
					local goal = ArenaLayout.loopPoints[stop].position
					local hit = firstBlocked(fromX, fromZ, goal.x, goal.z)
					if hit then
						table.insert(
							problems,
							string.format("client %d -> %s: %s", k, ArenaLayout.loopPoints[stop].name, hit)
						)
					end
					fromX, fromZ = goal.x, goal.z
				end
			end
			if #problems > 0 then
				error(table.concat(problems, "; "))
			end
		end)

		it("QA-04: measured path starts/s stays within 5 % of N / interval with jittered heartbeat", function()
			local problems = {}
			for _, case in { { 24, 1, 10 }, { 24, 0.5, 10 }, { 48, 0.5, 10 }, { 24, 2, 10 }, { 24, 1, 20 } } do
				local count, interval, hz = case[1], case[2], case[3]
				local expected = count / interval
				local measured = simulateJittered(count, interval, hz, 130)
				if measured < expected * 0.95 then
					table.insert(
						problems,
						string.format(
							"N=%d int=%.2f hz=%d: %.2f starts/s vs expected %.2f (%.1f %% low)",
							count,
							interval,
							hz,
							measured,
							expected,
							(1 - measured / expected) * 100
						)
					)
				end
			end
			if #problems > 0 then
				error(table.concat(problems, "; "))
			end
		end)
	end)
end
