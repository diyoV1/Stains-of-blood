--!strict
-- Unit tests for implementation/shared/MovementMath.luau (architecture/movement.md sections 5, 6, 8, 9, 10).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local MovementConfig = require("../../implementation/shared/MovementConfig")
local MovementMath = require("../../implementation/shared/MovementMath")

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect
	local mm = MovementMath.new(MovementConfig)
	local C = MovementConfig
	local DT = 1 / 60

	describe("MovementMath accel / decel", function()
		it("approach moves linearly and never overshoots", function()
			expect(mm.approach(0, 10, 5, 1)).toBe(5)
			expect(mm.approach(0, 10, 50, 1)).toBe(10)
			expect(mm.approach(10, 0, 5, 1)).toBe(5)
			expect(mm.approach(3, 0, 50, 1)).toBe(0)
		end)

		it("reaches sprint speed from rest in 0.2 s (+- 1 frame)", function()
			local v, t = 0, 0
			while v < C.SPRINT_SPEED do
				v = mm.groundApproach(v, C.SPRINT_SPEED, DT)
				t += DT
			end
			expect(math.abs(t - 0.2) <= DT + 1e-9).toBeTruthy()
		end)

		it("stops from sprint in 0.15 s (+- 1 frame), faster than it accelerates", function()
			local v, t = C.SPRINT_SPEED, 0
			while v > 0 do
				v = mm.groundApproach(v, 0, DT)
				t += DT
			end
			expect(math.abs(t - 0.15) <= DT + 1e-9).toBeTruthy()
		end)

		it("air control cannot add speed above the cap", function()
			expect(mm.airApproach(10, 100, 16, 1)).toBe(16)
			expect(mm.airApproach(30, 100, 30, 1)).toBe(30)
			expect(mm.airApproach(30, 0, 30, 0.1)).toBeCloseTo(28)
		end)

		it("air cap is the takeoff speed but never below walk pace", function()
			expect(mm.airCap(30, 1)).toBe(30)
			expect(mm.airCap(0, 1)).toBe(16)
			expect(mm.airCap(0, 1.5)).toBe(24)
		end)
	end)

	describe("MovementMath slide", function()
		it("start speed = max(entry, sprint) + 8, capped", function()
			expect(mm.slideStartSpeed(20)).toBe(32)
			expect(mm.slideStartSpeed(24)).toBe(32)
			expect(mm.slideStartSpeed(30)).toBe(38)
			expect(mm.slideStartSpeed(39)).toBe(40)
		end)

		it("flat slide from 32 to the 12 exit speed takes 0.8 s (+- 1 frame)", function()
			local v, t = mm.slideStartSpeed(24), 0
			while v > C.SLIDE_EXIT_SPEED do
				v = mm.slideSpeed(v, 0, DT)
				t += DT
			end
			expect(math.abs(t - (32 - 12) / 25) <= DT + 1e-9).toBeTruthy()
		end)

		it("downhill speeds up, uphill brakes harder, cap holds", function()
			expect(mm.slideSpeed(30, 0.5, 1)).toBeCloseTo(30 - 25 + 20)
			expect(mm.slideSpeed(30, -0.5, 0.1)).toBeLessThanOrEqual(30 - 4.4)
			expect(mm.slideSpeed(39, 1, 1)).toBe(40)
			expect(mm.slideSpeed(5, -1, 1)).toBe(0)
		end)

		it("slide-jump keeps horizontal speed up to the cap", function()
			expect(mm.slideJumpSpeed(25)).toBe(25)
			expect(mm.slideJumpSpeed(38)).toBe(32)
		end)

		it("slope sign: flat 0, uphill negative, downhill positive", function()
			expect(mm.slopeSinDownhill(0, 1, 0, 1, 0)).toBe(0)
			-- plane rising toward +x: normal (-1, 1, 0)/sqrt2; moving +x is uphill
			local n = 1 / math.sqrt(2)
			expect(mm.slopeSinDownhill(-n, n, 0, 1, 0)).toBeCloseTo(-n, 1e-9)
			expect(mm.slopeSinDownhill(-n, n, 0, -1, 0)).toBeCloseTo(n, 1e-9)
			expect(mm.slopeSinDownhill(0, 0, 0, 1, 0)).toBe(0)
		end)
	end)

	describe("MovementMath stamina", function()
		it("full stamina is STAMINA_MAX s of sprint and drains 1:1 (faster with a drain multiplier)", function()
			local st = mm.newStamina(1)
			expect(st.value).toBe(C.STAMINA_MAX)
			st = mm.stepStamina(st, true, 1.5, 1)
			expect(st.value).toBeCloseTo(C.STAMINA_MAX - 1.5)
			expect(mm.stepStamina(st, true, 1, 1, 1.5).value).toBeCloseTo(C.STAMINA_MAX - 3)
			st = mm.stepStamina(st, true, 50, 1)
			expect(st.value).toBe(0)
		end)

		it("regen waits STAMINA_REGEN_DELAY after use, then refills at STAMINA_REGEN_RATE", function()
			local st = mm.stepStamina(mm.newStamina(1), true, 50, 1)
			expect(st.value).toBe(0)
			st = mm.stepStamina(st, false, C.STAMINA_REGEN_DELAY - 0.1, 1)
			expect(st.value).toBe(0)
			st = mm.stepStamina(st, false, 0.3, 1) -- delay ends 0.1 s into this step
			expect(st.value).toBeCloseTo(0.2 * C.STAMINA_REGEN_RATE)
			st = mm.stepStamina(st, false, 50, 1)
			expect(st.value).toBe(C.STAMINA_MAX)
		end)

		it("spending resets the regen delay", function()
			local st = mm.spendStamina(mm.newStamina(1), 0.5)
			expect(st.value).toBeCloseTo(C.STAMINA_MAX - 0.5)
			expect(mm.stepStamina(st, false, C.STAMINA_REGEN_DELAY - 0.1, 1).value).toBeCloseTo(C.STAMINA_MAX - 0.5)
		end)

		it("MoveStaminaMult scales the maximum only", function()
			expect(mm.newStamina(1.5).value).toBeCloseTo(C.STAMINA_MAX * 1.5)
			expect(mm.stepStamina(mm.newStamina(1), false, 50, 1.5).value).toBeCloseTo(C.STAMINA_MAX * 1.5)
			expect(mm.stepStamina({ value = C.STAMINA_MAX, regenTimer = 5 }, false, 1, 0.5).value).toBeCloseTo(
				C.STAMINA_MAX * 0.5
			)
		end)

		it("ground speed: overspeed bleeds at OVERSPEED_DECEL while moving, a stop uses GROUND_DECEL", function()
			-- sprint released: 24 -> 16 in 0.2 s
			local v = C.SPRINT_SPEED
			for _ = 1, 12 do
				v = mm.groundApproach(v, C.WALK_SPEED, 1 / 60)
			end
			expect(v).toBeCloseTo(C.SPRINT_SPEED - C.OVERSPEED_DECEL * 0.2, 1e-6)
			expect(mm.groundApproach(C.SPRINT_SPEED, 0, 0.1)).toBeCloseTo(C.SPRINT_SPEED - C.GROUND_DECEL * 0.1)
		end)

		it("spring settles on the target and is stable at a long frame", function()
			local x, v = 70, 0
			for _ = 1, 120 do
				x, v = mm.springStep(x, v, 78, C.FOV_SPRING_FREQ, C.FOV_SPRING_DAMPING, 1 / 60)
			end
			expect(x).toBeCloseTo(78, 0.05)
			local y, w = mm.springStep(70, 0, 78, C.FOV_SPRING_FREQ, C.FOV_SPRING_DAMPING, 0.1)
			expect(y > 70 and y < 90 and w == w).toBeTruthy()
		end)

		it("tactical sprint kicks the FOV further than sprint", function()
			expect(mm.fovTarget("Sprint", true) > mm.fovTarget("Sprint", false)).toBeTruthy()
		end)
	end)

	describe("MovementMath jump / coyote / buffer / mantle", function()
		it("jump velocity = sqrt(2 g h)", function()
			expect(mm.jumpVelocity(196.2)).toBeCloseTo(math.sqrt(2 * 196.2 * 5))
			expect(mm.jumpVelocity(196.2)).toBeCloseTo(44.3, 0.05)
			expect(mm.jumpVelocity()).toBeCloseTo(mm.jumpVelocity(196.2))
		end)

		it("coyote and buffer windows at the edge times", function()
			expect(mm.coyoteOpen(0.12)).toBeTruthy()
			expect(mm.coyoteOpen(0.1201)).toBeFalsy()
			expect(mm.bufferOpen(0.15)).toBeTruthy()
			expect(mm.bufferOpen(0.1501)).toBeFalsy()
		end)

		it("mantle height range is inclusive 2..4.5", function()
			expect(mm.mantleHeightOk(1.99)).toBeFalsy()
			expect(mm.mantleHeightOk(2)).toBeTruthy()
			expect(mm.mantleHeightOk(4.5)).toBeTruthy()
			expect(mm.mantleHeightOk(4.51)).toBeFalsy()
			expect(mm.mantleHeightOk(7)).toBeFalsy()
		end)

		it("mantle progress eases 0 -> 1 over MANTLE_TIME", function()
			expect(mm.mantleAlpha(0)).toBe(0)
			expect(mm.mantleAlpha(C.MANTLE_TIME / 2)).toBeCloseTo(0.5)
			expect(mm.mantleAlpha(C.MANTLE_TIME)).toBe(1)
			expect(mm.mantleAlpha(5)).toBe(1)
		end)
	end)

	describe("MovementMath guard", function()
		it("allowedDisplacement grows with ping, capped at 0.5 s", function()
			local base = 40 * 1.25 * 0.1 + 4
			expect(mm.allowedDisplacement(0.1, 40, 0)).toBeCloseTo(base)
			expect(mm.allowedDisplacement(0.1, 40, 0.25)).toBeCloseTo(base + 10)
			expect(mm.allowedDisplacement(0.1, 40, 0.5)).toBeCloseTo(base + 20)
			expect(mm.allowedDisplacement(0.1, 40, 3)).toBeCloseTo(base + 20)
			expect(mm.allowedDisplacement(0.1, 40, 0, 2)).toBeCloseTo(40 * 2 * 1.25 * 0.1 + 4)
		end)

		local function sample(
			x: number,
			y: number,
			z: number,
			grounded: boolean?,
			height: number?
		): MovementMath.GuardSample
			return { x = x, y = y, z = z, height = height or 0, grounded = if grounded == nil then true else grounded }
		end

		it("normal sprinting never trips the guard", function()
			local g = mm.newGuardState()
			for i = 0, 100 do
				local v
				g, v = mm.guardStep(g, sample(i * 2.4, 3, 0), 0.1, 0.05, 1)
				expect(v).toBeNil()
			end
		end)

		it("a 100 stud jump is an immediate teleport violation and keeps the last trusted position", function()
			local g = mm.newGuardState()
			g = mm.guardStep(g, sample(0, 3, 0), 0.1, 0, 1)
			local g2, v = mm.guardStep(g, sample(100, 3, 0), 0.1, 0, 1)
			expect(v ~= nil and v.check).toBe("teleport")
			expect(g2.x).toBe(0)
		end)

		it("sustained 1.4x over the tolerated speed (70 studs/s) fills the bucket and trips it", function()
			local g = mm.newGuardState()
			g = mm.guardStep(g, sample(0, 3, 0), 0.1, 0, 1)
			local tripped: string? = nil
			local x = 0
			for _ = 1, 100 do
				x += 40 * 1.25 * 1.4 * 0.1
				local v
				g, v = mm.guardStep(g, sample(x, 3, 0), 0.1, 0, 1)
				if v then
					tripped = v.check
					break
				end
			end
			expect(tripped).toBe("bucket")
		end)

		it("a 100 stud/s speed hack (WalkSpeed 100) trips within about 0.5 s", function()
			local g = mm.newGuardState()
			g = mm.guardStep(g, sample(0, 3, 0), 0.1, 0.05, 1)
			local samples = 0
			local tripped = false
			while not tripped and samples < 50 do
				samples += 1
				local v
				g, v = mm.guardStep(g, sample(samples * 10, 3, 0), 0.1, 0.05, 1)
				tripped = v ~= nil
			end
			expect(tripped).toBeTruthy()
			expect(samples <= 6).toBeTruthy()
		end)

		it("a normal slide at the 40 stud/s cap never trips, even with jitter bursts", function()
			local g = mm.newGuardState()
			g = mm.guardStep(g, sample(0, 3, 0), 0.1, 0.1, 1)
			local x = 0
			for i = 1, 200 do
				x += if i % 5 == 0 then 8 else 3.2 -- one 2x burst in five samples
				local v
				g, v = mm.guardStep(g, sample(x, 3, 0), 0.1, 0.1, 1)
				expect(v).toBeNil()
			end
		end)

		it("a lag spike (ping 0.3 s, 0.5 s gap) at sprint speed does not trip", function()
			local g = mm.newGuardState()
			g = mm.guardStep(g, sample(0, 3, 0), 0.1, 0.3, 1)
			local _, v = mm.guardStep(g, sample(24 * 0.5, 3, 0), 0.5, 0.3, 1)
			expect(v).toBeNil()
		end)

		it("hovering above the ground for GUARD_FLY_TIME trips the fly check; descending resets it", function()
			local g = mm.newGuardState()
			g = mm.guardStep(g, sample(0, 20, 0, false, 15), 0.1, 0, 1)
			local tripped: string? = nil
			for _ = 1, 40 do
				local v
				g, v = mm.guardStep(g, sample(0, 20, 0, false, 15), 0.1, 0, 1)
				if v then
					tripped = v.check
					break
				end
			end
			expect(tripped).toBe("fly")

			local h = mm.newGuardState()
			h = mm.guardStep(h, sample(0, 40, 0, false, 30), 0.1, 0, 1)
			local y = 40
			for _ = 1, 20 do
				y -= 1
				local v
				h, v = mm.guardStep(h, sample(0, y, 0, false, y - 10), 0.1, 0, 1)
				expect(v).toBeNil()
			end
		end)

		it("rising far above the last grounded height trips the bucket within a few samples", function()
			local g = mm.newGuardState()
			g = mm.guardStep(g, sample(0, 3, 0), 0.1, 0, 1)
			local tripped: string? = nil
			for _ = 1, 5 do
				local v
				g, v = mm.guardStep(g, sample(0, 3 + 25, 0, false, 5), 0.1, 0, 1)
				if v then
					tripped = v.check
					break
				end
			end
			expect(tripped).toBe("bucket")
		end)
	end)

	describe("MovementMath feel helpers", function()
		it("FOV target: base, sprint kick, slide kick", function()
			expect(mm.fovTarget("Walk")).toBe(70)
			expect(mm.fovTarget("Sprint")).toBe(78)
			expect(mm.fovTarget("Slide")).toBe(82)
		end)

		it("landing dip scales with impact, is capped, and ignores soft landings", function()
			expect(mm.landingDip(10)).toBe(0)
			expect(mm.landingDip(30)).toBeCloseTo(0.3)
			expect(mm.landingDip(200)).toBe(0.5)
			expect(mm.recoverDip(0.5, C.LAND_RECOVER_TIME)).toBeCloseTo(0)
			expect(mm.recoverDip(0.5, 0.1)).toBeCloseTo(0.25)
		end)

		it("lerp factor is 0 at dt 0 and approaches 1", function()
			expect(mm.lerpFactor(0, 0.1)).toBe(0)
			expect(mm.lerpFactor(10, 0.1)).toBeCloseTo(1, 1e-6)
			expect(mm.lerpFactor(1, 0)).toBe(1)
		end)

		it("bob offsets are zero at amplitude 0 and bounded by the amplitudes", function()
			local x0, y0 = mm.bobOffsets(0.3, 0)
			expect(x0).toBe(0)
			expect(y0).toBe(0)
			for i = 0, 20 do
				local x, y = mm.bobOffsets(i / 20, 1)
				expect(math.abs(x) <= C.BOB_AMP_X + 1e-9).toBeTruthy()
				expect(math.abs(y) <= C.BOB_AMP_Y + 1e-9).toBeTruthy()
			end
		end)
	end)

	describe("Balance regression (movement.md section 8)", function()
		-- Owner tuning 2026-12-02 (+60 % stamina, faster regen) moved the net from -10 to about -3.5 studs per cycle: plain
		-- sprinting still does not outrun a sprinting zombie. A tactical sprint burst is NOT included here and makes the cycle
		-- positive (reported to the owner; TAC_SPRINT_* are the knobs).
		it("a full sprint cycle against a sprinting zombie still nets negative: route, do not outrun", function()
			local zombie = 0.92 * C.SPRINT_SPEED
			local gain = (C.SPRINT_SPEED - zombie) * C.STAMINA_MAX -- about 12.3 studs gained while stamina lasts
			expect(gain).toBeCloseTo(12.3, 0.1)
			local refill = C.STAMINA_REGEN_DELAY + C.STAMINA_MAX / C.STAMINA_REGEN_RATE -- 0.6 s delay + 2 s refill
			expect(refill).toBeCloseTo(2.6)
			local loss = (zombie - C.WALK_SPEED) * refill -- about 15.8 studs lost while walking
			expect(gain - loss < 0).toBeTruthy()
			expect(gain - loss).toBeCloseTo(-3.5, 0.2)
		end)

		it("slide average speed is about sprinter speed", function()
			expect((mm.slideStartSpeed(24) + C.SLIDE_EXIT_SPEED) / 2).toBeCloseTo(22)
		end)
	end)
end
