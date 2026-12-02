--!strict
-- Unit tests for implementation/shared/HitReactionLogic.luau (run item 8).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local H = require("../../implementation/shared/HitReactionLogic")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local c = H.CONFIG

	describe("HitReactionLogic", function()
		it("body flinch, headshot snap, heavy stagger", function()
			local body = H.reactionFor("torso_upper", "rifle", 20)
			expect(body.torsoDeg).toBe(c.FLINCH_TORSO)
			expect(body.stagger).toBe(false)
			local head = H.reactionFor("head", "pistol", 20)
			expect(head.neckDeg).toBe(c.HEAD_NECK)
			local heavy = H.reactionFor("torso_upper", "lmg", 20)
			expect(heavy.stagger).toBe(true)
			expect(heavy.torsoDeg).toBeCloseTo(c.FLINCH_TORSO * c.STAGGER_MULT, 1e-9)
		end)

		it("leg hits limp, close blasts knock back and fade with range", function()
			expect(H.reactionFor("legs", "smg", 10).limp).toBe(c.LIMP_TIME)
			expect(H.reactionFor("other", "smg", 10).limp).toBe(0)
			expect(H.reactionFor("torso_upper", "shotgun", 0).knock).toBe(c.KNOCK_STUDS)
			expect(H.reactionFor("torso_upper", "shotgun", c.KNOCK_RANGE / 2).knock).toBeCloseTo(
				c.KNOCK_STUDS / 2,
				1e-9
			)
			expect(H.reactionFor("torso_upper", "shotgun", 50).knock).toBe(0)
			expect(H.reactionFor("torso_upper", "smg", 0).knock).toBe(0)
			expect(H.reactionFor(nil, nil, nil).torsoDeg).toBe(c.FLINCH_TORSO)
		end)

		it("limp swing stays within LIMP_DEG and ends at the duration", function()
			for i = 0, 50 do
				expect(math.abs(H.limpAngle(i * 0.05, 2.5)) <= c.LIMP_DEG + 1e-9).toBe(true)
			end
			expect(H.limpAngle(2.5, 2.5)).toBe(0)
			expect(H.limpAngle(-1, 2.5)).toBe(0)
		end)
	end)
end
