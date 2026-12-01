--!strict
-- Unit tests for implementation/shared/Config.luau: values agree with the oracle's default tunables
-- (tests/reference-model/bo3_formulas.py, via the generated fixture) and the table cannot be mutated.

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local Config = require("../../implementation/shared/Config")
local Expected = require("./fixtures/RoundFormulasExpected")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("Config", function()
		it("matches the oracle's default tunables", function()
			local c = Expected.constants
			expect(Config.ZOMBIE_HEALTH_START).toBe(c.ZOMBIE_HEALTH_START)
			expect(Config.ZOMBIE_HEALTH_INCREASE).toBe(c.ZOMBIE_HEALTH_INCREASE)
			expect(Config.ZOMBIE_HEALTH_MULTIPLIER).toBe(c.ZOMBIE_HEALTH_MULTIPLIER)
			expect(Config.ZOMBIE_MAX_AI).toBe(c.ZOMBIE_MAX_AI)
			expect(Config.ZOMBIE_AI_PER_PLAYER).toBe(c.ZOMBIE_AI_PER_PLAYER)
			expect(Config.ZOMBIE_AI_LIMIT).toBe(c.ZOMBIE_AI_LIMIT)
			expect(Config.ZOMBIE_MOVE_SPEED_MULT).toBe(c.ZOMBIE_MOVE_SPEED_MULT)
			expect(Config.ZOMBIE_HEALTH_OVERFLOW_LIMIT).toBe(c.INT32_MAX)
		end)

		it("alive cap is 24 (D-005 PROVISIONAL)", function()
			expect(Config.ZOMBIE_AI_LIMIT).toBe(24)
		end)

		it("UNITS_TO_STUDS is deliberately unset until D-002's factor is sourced", function()
			expect(Config.UNITS_TO_STUDS).toBeNil()
		end)

		it("has a spawn-delay base for every supported player count", function()
			expect(Config.MIN_PLAYERS).toBe(1)
			for players = Config.MIN_PLAYERS, Config.MAX_PLAYERS do
				expect(type(Config.ZOMBIE_SPAWN_DELAY_BASE[players])).toBe("number")
			end
		end)

		it("debug zombie spawning is off by default", function()
			expect(Config.DEBUG_SPAWN_ZOMBIES_ON_START).toBe(false)
		end)

		it("NPCService tunables are sane", function()
			expect(Config.ZOMBIE_POOL_SIZE % 1).toBe(0)
			expect(Config.ZOMBIE_POOL_SIZE).toBeGreaterThanOrEqual(0)
			expect(Config.ZOMBIE_POOL_SIZE).toBeLessThanOrEqual(Config.ZOMBIE_AI_LIMIT)
			expect(Config.ZOMBIE_CORPSE_DESPAWN_DELAY).toBeGreaterThanOrEqual(0)
			expect(Config.DEBUG_SPAWN_COUNT).toBeGreaterThanOrEqual(1)
			expect(Config.DEBUG_SPAWN_ROUND).toBeGreaterThanOrEqual(1)
		end)

		it("is deeply frozen", function()
			expect(table.isfrozen(Config)).toBeTruthy()
			expect(table.isfrozen(Config.ZOMBIE_SPAWN_DELAY_BASE)).toBeTruthy()
			expect(table.isfrozen(Config.ZOMBIE_COUNT_EARLY_ROUND_SCALE)).toBeTruthy()
			local ok = pcall(function()
				(Config :: any).ZOMBIE_MAX_AI = 99
			end)
			expect(ok).toBeFalsy()
			expect(Config.ZOMBIE_MAX_AI).toBe(24)
		end)
	end)
end
