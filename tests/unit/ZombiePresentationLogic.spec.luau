--!strict
-- Unit tests for implementation/shared/ZombiePresentationLogic.luau (animation choice, speed scaling, ragdoll push).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local Logic = require("../../implementation/shared/ZombiePresentationLogic")
local Fx = require("../../implementation/shared/ZombieFxConfig")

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

		it("death push: headshots and close kills push harder; bad distances count as far (D-020)", function()
			local far = Logic.deathPushSpeed(Fx, 100, false)
			expect(far).toBe(Fx.RAGDOLL_BASE_SPEED)
			expect(Logic.deathPushSpeed(Fx, 100, true)).toBeCloseTo(far * Fx.RAGDOLL_HEADSHOT_MULT)
			expect(Logic.deathPushSpeed(Fx, 0, false)).toBeCloseTo(far * Fx.RAGDOLL_CLOSE_MULT)
			local mid = Logic.deathPushSpeed(Fx, Fx.RAGDOLL_CLOSE_RANGE / 2, false)
			expect(mid > far and mid < far * Fx.RAGDOLL_CLOSE_MULT).toBeTruthy()
			expect(Logic.deathPushSpeed(Fx, 0 / 0, false)).toBe(far)
			expect(Logic.deathPushSpeed(Fx, -5, false)).toBe(far)
		end)

		it("reaction kick: front hit bends back, side hit leans away, degenerate input bends back", function()
			-- zombie faces -Z (Roblox default look); a shot travelling +Z hits it from the front
			local p, r = Logic.reactionKick(0, 1, 0, -1, 10)
			expect(p).toBeCloseTo(10)
			expect(r).toBeCloseTo(0)
			-- shot from behind pushes forward
			local pb = Logic.reactionKick(0, -1, 0, -1, 10)
			expect(pb).toBeCloseTo(-10)
			-- shot travelling toward the zombie's right (+X when facing -Z) leans it right (positive roll)
			local ps, rs = Logic.reactionKick(1, 0, 0, -1, 10)
			expect(ps).toBeCloseTo(0)
			expect(rs).toBeCloseTo(10)
			local pd, rd = Logic.reactionKick(0, 0, 0, -1, 10)
			expect(pd).toBe(10)
			expect(rd).toBe(0)
		end)

		it("low graphics: levels 1..max are low, 0 / nil (automatic) are not", function()
			expect(Logic.isLowGraphics(2, 3)).toBeTruthy()
			expect(Logic.isLowGraphics(4, 3)).toBeFalsy()
			expect(Logic.isLowGraphics(0, 3)).toBeFalsy()
			expect(Logic.isLowGraphics(nil, 3)).toBeFalsy()
		end)

		it("ZombieFxConfig is frozen and sane", function()
			expect(table.isfrozen(Fx)).toBeTruthy()
			expect(Fx.CLIENT_RAGDOLL).toBe(true)
			expect(Fx.RAGDOLL_MAX >= 1).toBeTruthy()
			expect(Fx.DEATH_HANDOFF_TIME > 0 and Fx.DEATH_HANDOFF_TIME < 2).toBeTruthy()
			expect(string.sub(Fx.SOUND_HEADSHOT, 1, 13)).toBe("rbxassetid://")
		end)
	end)
end
