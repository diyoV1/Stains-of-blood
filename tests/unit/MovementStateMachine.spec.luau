--!strict
-- Unit tests for implementation/shared/MovementStateMachine.luau: every transition row of architecture/movement.md
-- section 4 (allowed and forbidden), coyote time, jump buffer, stamina interplay, slide-jump carry, mantle, locking.

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local MovementConfig = require("../../implementation/shared/MovementConfig")
local MovementMath = require("../../implementation/shared/MovementMath")
local MovementStateMachine = require("../../implementation/shared/MovementStateMachine")

type State = MovementStateMachine.State
type Inputs = MovementStateMachine.Inputs
type Sensors = MovementStateMachine.Sensors

local C = MovementConfig
local DT = 1 / 60
local mm = MovementMath.new(C)
local sm = MovementStateMachine.new(C, mm)

local function inputs(over: { [string]: any }?): Inputs
	local i: any = {
		moveMag = 0,
		forwardDot = 1,
		sprintWanted = false,
		sprintPressed = false,
		crouchPressed = false,
		jumpPressed = false,
		jumpHeld = false,
		locked = false,
		sprintBlocked = false,
		speedMult = 1,
		staminaMult = 1,
	}
	if over then
		for k, v in over do
			i[k] = v
		end
	end
	return i :: Inputs
end

local function sensors(over: { [string]: any }?): Sensors
	local s: any = {
		grounded = true,
		slopeSin = 0,
		headroomClear = true,
		ledgeHeight = nil,
		ledgeClear = true,
		fallSpeed = 0,
	}
	if over then
		for k, v in over do
			s[k] = v
		end
	end
	return s :: Sensors
end

-- Steps `frames` frames; asserts every mode change obeys canTransition (and that the machine never errors).
local function run(state: State, frames: number, inp: Inputs, sen: Sensors): State
	local s = state
	for _ = 1, frames do
		local before = s.mode
		s = sm.step(s, inp, sen, DT)
		assert(sm.canTransition(before, s.mode), "illegal transition " .. before .. " -> " .. s.mode)
	end
	return s
end

local function hasEvent(s: State, name: string): boolean
	return table.find(s.events, name) ~= nil
end

local RUN = { moveMag = 1, sprintWanted = true }

-- A sprinting state at full speed on the ground.
local function sprinting(): State
	return run(sm.initial(), 30, inputs(RUN), sensors())
