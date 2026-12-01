--!strict
-- Unit tests for implementation/shared/SpawnScheduler.luau (spawn loop bookkeeping, failsafe tracker) and its
-- use with RoundFormulas (budget and delay for the check rounds and 1-4 players).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local Config = require("../../implementation/shared/Config")
local RoundFormulas = require("../../implementation/shared/RoundFormulas")
local SpawnScheduler = require("../../implementation/shared/SpawnScheduler")

local function make(total: number): SpawnScheduler.Scheduler
	return SpawnScheduler.new({ total = total, delay = 2, respawnDelay = 0.1, aliveCap = 3 }, 0)
end

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("SpawnScheduler", function()
		it("spawns immediately, then waits the spawn delay", function()
			local s = make(5)
			expect(s.shouldSpawn(0, 0, 1)).toBeTruthy()
			s.onSpawned(0)
			expect(s.remaining()).toBe(4)
			expect(s.shouldSpawn(1.9, 0, 1)).toBeFalsy()
			expect(s.shouldSpawn(2, 0, 1)).toBeTruthy()
		end)

		it("waits while the alive cap is reached", function()
			local s = make(5)
			expect(s.shouldSpawn(0, 3, 1)).toBeFalsy()
			expect(s.shouldSpawn(0, 2, 1)).toBeTruthy()
		end)

		it("waits while there is no active spawn", function()
			local s = make(5)
			expect(s.shouldSpawn(0, 0, 0)).toBeFalsy()
		end)

		it("stops when the budget is empty", function()
			local s = make(1)
			s.onSpawned(0)
			expect(s.isDone()).toBeTruthy()
			expect(s.shouldSpawn(100, 0, 1)).toBeFalsy()
		end)

		it("a failsafe credit re-adds budget and the spawn it pays for uses the short respawn delay", function()
			local s = make(1)
			s.onSpawned(0)
			expect(s.isDone()).toBeTruthy()
			s.credit(1)
			expect(s.isDone()).toBeFalsy()
			expect(s.shouldSpawn(2, 0, 1)).toBeTruthy()
			s.onSpawned(2)
			s.credit(1)
			expect(s.shouldSpawn(2.05, 0, 1)).toBeFalsy()
			expect(s.shouldSpawn(2.1, 0, 1)).toBeTruthy()
		end)

		it("a full round at the exact delay spawns the whole budget and no more", function()
			local s = make(4)
			local spawned = 0
			for step = 0, 1000 do
				local t = step * 0.1
				if s.shouldSpawn(t, 0, 1) then
					s.onSpawned(t)
					spawned += 1
				end
			end
			expect(spawned).toBe(4)
		end)

		it("rejects bad parameters", function()
			expect(pcall(SpawnScheduler.new, { total = -1, delay = 1, respawnDelay = 0.1, aliveCap = 1 }, 0)).toBeFalsy()
			expect(pcall(SpawnScheduler.new, { total = 1, delay = 0 / 0, respawnDelay = 0.1, aliveCap = 1 }, 0)).toBeFalsy()
			expect(pcall(SpawnScheduler.new, { total = 1, delay = 1, respawnDelay = 0.1, aliveCap = 0 }, 0)).toBeFalsy()
		end)

		it("budget and delay come from RoundFormulas for the check rounds and 1-4 players", function()
			local F = RoundFormulas.new(Config)
			for _, round in { 1, 2, 5, 6, 9, 10, 11, 30, 60, 100 } do
				for players = 1, 4 do
					local s = SpawnScheduler.new({
						total = F.zombieCount(round, players),
						delay = F.spawnDelay(round, players),
						respawnDelay = Config.ZOMBIE_RESPAWN_DELAY,
						aliveCap = Config.ZOMBIE_AI_LIMIT,
					}, 0)
					expect(s.remaining()).toBe(F.zombieCount(round, players))
				end
			end
			-- R1 solo: 6 zombies (24 + 3 = 27, x0.25 truncated), 2.0 s delay
			expect(F.zombieCount(1, 1)).toBe(6)
			expect(F.spawnDelay(1, 1)).toBe(2)
		end)
	end)

	describe("SpawnScheduler tracker (failsafe)", function()
		it("a zombie that died is not a lost zombie when it despawns", function()
			local t = SpawnScheduler.newTracker()
			t.track(1)
			expect(t.died(1)).toBeTruthy()
			expect(t.despawned(1)).toBeFalsy()
			expect(t.trackedCount()).toBe(0)
		end)

		it("a zombie that despawns without dying is lost exactly once", function()
			local t = SpawnScheduler.newTracker()
			t.track(7)
			t.track(8)
			expect(t.despawned(7)).toBeTruthy()
			expect(t.despawned(7)).toBeFalsy()
			expect(t.trackedCount()).toBe(1)
		end)

		it("unknown ids and clear()", function()
			local t = SpawnScheduler.newTracker()
			expect(t.despawned(99)).toBeFalsy()
			expect(t.died(99)).toBeFalsy()
			t.track(1)
			t.clear()
			expect(t.trackedCount()).toBe(0)
		end)
	end)
end
