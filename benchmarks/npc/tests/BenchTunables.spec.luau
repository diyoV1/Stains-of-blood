--!strict
-- Lune unit tests for src/shared/BenchTunables.luau (BenchConfig parsing, spec §4 "Run configuration").

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../../../tests/TestHarness")
local BenchTunables = require("../src/shared/BenchTunables")

-- The runner passes in its harness instance (avoids relying on module-cache identity).
return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("BenchTunables.parseConfig", function()
		it("uses the spec §4 defaults for an empty attribute table", function()
			local settings, warnings = BenchTunables.parseConfig({})
			expect(settings).toEqual({
				runId = "M1",
				rig = "H6",
				count = 24,
				repathInterval = 1,
				aiTickHz = 10,
				targetMode = "players",
				warmupSeconds = 30,
				measureSeconds = 120,
				churnPerSecond = 0,
			})
			expect(#warnings).toBe(0)
		end)

		it("accepts valid values unchanged", function()
			local settings, warnings = BenchTunables.parseConfig({
				RunId = "M6",
				Rig = "L",
				Count = 48,
				RepathInterval = 0.5,
				AiTickHz = 20,
				TargetMode = "bot",
				WarmupSeconds = 10,
				MeasureSeconds = 60,
				ChurnPerSecond = 1,
			})
			expect(settings.runId).toBe("M6")
			expect(settings.rig).toBe("L")
			expect(settings.count).toBe(48)
			expect(settings.repathInterval).toBe(0.5)
			expect(settings.aiTickHz).toBe(20)
			expect(settings.targetMode).toBe("bot")
			expect(settings.warmupSeconds).toBe(10)
			expect(settings.measureSeconds).toBe(60)
			expect(settings.churnPerSecond).toBe(1)
			expect(#warnings).toBe(0)
		end)

		it("clamps out-of-range numbers to the allowed ranges and warns", function()
			local settings, warnings = BenchTunables.parseConfig({
				Count = 100,
				RepathInterval = 0.1,
				AiTickHz = 60,
				WarmupSeconds = 1,
				MeasureSeconds = 5,
				ChurnPerSecond = 9,
			})
			expect(settings.count).toBe(64)
			expect(settings.repathInterval).toBe(0.25)
			expect(settings.aiTickHz).toBe(30)
			expect(settings.warmupSeconds).toBe(10)
			expect(settings.measureSeconds).toBe(60)
			expect(settings.churnPerSecond).toBe(5)
			expect(#warnings).toBe(6)
		end)

		it("rejects NaN / inf / wrong types and unknown enum strings", function()
			local settings, warnings = BenchTunables.parseConfig({
				Count = 0 / 0,
				RepathInterval = math.huge,
				AiTickHz = "fast",
				Rig = "R15",
				TargetMode = "everyone",
				RunId = 42,
			})
			expect(settings.count).toBe(24)
			expect(settings.repathInterval).toBe(1)
			expect(settings.aiTickHz).toBe(10)
			expect(settings.rig).toBe("H6")
			expect(settings.targetMode).toBe("players")
			expect(settings.runId).toBe("M1")
			expect(#warnings).toBe(6)
		end)

		it("truncates RunId to 16 chars and strips result-line separators", function()
			local settings = BenchTunables.parseConfig({ RunId = "M5 repeat,a=b-and-more-text" })
			expect(#settings.runId).toBe(16)
			expect(settings.runId).toBe("M5_repeat_a_b-an")
		end)

		it("floors a fractional Count", function()
			local settings = BenchTunables.parseConfig({ Count = 24.7 })
			expect(settings.count).toBe(24)
		end)
	end)
end