end

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("MovementStateMachine ground states", function()
		it("starts Idle and does not mutate the input state", function()
			local s0 = sm.initial()
			expect(s0.mode).toBe("Idle")
			local s1 = sm.step(s0, inputs({ moveMag = 1 }), sensors(), DT)
			expect(s0.mode).toBe("Idle")
			expect(s1.mode).toBe("Walk")
		end)

		it("Idle -> Walk -> Idle follows move input; speed ramps with the accel / decel curves", function()
			local s = sm.initial()
			s = run(s, 12, inputs({ moveMag = 1 }), sensors()) -- 0.2 s
			expect(s.mode).toBe("Walk")
			expect(s.speed).toBe(C.WALK_SPEED)
			s = run(s, 10, inputs(), sensors())
			expect(s.mode).toBe("Idle")
			expect(s.speed).toBe(0)
		end)

		it("reaches sprint speed 0.2 s (+- 1 frame) after a sprint start", function()
			local s = sm.initial()
			local frames = 0
			while s.speed < C.SPRINT_SPEED and frames < 100 do
				s = sm.step(s, inputs(RUN), sensors(), DT)
				frames += 1
			end
			expect(s.mode).toBe("Sprint")
			expect(math.abs(frames * DT - 0.2) <= DT * 1.5).toBeTruthy()
		end)

		it("Walk -> Sprint needs: sprint wanted, moving, forward (dot > 0.5), stamina >= 0.5, grounded", function()
			local base = run(sm.initial(), 20, inputs({ moveMag = 1 }), sensors())
			expect(run(base, 2, inputs(RUN), sensors()).mode).toBe("Sprint")
			expect(run(base, 2, inputs({ moveMag = 1, sprintWanted = true, forwardDot = 0.4 }), sensors()).mode).toBe(
				"Walk"
			)
			expect(run(base, 2, inputs({ moveMag = 1, sprintWanted = true, forwardDot = 0.6 }), sensors()).mode).toBe(
				"Sprint"
			)
			expect(run(base, 2, inputs({ moveMag = 1, sprintWanted = true, sprintBlocked = true }), sensors()).mode).toBe(
				"Walk"
			)
			local tired = table.clone(base)
			tired.stamina = { value = 0.4, regenTimer = 0 }
			expect(run(tired, 1, inputs(RUN), sensors()).mode).toBe("Walk")
			tired.stamina = { value = 0.5, regenTimer = 0 }
			expect(run(tired, 1, inputs(RUN), sensors()).mode).toBe("Sprint")
		end)

		it("Sprint -> Walk on release, on lost forward input, on fire/ADS, and when stamina hits 0", function()
			local s = sprinting()
			expect(s.mode).toBe("Sprint")
			expect(run(s, 1, inputs({ moveMag = 1 }), sensors()).mode).toBe("Walk")
			expect(run(s, 1, inputs({ moveMag = 1, sprintWanted = true, forwardDot = 0 }), sensors()).mode).toBe("Walk")
			expect(run(s, 1, inputs({ moveMag = 1, sprintWanted = true, sprintBlocked = true }), sensors()).mode).toBe(
				"Walk"
			)
			expect(run(s, 1, inputs({ sprintWanted = true }), sensors()).mode).toBe("Idle")
			local out = s
			local frames = 0
			while out.mode == "Sprint" and frames < 600 do
				out = sm.step(out, inputs(RUN), sensors(), DT)
				frames += 1
			end
			expect(out.mode).toBe("Walk")
			expect(out.stamina.value).toBeCloseTo(0, 1e-6)
		end)

		it("sprinting drains STAMINA_MAX s of stamina (about STAMINA_MAX s of sprint from full)", function()
			local s = sm.initial()
			local frames = 0
			repeat
				s = sm.step(s, inputs(RUN), sensors(), DT)
				frames += 1
			until s.mode ~= "Sprint" and frames > 1 or frames > 900
			expect(math.abs(frames * DT - C.STAMINA_MAX) <= 0.1).toBeTruthy()
		end)

		it("stamina refills after the regen delay while walking", function()
			local s = run(sm.initial(), 8 * 60, inputs(RUN), sensors())
			expect(s.stamina.value).toBeCloseTo(0, 1e-6)
			s = run(s, 3 * 60 + 5, inputs({ moveMag = 1 }), sensors())
			expect(s.stamina.value).toBeCloseTo(C.STAMINA_MAX, 1e-6)
		end)

		it("MoveStaminaMult lengthens the sprint", function()
			local s = sm.initial()
			s.stamina = mm.newStamina(2)
			local frames = 0
			repeat
				s = sm.step(s, inputs({ moveMag = 1, sprintWanted = true, staminaMult = 2 }), sensors(), DT)
				frames += 1
			until s.mode ~= "Sprint" and frames > 1 or frames > 1200
			expect(math.abs(frames * DT - 2 * C.STAMINA_MAX) <= 0.1).toBeTruthy()
		end)

		it("MoveSpeedMult scales walk speed", function()
			local s = run(sm.initial(), 30, inputs({ moveMag = 1, speedMult = 1.25 }), sensors())
			expect(s.speed).toBeCloseTo(20)
		end)
	end)

	describe("MovementStateMachine crouch and slide", function()
		it("crouch toggles on press; stand-up needs headroom; jump un-crouches", function()
			local s = run(sm.initial(), 2, inputs(), sensors())
			s = sm.step(s, inputs({ crouchPressed = true }), sensors(), DT)
			expect(s.mode).toBe("Crouch")
			s = run(s, 3, inputs(), sensors())
			expect(s.mode).toBe("Crouch")
			local blocked = sm.step(s, inputs({ crouchPressed = true }), sensors({ headroomClear = false }), DT)
			expect(blocked.mode).toBe("Crouch")
			expect(sm.step(s, inputs({ crouchPressed = true }), sensors(), DT).mode).toBe("Idle")
			local jumped = sm.step(s, inputs({ jumpPressed = true }), sensors(), DT)
			expect(jumped.mode).toBe("Air")
			expect(hasEvent(jumped, "Jump")).toBeTruthy()
			local stuck = sm.step(s, inputs({ jumpPressed = true }), sensors({ headroomClear = false }), DT)
			expect(stuck.mode).toBe("Crouch")
		end)

		it("crouch speed is 8", function()
			local s = sm.step(sm.initial(), inputs({ crouchPressed = true, moveMag = 1 }), sensors(), DT)
			s = run(s, 30, inputs({ moveMag = 1 }), sensors())
			expect(s.mode).toBe("Crouch")
			expect(s.speed).toBe(C.CROUCH_SPEED)
		end)

		it("Sprint -> Slide on crouch: start speed 32, stamina -0.5, event, FOV state", function()
			local s = sprinting()
			local before = s.stamina.value
			local sl = sm.step(s, inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }), sensors(), DT)
			expect(sl.mode).toBe("Slide")
			expect(sl.speed).toBe(32)
			expect(hasEvent(sl, "SlideStart")).toBeTruthy()
			expect(sl.stamina.value).toBeCloseTo(before - 0.5, 1e-6)
		end)

		it("slide is refused below entry speed, on cooldown, or without stamina (becomes a crouch)", function()
			local walkS = run(sm.initial(), 30, inputs({ moveMag = 1 }), sensors())
			expect(sm.step(walkS, inputs({ moveMag = 1, crouchPressed = true }), sensors(), DT).mode).toBe("Crouch")
			local s = sprinting()
			local cd = table.clone(s)
			cd.slideCooldown = 0.3
			expect(sm.step(cd, inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }), sensors(), DT).mode).toBe(
				"Crouch"
			)
			local low = table.clone(s)
			low.stamina = { value = 0.4, regenTimer = 0 }
			expect(sm.step(low, inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }), sensors(), DT).mode).toBe(
				"Crouch"
			)
		end)

		it("flat slide ends in Crouch after about 0.8 s", function()
			local s =
				sm.step(sprinting(), inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }), sensors(), DT)
			local frames = 0
			while s.mode == "Slide" and frames < 200 do
				s = sm.step(s, inputs({ moveMag = 1, sprintWanted = true }), sensors(), DT)
				frames += 1
			end
			expect(s.mode).toBe("Crouch")
			expect(math.abs(frames * DT - 0.8) <= 0.05).toBeTruthy()
		end)

		it("downhill slide goes further and lasts longer; uphill is shorter; speed never exceeds 40", function()
			local function slideLength(slope: number): (number, number)
				local s = sm.step(
					sprinting(),
					inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }),
					sensors(),
					DT
				)
				local dist, peak = 0, 0
				local frames = 0
				while s.mode == "Slide" and frames < 400 do
					s = sm.step(s, inputs({ moveMag = 1, sprintWanted = true }), sensors({ slopeSin = slope }), DT)
					dist += s.speed * DT
					peak = math.max(peak, s.speed)
					frames += 1
				end
				return dist, peak
			end
			local flat = slideLength(0)
			local down, peak = slideLength(0.5)
			local up = slideLength(-0.5)
			expect(down > flat).toBeTruthy()
			expect(up < flat).toBeTruthy()
			expect(peak <= C.SLIDE_SPEED_CAP).toBeTruthy()
		end)

		it("slide cannot last past SLIDE_MAX_TIME even on a steep hill", function()
			local s =
				sm.step(sprinting(), inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }), sensors(), DT)
			local frames = 0
			while s.mode == "Slide" and frames < 400 do
				s = sm.step(s, inputs({ moveMag = 1, sprintWanted = true }), sensors({ slopeSin = 1 }), DT)
				frames += 1
			end
			expect(math.abs(frames * DT - C.SLIDE_MAX_TIME) <= 0.05).toBeTruthy()
		end)

		it("Slide -> Sprint on sprint press + forward, only after SLIDE_MIN_TIME", function()
			local s =
				sm.step(sprinting(), inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }), sensors(), DT)
			local early = sm.step(s, inputs({ moveMag = 1, sprintWanted = true, sprintPressed = true }), sensors(), DT)
			expect(early.mode).toBe("Slide")
			s = run(s, 20, inputs({ moveMag = 1, sprintWanted = true }), sensors()) -- 0.33 s
			expect(s.mode).toBe("Slide")
			local cancel = sm.step(s, inputs({ moveMag = 1, sprintWanted = true, sprintPressed = true }), sensors(), DT)
			expect(cancel.mode).toBe("Sprint")
			local noForward = sm.step(
				s,
				inputs({ moveMag = 1, sprintWanted = true, sprintPressed = true, forwardDot = 0 }),
				sensors(),
				DT
			)
			expect(noForward.mode).toBe("Slide")
		end)

		it("Slide -> Air when the ground disappears", function()
			local s =
				sm.step(sprinting(), inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }), sensors(), DT)
			s = sm.step(s, inputs(RUN), sensors({ grounded = false }), DT)
			expect(s.mode).toBe("Air")
		end)
	end)

	describe("MovementStateMachine jump, coyote, buffer, slide-jump", function()
		it("grounded jump goes to Air with a Jump event and keeps sprint speed", function()
			local s = sprinting()
			local j = sm.step(s, inputs({ moveMag = 1, sprintWanted = true, jumpPressed = true }), sensors(), DT)
			expect(j.mode).toBe("Air")
			expect(hasEvent(j, "Jump")).toBeTruthy()
			expect(j.speed).toBeCloseTo(C.SPRINT_SPEED)
		end)

		it("ignores the still-grounded sensor right after a jump, then lands", function()
			local s = sm.step(sm.initial(), inputs({ jumpPressed = true }), sensors(), DT)
			s = run(s, 3, inputs(), sensors()) -- 0.05 s, sensor still says grounded
			expect(s.mode).toBe("Air")
			s = run(s, 10, inputs(), sensors({ grounded = false }))
			s = sm.step(s, inputs(), sensors({ fallSpeed = 44 }), DT)
			expect(s.mode).toBe("Idle")
			expect(hasEvent(s, "Land")).toBeTruthy()
			expect(s.landImpact).toBe(44)
		end)

		it("coyote: jump within 0.12 s after walking off a ledge works, later does not, and only once", function()
			local walking = run(sm.initial(), 20, inputs({ moveMag = 1 }), sensors())
			local air = sm.step(walking, inputs({ moveMag = 1 }), sensors({ grounded = false }), DT)
			expect(air.mode).toBe("Air")
			local t = 0.1
			local early = run(air, 5, inputs({ moveMag = 1 }), sensors({ grounded = false })) -- 0.1 s in the air
			expect(t > 0).toBeTruthy()
			local j = sm.step(early, inputs({ moveMag = 1, jumpPressed = true }), sensors({ grounded = false }), 0.02)
			expect(hasEvent(j, "CoyoteJump")).toBeTruthy()
			local again = sm.step(j, inputs({ jumpPressed = true }), sensors({ grounded = false }), DT)
			expect(hasEvent(again, "CoyoteJump")).toBeFalsy()

			local late = run(air, 8, inputs({ moveMag = 1 }), sensors({ grounded = false })) -- 0.133 s + 1 frame
			local lateJump =
				sm.step(late, inputs({ moveMag = 1, jumpPressed = true }), sensors({ grounded = false }), DT)
			expect(hasEvent(lateJump, "CoyoteJump")).toBeFalsy()
		end)

		it("coyote: a jump pressed on the very frame the ground is lost still fires", function()
			local s = run(sm.initial(), 2, inputs(), sensors())
			s = sm.step(s, inputs({ jumpPressed = true }), sensors({ grounded = false }), DT)
			expect(hasEvent(s, "CoyoteJump")).toBeTruthy()
		end)

		it("a real jump does not allow a coyote jump afterwards", function()
			local s = sm.step(sm.initial(), inputs({ jumpPressed = true }), sensors(), DT)
			s = run(s, 8, inputs(), sensors({ grounded = false }))
			s = sm.step(s, inputs({ jumpPressed = true }), sensors({ grounded = false }), DT)
			expect(hasEvent(s, "CoyoteJump")).toBeFalsy()
		end)

		it("jump buffer: pressed up to 0.15 s before landing jumps on landing, 0.2 s before does not", function()
			local function landWithPressAt(framesBeforeLanding: number): State
				local s = sm.step(sm.initial(), inputs({ jumpPressed = true }), sensors(), DT)
				s = run(s, 12, inputs(), sensors({ grounded = false })) -- 0.2 s, past LAND_IGNORE_TIME
				-- press, wait, then touch down
				s = sm.step(s, inputs({ jumpPressed = true }), sensors({ grounded = false }), DT)
				s = run(s, framesBeforeLanding, inputs(), sensors({ grounded = false }))
				return sm.step(s, inputs(), sensors({ fallSpeed = 30 }), DT)
			end
			local ok = landWithPressAt(7) -- press 8 frames (0.133 s) before the landing frame
			expect(hasEvent(ok, "Land")).toBeTruthy()
			expect(hasEvent(ok, "Jump")).toBeTruthy()
			expect(ok.mode).toBe("Air")
			local tooEarly = landWithPressAt(11) -- 0.2 s
			expect(hasEvent(tooEarly, "Jump")).toBeFalsy()
			expect(tooEarly.mode).toBe("Idle")
		end)

		it("landing returns to the previous ground state (Sprint stays Sprint when still held)", function()
			local s =
				sm.step(sprinting(), inputs({ moveMag = 1, sprintWanted = true, jumpPressed = true }), sensors(), DT)
			s = run(s, 12, inputs(RUN), sensors({ grounded = false }))
			s = sm.step(s, inputs(RUN), sensors({ fallSpeed = 40 }), DT)
			expect(s.mode).toBe("Sprint")
		end)

		it("air control never adds speed beyond the takeoff speed", function()
			local s = sm.step(sm.initial(), inputs({ moveMag = 1, jumpPressed = true }), sensors(), DT)
			s = run(s, 30, inputs({ moveMag = 1, sprintWanted = true }), sensors({ grounded = false }))
			expect(s.speed <= C.WALK_SPEED + 1e-9).toBeTruthy()
			expect(s.mode).toBe("Air")
		end)

		it("slide-jump keeps horizontal speed (capped at 32) and starts a jump", function()
			local s =
				sm.step(sprinting(), inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }), sensors(), DT)
			s = run(s, 5, inputs({ moveMag = 1, sprintWanted = true }), sensors())
			local before = s.speed
			local j = sm.step(s, inputs({ moveMag = 1, sprintWanted = true, jumpPressed = true }), sensors(), DT)
			expect(j.mode).toBe("Air")
			expect(hasEvent(j, "SlideJump")).toBeTruthy()
			expect(j.speed <= C.SLIDE_JUMP_SPEED_CAP).toBeTruthy()
			expect(j.speed > C.SPRINT_SPEED - 3).toBeTruthy()
			expect(j.speed <= before).toBeTruthy()
			local downhill = sm.step(s, inputs({ jumpPressed = true }), sensors({ slopeSin = 1 }), DT)
			expect(downhill.speed <= C.SLIDE_JUMP_SPEED_CAP).toBeTruthy()
		end)

		-- One slide-jump cycle from a Slide: slide `slideFrames`, jump, stay airborne `airFrames`, press crouch on the last
		-- air frame, land. Returns the state after landing.
		local function cycle(slide: State, slideFrames: number, airFrames: number): State
			local held = inputs({ moveMag = 1, sprintWanted = true })
			local s = run(slide, slideFrames, held, sensors())
			s = sm.step(s, inputs({ moveMag = 1, sprintWanted = true, jumpPressed = true }), sensors(), DT)
			s = run(s, airFrames - 1, held, sensors({ grounded = false }))
			s = sm.step(
				s,
				inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }),
				sensors({ grounded = false }),
				DT
			)
			return sm.step(s, held, sensors({ fallSpeed = 30 }), DT)
		end

		it(
			"slide-jump chain: a crouch buffered before landing slides again above sprint speed, costing stamina",
			function()
				local s = sm.step(
					sprinting(),
					inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }),
					sensors(),
					DT
				)
				local pre = s.stamina.value
				s = cycle(s, 12, 30) -- 0.2 s slide, 0.5 s air: past the 0.6 s cooldown
				expect(s.mode).toBe("Slide")
				expect(hasEvent(s, "SlideStart")).toBeTruthy()
				expect(s.speed > C.SPRINT_SPEED).toBeTruthy()
				expect(s.stamina.value < pre).toBeTruthy()
			end
		)

		it("slide cooldown blocks a chain that is too fast (jump out at once, land in 0.3 s)", function()
			local s =
				sm.step(sprinting(), inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }), sensors(), DT)
			s = cycle(s, 1, 18)
			expect(s.mode ~= "Slide").toBeTruthy() -- lands back into sprint (momentum kept), no new slide
			expect(s.mode).toBe("Sprint")
		end)

		it(
			"chaining is stamina limited: every chained slide costs 0.5 and the chain ends when stamina runs out",
			function()
				local s = sm.step(
					sprinting(),
					inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }),
					sensors(),
					DT
				)
				-- faster regen (delay 0.6 s < one 0.7 s cycle) refunds part of each slide, so the chain is long but finite
				local slides = 1
				while slides < 200 do
					s = cycle(s, 12, 30)
					if s.mode ~= "Slide" then
						break
					end
					slides += 1
				end
				expect(slides >= 3).toBeTruthy()
				expect(slides < 200).toBeTruthy()
				expect(s.stamina.value < C.SLIDE_STAMINA_COST + 0.5).toBeTruthy()
			end
		)
	end)

	describe(
		"MovementStateMachine 2026-12-02 fixes (slide eligibility, slide cancel, tactical sprint, momentum)",
		function()
			local SPR = { moveMag = 1, sprintWanted = true }

			it(
				"BUG FIX: crouch right after sprint ended (Shift released) still slides, inside the grace window",
				function()
					local s = sprinting()
					s = sm.step(s, inputs({ moveMag = 1 }), sensors(), DT) -- sprint released: Walk, speed starts bleeding
					expect(s.mode).toBe("Walk")
					s = run(s, 8, inputs({ moveMag = 1 }), sensors()) -- ~0.15 s later
					s = sm.step(s, inputs({ moveMag = 1, crouchPressed = true }), sensors(), DT)
					expect(s.mode).toBe("Slide")
				end
			)

			it("BUG FIX: a crouch after the grace window slides only if still fast enough", function()
				local s = sprinting()
				s = run(s, 30, inputs({ moveMag = 1 }), sensors()) -- 0.5 s after release: walking at 16
				local slow = sm.step(s, inputs({ moveMag = 1, crouchPressed = true }), sensors(), DT)
				expect(slow.mode).toBe("Crouch")
				local fast =
					sm.step(s, inputs({ moveMag = 1, crouchPressed = true }), sensors({ horizontalSpeed = 22 }), DT)
				expect(fast.mode).toBe("Slide")
			end)

			it("BUG FIX: sprint lost to the forward check (sharp turn) still slides on the next crouch", function()
				local s = sprinting()
				s = sm.step(s, inputs({ moveMag = 1, sprintWanted = true, forwardDot = 0 }), sensors(), DT)
				expect(s.mode).toBe("Walk")
				s = sm.step(s, inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }), sensors(), DT)
				expect(s.mode).toBe("Slide")
			end)

			it("releasing sprint bleeds speed over about 0.2 s instead of dropping at once", function()
				local s = sprinting()
				s = sm.step(s, inputs({ moveMag = 1 }), sensors(), DT)
				expect(s.speed > C.WALK_SPEED + 5).toBeTruthy()
				s = run(s, 12, inputs({ moveMag = 1 }), sensors())
				expect(s.speed).toBeCloseTo(C.WALK_SPEED, 1e-6)
			end)

			it("slide cancel: crouch during a slide stands up at once into sprint, keeping speed", function()
				local s = sm.step(
					sprinting(),
					inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }),
					sensors(),
					DT
				)
				s = run(s, 8, inputs(SPR), sensors()) -- 0.13 s > SLIDE_CANCEL_MIN_TIME
				local before = s.speed
				s = sm.step(s, inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }), sensors(), DT)
				expect(s.mode).toBe("Sprint")
				expect(hasEvent(s, "SlideCancel")).toBeTruthy()
				expect(s.speed > C.SPRINT_SPEED and s.speed <= before).toBeTruthy()
				local walk = sm.step(
					run(
						sm.step(
							sprinting(),
							inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }),
							sensors(),
							DT
						),
						8,
						inputs({ moveMag = 1 }),
						sensors()
					),
					inputs({ moveMag = 1, crouchPressed = true }),
					sensors(),
					DT
				)
				expect(walk.mode).toBe("Walk")
			end)

			it("slide cancel needs headroom and is ignored in the first SLIDE_CANCEL_MIN_TIME", function()
				local s = sm.step(
					sprinting(),
					inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }),
					sensors(),
					DT
				)
				local early =
					sm.step(s, inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }), sensors(), DT)
				expect(early.mode).toBe("Slide")
				s = run(s, 8, inputs(SPR), sensors())
				local blocked = sm.step(
					s,
					inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }),
					sensors({ headroomClear = false }),
					DT
				)
				expect(blocked.mode).toBe("Slide")
			end)

			it(
				"tactical sprint: burst at TAC_SPRINT_SPEED for TAC_SPRINT_TIME, then sprint, then a recharge",
				function()
					local s = sm.step(
						sprinting(),
						inputs({ moveMag = 1, sprintWanted = true, tacPressed = true }),
						sensors(),
						DT
					)
					expect(hasEvent(s, "TacStart")).toBeTruthy()
					s = run(s, 30, inputs(SPR), sensors())
					expect(s.speed).toBeCloseTo(C.TAC_SPRINT_SPEED, 1e-6)
					s = run(s, math.ceil(C.TAC_SPRINT_TIME * 60), inputs(SPR), sensors())
					expect(s.tacTime).toBe(0)
					expect(s.tacCooldown > 0).toBeTruthy()
					expect(s.speed).toBeCloseTo(C.SPRINT_SPEED, 1e-6)
					local again =
						sm.step(s, inputs({ moveMag = 1, sprintWanted = true, tacPressed = true }), sensors(), DT)
					expect(hasEvent(again, "TacStart")).toBeFalsy()
				end
			)

			it("tactical sprint ends when sprint ends and is not available from Walk", function()
				local w = sm.step(sm.initial(), inputs({ moveMag = 1, tacPressed = true }), sensors(), DT)
				expect(w.tacTime).toBe(0)
				local s =
					sm.step(sprinting(), inputs({ moveMag = 1, sprintWanted = true, tacPressed = true }), sensors(), DT)
				s = sm.step(s, inputs({ moveMag = 1 }), sensors(), DT)
				expect(s.tacTime).toBe(0)
			end)

			it("momentum: slide-jump lands into sprint and keeps speed above sprint for a moment", function()
				local s = sm.step(
					sprinting(),
					inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }),
					sensors(),
					DT
				)
				s = run(s, 3, inputs(SPR), sensors())
				s = sm.step(s, inputs({ moveMag = 1, sprintWanted = true, jumpPressed = true }), sensors(), DT)
				s = run(s, 24, inputs(SPR), sensors({ grounded = false }))
				s = sm.step(s, inputs(SPR), sensors({ fallSpeed = 30 }), DT)
				expect(s.mode).toBe("Sprint")
				expect(s.speed > C.SPRINT_SPEED + 3).toBeTruthy()
			end)
		end
	)

	describe("MovementStateMachine mantle", function()
		it("jump at a ledge between 2 and 4.5 studs with clearance mantles instead of jumping", function()
			local s = run(sm.initial(), 20, inputs({ moveMag = 1 }), sensors())
			local ledge = sensors({ ledgeHeight = 3.5 })
			local m = sm.step(s, inputs({ moveMag = 1, jumpPressed = true }), ledge, DT)
			expect(m.mode).toBe("Mantle")
			expect(hasEvent(m, "MantleStart")).toBeTruthy()
			expect(hasEvent(m, "Jump")).toBeFalsy()
		end)

		it("too low, too high, or no clearance: normal jump", function()
			local s = run(sm.initial(), 20, inputs({ moveMag = 1 }), sensors())
			for _, over in { { ledgeHeight = 1.5 }, { ledgeHeight = 6 }, { ledgeHeight = 3, ledgeClear = false } } do
				local m = sm.step(s, inputs({ moveMag = 1, jumpPressed = true }), sensors(over), DT)
				expect(m.mode).toBe("Air")
			end
		end)

		it("works from the air while jump is held, and from Sprint", function()
			local s =
				sm.step(sprinting(), inputs({ moveMag = 1, sprintWanted = true, jumpPressed = true }), sensors(), DT)
			s = run(s, 3, inputs({ moveMag = 1, sprintWanted = true }), sensors({ grounded = false }))
			local m = sm.step(
				s,
				inputs({ moveMag = 1, sprintWanted = true, jumpHeld = true }),
				sensors({ grounded = false, ledgeHeight = 4 }),
				DT
			)
			expect(m.mode).toBe("Mantle")
			local fromSprint = sm.step(
				sprinting(),
				inputs({ moveMag = 1, sprintWanted = true, jumpPressed = true }),
				sensors({ ledgeHeight = 3 }),
				DT
			)
			expect(fromSprint.mode).toBe("Mantle")
		end)

		it("mantle lasts 0.3 s, exits at 14 studs/s and keeps sprint when sprint is held", function()
			local s = sm.step(
				sprinting(),
				inputs({ moveMag = 1, sprintWanted = true, jumpPressed = true }),
				sensors({ ledgeHeight = 3 }),
				DT
			)
			local frames = 0
			while s.mode == "Mantle" and frames < 100 do
				s = sm.step(s, inputs({ moveMag = 1, sprintWanted = true }), sensors(), DT)
				frames += 1
			end
			expect(math.abs(frames * DT - C.MANTLE_TIME) <= DT * 1.5).toBeTruthy()
			expect(s.mode).toBe("Sprint")
			expect(hasEvent(s, "MantleEnd")).toBeTruthy()

			local w =
				sm.step(sm.initial(), inputs({ moveMag = 1, jumpPressed = true }), sensors({ ledgeHeight = 3 }), DT)
			w = run(w, 30, inputs({ moveMag = 1 }), sensors())
			expect(w.mode).toBe("Walk")
		end)
	end)

	describe("MovementStateMachine locking and transition table", function()
		it("LifeState lock: any state -> Locked, speed 0, no input effect; unlock returns to Idle", function()
			local s = sprinting()
			s = sm.step(
				s,
				inputs({ locked = true, moveMag = 1, sprintWanted = true, jumpPressed = true }),
				sensors(),
				DT
			)
			expect(s.mode).toBe("Locked")
			expect(s.speed).toBe(0)
			expect(#s.events).toBe(0)
			s = run(s, 5, inputs({ locked = true, moveMag = 1, jumpPressed = true, crouchPressed = true }), sensors())
			expect(s.mode).toBe("Locked")
			s = sm.step(s, inputs(), sensors(), DT)
			expect(s.mode).toBe("Idle")
			local air = sm.step(
				sm.step(sm.initial(), inputs({ locked = true }), sensors(), DT),
				inputs(),
				sensors({ grounded = false }),
				DT
			)
			expect(air.mode).toBe("Air")
		end)

		it("locks from Air, Slide and Mantle too", function()
			local slide =
				sm.step(sprinting(), inputs({ moveMag = 1, sprintWanted = true, crouchPressed = true }), sensors(), DT)
			expect(sm.step(slide, inputs({ locked = true }), sensors(), DT).mode).toBe("Locked")
			local mantle = sm.step(sm.initial(), inputs({ jumpPressed = true }), sensors({ ledgeHeight = 3 }), DT)
			expect(sm.step(mantle, inputs({ locked = true }), sensors(), DT).mode).toBe("Locked")
			local air = sm.step(sm.initial(), inputs({ jumpPressed = true }), sensors(), DT)
			expect(sm.step(air, inputs({ locked = true }), sensors(), DT).mode).toBe("Locked")
		end)

		it("canTransition: allowed rows and forbidden edges", function()
			expect(sm.canTransition("Walk", "Sprint")).toBeTruthy()
			expect(sm.canTransition("Sprint", "Slide")).toBeTruthy()
			expect(sm.canTransition("Slide", "Air")).toBeTruthy()
			expect(sm.canTransition("Air", "Mantle")).toBeTruthy()
			expect(sm.canTransition("Mantle", "Walk")).toBeTruthy()
			expect(sm.canTransition("Walk", "Slide")).toBeTruthy() -- 2026-12-02: slide by speed / grace, not the sprint flag
			expect(sm.canTransition("Idle", "Slide")).toBeTruthy()
			expect(sm.canTransition("Crouch", "Slide")).toBeFalsy()
			expect(sm.canTransition("Crouch", "Sprint")).toBeFalsy()
			expect(sm.canTransition("Slide", "Walk")).toBeTruthy() -- slide cancel without sprint wanted
			expect(sm.canTransition("Slide", "Mantle")).toBeFalsy()
			expect(sm.canTransition("Mantle", "Air")).toBeFalsy()
			expect(sm.canTransition("Locked", "Walk")).toBeFalsy()
			expect(sm.canTransition("Locked", "Sprint")).toBeFalsy()
			expect(sm.canTransition("Air", "Air")).toBeTruthy()
		end)

		it("fuzz: random input never makes an illegal hop, NaN speed or negative stamina", function()
			math.randomseed(12345)
			local s = sm.initial()
			for _ = 1, 20000 do
				local inp = inputs({
					moveMag = if math.random() < 0.7 then 1 else 0,
					forwardDot = math.random() * 2 - 1,
					sprintWanted = math.random() < 0.6,
					sprintPressed = math.random() < 0.05,
					crouchPressed = math.random() < 0.04,
					jumpPressed = math.random() < 0.05,
					jumpHeld = math.random() < 0.1,
					locked = math.random() < 0.002,
					sprintBlocked = math.random() < 0.03,
				})
				local sen = sensors({
					grounded = math.random() < 0.7,
					slopeSin = math.random() * 2 - 1,
					headroomClear = math.random() < 0.9,
					ledgeHeight = if math.random() < 0.1 then math.random() * 6 else nil,
					ledgeClear = math.random() < 0.8,
					fallSpeed = math.random() * 60,
				})
				-- A step may chain two legal hops (e.g. Crouch -> Walk -> Sprint when standing up while sprint is held);
				-- every single hop is checked by setMode, which errors on an illegal one.
				s = sm.step(s, inp, sen, DT)
				assert(
					s.speed == s.speed and s.speed >= 0 and s.speed <= C.SLIDE_SPEED_CAP + 1e-9,
					"bad speed " .. tostring(s.speed)
				)
				assert(s.stamina.value >= 0 and s.stamina.value <= C.STAMINA_MAX + 1e-9, "bad stamina")
			end
		end)
	end)
end
