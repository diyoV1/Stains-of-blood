--!strict
-- Unit tests for implementation/shared/WeaponAnim.luau (architecture/weapons.md section 14: sample at 0, end, past end).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local WeaponAnim = require("../../implementation/shared/WeaponAnim")
local WeaponConfig = require("../../implementation/shared/WeaponConfig")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	local line: WeaponAnim.Timeline = {
		keys = {
			{ t = 0, px = 0, magVis = 1 },
			{ t = 0.5, px = 10 },
			{ t = 1, px = 10, rx = 90 },
		},
	}

	describe("WeaponAnim.sample", function()
		it("returns the first key at t = 0", function()
			local p = WeaponAnim.sample(line, 0)
			expect(p.px).toBe(0)
			expect(p.magVis).toBe(1)
			expect(p.rx).toBe(0)
		end)

		it("holds the last values at the end and past it", function()
			local atEnd = WeaponAnim.sample(line, 1)
			local past = WeaponAnim.sample(line, 7)
			expect(atEnd.px).toBe(10)
			expect(atEnd.rx).toBe(90)
			expect(past.px).toBe(10)
			expect(past.rx).toBe(90)
		end)

		it("clamps negative time to the start", function()
			expect(WeaponAnim.sample(line, -3).px).toBe(0)
		end)

		it("eases (smoothstep) so the middle of a segment is half way", function()
			expect(WeaponAnim.sample(line, 0.25).px).toBeCloseTo(5, 1e-9)
		end)

		it("a channel missing from a key keeps its previous value", function()
			-- px is 10 at 0.5 and again at 1.0 -> constant between
			expect(WeaponAnim.sample(line, 0.75).px).toBeCloseTo(10, 1e-9)
			-- rx first appears at t = 1: eases from the default 0 starting at t = 0
			local mid = WeaponAnim.sample(line, 0.5).rx
			expect(mid > 0 and mid < 90).toBeTruthy()
		end)

		it("is continuous and starts and ends at rest for every shipped reload timeline", function()
			local d = WeaponConfig.get("test_rifle") :: any
			for _, name in { "TIMELINE_RELOAD", "TIMELINE_RELOAD_EMPTY" } do
				local first = WeaponAnim.sample(d[name], 0)
				local last = WeaponAnim.sample(d[name], 1)
				for _, ch in { "px", "py", "pz", "rx", "ry", "rz", "magY", "boltZ" } do
					expect((first :: any)[ch]).toBe(0)
					expect((last :: any)[ch]).toBe(0)
				end
				expect(first.magVis).toBe(1)
				expect(last.magVis).toBe(1)
			end
		end)

		it("the magazine is hidden at some point of both reloads (it is swapped)", function()
			local d = WeaponConfig.get("test_rifle") :: any
			for _, name in { "TIMELINE_RELOAD", "TIMELINE_RELOAD_EMPTY" } do
				local hidden = false
				for i = 0, 100 do
					if WeaponAnim.sample(d[name], i / 100).magVis < 0.5 then
						hidden = true
					end
				end
				expect(hidden).toBeTruthy()
			end
		end)

		it("only the empty reload pulls the bolt", function()
			local d = WeaponConfig.get("test_rifle") :: any
			local maxBolt = { TIMELINE_RELOAD = 0, TIMELINE_RELOAD_EMPTY = 0 }
			for name in maxBolt do
				for i = 0, 100 do
					maxBolt[name] = math.max(maxBolt[name], WeaponAnim.sample(d[name], i / 100).boltZ)
				end
			end
			expect(maxBolt.TIMELINE_RELOAD).toBe(0)
			expect(maxBolt.TIMELINE_RELOAD_EMPTY > 0.3).toBeTruthy()
		end)

		it("equip starts below and ends at rest", function()
			local d = WeaponConfig.get("test_rifle") :: any
			expect(WeaponAnim.sample(d.TIMELINE_EQUIP, 0).py < 0).toBeTruthy()
			expect(WeaponAnim.sample(d.TIMELINE_EQUIP, 1).py).toBe(0)
		end)
	end)

	describe("WeaponAnim pose helpers", function()
		it("lerpPose blends and clamps alpha", function()
			local a = WeaponAnim.identity()
			local b = WeaponAnim.fromKey({ t = 0, px = 4, rz = 20 })
			expect(WeaponAnim.lerpPose(a, b, 0.5).px).toBe(2)
			expect(WeaponAnim.lerpPose(a, b, 2).rz).toBe(20)
			expect(WeaponAnim.lerpPose(a, b, -1).px).toBe(0)
		end)

		it("scaleMotion scales movement channels and leaves the magazine channels", function()
			local p = WeaponAnim.scaleMotion(WeaponAnim.fromKey({ t = 0, px = 4, magY = -1, magVis = 0 }), 0.5)
			expect(p.px).toBe(2)
			expect(p.magY).toBe(-1)
			expect(p.magVis).toBe(0)
		end)
	end)
end
