--!strict
-- Unit tests for implementation/shared/ZombiePresentationLogic.luau (animation choice, speed scaling, ragdoll push).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local Logic = require("../../implementation/shared/ZombiePresentationLogic")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("ZombiePresentationLogic", function()
		it("picks idle / walk / run by speed", function()
			expect(Logic.locomotionState(0, 0.5, 11)).toBe("idle")
			expect(Logic.locomotionState(0.49, 0.5, 11)).toBe("idle")
			expect(Logic.locomotionState(0.5, 0.5, 11)).toBe("walk")
			expect(Logic.locomotionState(7.2, 0.5, 11)).toBe("walk")
			expect(Logic.locomotionState(11, 0.5, 11)).toBe("run")
			expect(Logic.locomotionState(22.08, 0.5, 11)).toBe("run")
			expect(Logic.locomotionState(0 / 0, 0.5, 11)).toBe("idle")
		end)

		it("scales playback speed by WalkSpeed and clamps", function()
			expect(Logic.playbackSpeed(14.5, 14.5, 0.4, 2)).toBe(1)
			expect(Logic.playbackSpeed(29, 14.5, 0.4, 2)).toBe(2)
			expect(Logic.playbackSpeed(100, 14.5, 0.4, 2)).toBe(2)
			expect(Logic.playbackSpeed(1, 14.5, 0.4, 2)).toBe(0.4)
			expect(Logic.playbackSpeed(7.25, 14.5, 0.4, 2)).toBe(0.5)
			expect(Logic.playbackSpeed(5, 0, 0.4, 2)).toBe(0.4)
		end)

		it("pushes away from the source with an upward share", function()
			local x, y, z = Logic.impulseDirection(0, 0, 10, 0, 0)
			expect(x).toBe(1)
			expect(y).toBe(0)
			expect(z).toBe(0)
			x, y, z = Logic.impulseDirection(0, 0, 0, -5, 1)
			expect(math.abs(x) < 1e-9).toBeTruthy()
			expect(math.abs(y - math.sqrt(0.5)) < 1e-9).toBeTruthy()
			expect(math.abs(z + math.sqrt(0.5)) < 1e-9).toBeTruthy()
			expect(math.abs(x * x + y * y + z * z - 1) < 1e-9).toBeTruthy()
		end)

		it("goes straight up when the source is on top of the zombie", function()
			local x, y, z = Logic.impulseDirection(3, 3, 3, 3, 0.35)
			expect(x).toBe(0)
			expect(y).toBe(1)
			expect(z).toBe(0)
		end)

		it("has an id for every animation", function()
			for _, name in { "idle", "walk", "run", "attack" } do
				expect(type((Logic.ANIMATION_IDS :: any)[name])).toBe("string")
			end
		end)
	end)
end
