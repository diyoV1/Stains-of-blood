--!strict
-- MovementStateMachine: pure player-movement state machine (architecture/movement.md section 4, D-014). No Roblox APIs.
-- step(state, inputs, sensors, dt) returns a NEW state (the input state is never mutated). Side effects the caller must
-- perform are reported as string events on state.events (valid for that step only):
--   "Jump"        left the ground by jumping        -> apply jumpVelocity upward (+ carry horizontal speed)
--   "CoyoteJump"  jumped shortly after walking off  -> same as Jump
--   "SlideJump"   jumped out of a slide             -> same as Jump; horizontal speed was capped by SLIDE_JUMP_SPEED_CAP
--   "SlideStart"  slide began                       -> caller fixes the slide direction
--   "SlideCancel" crouch during a slide stood up     -> (feel / sound hook only; speed is kept and bleeds off)
--   "TacStart"    tactical sprint burst began        -> (feel / sound hook only)
--   "Land"        touched down (state.landImpact is the downward speed)
--   "MantleStart" / "MantleEnd"                     -> caller moves the character along its ledge path
-- state.speed is the scalar horizontal speed the caller should achieve this frame; direction is the caller's business.
-- Config and MovementMath are injected (MovementStateMachine.new(cfg, mm)); see MovementMath for why shared modules do not
-- require each other.

export type StaminaState = { value: number, regenTimer: number }

export type Mode = "Idle" | "Walk" | "Sprint" | "Crouch" | "Slide" | "Air" | "Mantle" | "Locked"

export type State = {
	mode: string,
	modeTime: number,
	speed: number,
	stamina: StaminaState,
	slideCooldown: number,
	sincePress: number,
	sinceCrouchPress: number,
	leftByJump: boolean,
	prevGround: string,
	airCap: number,
	landImpact: number,
	sinceSprint: number, -- s since the last step that was in Sprint (slide grace window)
	tacTime: number, -- s left in the current tactical sprint burst (0 = none)
	tacCooldown: number, -- s until the next tactical sprint burst is available
	events: { string },
}

export type Inputs = {
	moveMag: number, -- 0..1 move input magnitude
	forwardDot: number, -- move direction . look direction, -1..1
	sprintWanted: boolean, -- sprint held, or latched by a toggle, or auto-sprint
	sprintPressed: boolean, -- edge: sprint pressed this frame
	tacPressed: boolean, -- edge: tactical sprint requested (double tap, decided by the input layer)
	crouchPressed: boolean, -- edge
	jumpPressed: boolean, -- edge
	jumpHeld: boolean,
	locked: boolean, -- Player LifeState is not Alive
	sprintBlocked: boolean, -- fire / ADS hook (WeaponController)
	speedMult: number, -- Player attribute MoveSpeedMult
	staminaMult: number, -- Player attribute MoveStaminaMult
}

export type Sensors = {
	grounded: boolean,
	slopeSin: number, -- downhill-positive slope along the slide direction
	headroomClear: boolean,
	ledgeHeight: number?, -- height of a mantle-able top above the feet, nil if none found
	ledgeClear: boolean, -- room to stand on top of that ledge
	fallSpeed: number, -- downward speed (>= 0), used for landings
	horizontalSpeed: number?, -- measured horizontal velocity of the character (slide eligibility), nil = use state.speed
}

export type Machine = {
	initial: () -> State,
	step: (state: State, inputs: Inputs, sensors: Sensors, dt: number) -> State,
	canTransition: (from: string, to: string) -> boolean,
}

local MovementStateMachine = {}

local HUGE = math.huge

local ALLOWED: { [string]: { [string]: boolean } } = {
	Idle = { Walk = true, Sprint = true, Crouch = true, Slide = true, Air = true, Mantle = true, Locked = true },
	Walk = { Idle = true, Sprint = true, Crouch = true, Slide = true, Air = true, Mantle = true, Locked = true },
	Sprint = { Idle = true, Walk = true, Crouch = true, Slide = true, Air = true, Mantle = true, Locked = true },
	Crouch = { Idle = true, Walk = true, Air = true, Locked = true },
	Slide = { Crouch = true, Sprint = true, Walk = true, Air = true, Locked = true },
	Air = { Idle = true, Walk = true, Sprint = true, Crouch = true, Slide = true, Mantle = true, Locked = true },
	Mantle = { Walk = true, Sprint = true, Locked = true },
	Locked = { Idle = true, Air = true },
}

function MovementStateMachine.new(cfg: any, mm: any): Machine
	local function canTransition(from: string, to: string): boolean
		if from == to then
			return true
		end
		local row = ALLOWED[from]
		return row ~= nil and row[to] == true
	end

	local function setMode(s: State, to: string)
		if s.mode == to then
			return
		end
		if not canTransition(s.mode, to) then
			error(string.format("MovementStateMachine: illegal transition %s -> %s", s.mode, to), 2)
		end
		s.mode = to
		s.modeTime = 0
	end

	local function initial(): State
		return {
			mode = "Idle",
			modeTime = 0,
			speed = 0,
			stamina = mm.newStamina(1),
			slideCooldown = 0,
			sincePress = HUGE,
			sinceCrouchPress = HUGE,
			leftByJump = true,
			prevGround = "Walk",
			airCap = cfg.WALK_SPEED,
			landImpact = 0,
			sinceSprint = HUGE,
			tacTime = 0,
			tacCooldown = 0,
			events = {},
		}
	end

	-- Enter the Air state (self transition allowed: restarts modeTime).
	local function enterAir(s: State, byJump: boolean, prevGround: string, speedMult: number)
		s.prevGround = prevGround
		s.leftByJump = byJump
		s.airCap = mm.airCap(s.speed, speedMult)
		if s.mode == "Air" then
			s.modeTime = 0
		else
			setMode(s, "Air")
		end
	end

	local function sprintOk(s: State, inp: Inputs, fromSprint: boolean): boolean
		if not inp.sprintWanted or inp.sprintBlocked then
			return false
		end
		if inp.moveMag <= 0.01 or inp.forwardDot <= cfg.SPRINT_FORWARD_DOT then
			return false
		end
		if fromSprint then
			return s.stamina.value > 0
		end
		return s.stamina.value >= cfg.SPRINT_MIN_START
	end

	-- Slide eligibility (owner bug fix 2026-12-02): fast enough OR sprinted within SLIDE_SPRINT_GRACE - never the sprint flag
	-- itself, so a sprint that ended a frame ago (Shift released, stamina out, a sharp mouse turn) still slides.
	local function canSlide(s: State, sen: Sensors): boolean
		local speed = math.max(s.speed, sen.horizontalSpeed or 0)
		local fastEnough = speed >= cfg.SLIDE_MIN_ENTRY_SPEED or s.sinceSprint <= cfg.SLIDE_SPRINT_GRACE
		return fastEnough and s.slideCooldown <= 0 and s.stamina.value >= cfg.SLIDE_STAMINA_COST
	end

	local function endTac(s: State)
		if s.tacTime > 0 then
			s.tacTime = 0
			s.tacCooldown = cfg.TAC_SPRINT_RECHARGE
		end
	end

	local function startSlide(s: State)
		endTac(s)
		s.speed = mm.slideStartSpeed(s.speed)
		s.stamina = mm.spendStamina(s.stamina, cfg.SLIDE_STAMINA_COST)
		s.slideCooldown = cfg.SLIDE_COOLDOWN -- counted from the slide start so a timed slide-jump chain is possible
		setMode(s, "Slide")
		table.insert(s.events, "SlideStart")
	end

	local function mantleOk(sen: Sensors): boolean
		local h = sen.ledgeHeight
		return h ~= nil and sen.ledgeClear and mm.mantleHeightOk(h)
	end

	local function startMantle(s: State)
		setMode(s, "Mantle")
		table.insert(s.events, "MantleStart")
	end

	local groundStep: (s: State, inp: Inputs, sen: Sensors, dt: number) -> ()

	local function groundTarget(s: State, inp: Inputs): number
		local mode = s.mode
		local base = 0
		if mode == "Walk" then
			base = cfg.WALK_SPEED
		elseif mode == "Sprint" then
			base = if s.tacTime > 0 then cfg.TAC_SPRINT_SPEED else cfg.SPRINT_SPEED
		elseif mode == "Crouch" then
			base = cfg.CROUCH_SPEED
		end
		return base * inp.speedMult * math.clamp(inp.moveMag, 0, 1)
	end

	groundStep = function(s: State, inp: Inputs, sen: Sensors, dt: number)
		if not sen.grounded then
			local prev = if s.mode == "Crouch" then "Crouch" elseif s.mode == "Sprint" then "Sprint" else "Walk"
			enterAir(s, false, prev, inp.speedMult)
			if inp.jumpPressed then -- pressed on the very frame the ground was lost: coyote jump right away
				s.sincePress = HUGE
				table.insert(s.events, "CoyoteJump")
				enterAir(s, true, prev, inp.speedMult)
			end
			return
		end

		local jumpWanted = mm.bufferOpen(s.sincePress)
		if jumpWanted and s.mode ~= "Crouch" and mantleOk(sen) then
			startMantle(s)
			s.sincePress = HUGE
			return
		end
		if jumpWanted and not (s.mode == "Crouch" and not sen.headroomClear) then
			local prev = if s.mode == "Sprint" then "Sprint" else "Walk"
			table.insert(s.events, "Jump")
			s.sincePress = HUGE
			enterAir(s, true, prev, inp.speedMult)
			return
		end

		if inp.crouchPressed and s.mode ~= "Crouch" and canSlide(s, sen) then
			s.sinceCrouchPress = HUGE
			startSlide(s)
			return
		end
		if inp.crouchPressed then
			if s.mode == "Crouch" then
				if sen.headroomClear then
					setMode(s, if inp.moveMag > 0.01 then "Walk" else "Idle")
				end
			else
				setMode(s, "Crouch")
			end
		end

		if s.mode ~= "Crouch" then
			local want: string
			if sprintOk(s, inp, s.mode == "Sprint") then
				want = "Sprint"
			elseif inp.moveMag > 0.01 then
				want = "Walk"
			else
				want = "Idle"
			end
			setMode(s, want)
		end

		if s.mode == "Sprint" then
			if inp.tacPressed and s.tacTime <= 0 and s.tacCooldown <= 0 then
				s.tacTime = cfg.TAC_SPRINT_TIME
				table.insert(s.events, "TacStart")
			end
		else
			endTac(s)
		end

		s.speed = mm.groundApproach(s.speed, groundTarget(s, inp), dt)
	end

	local function slideStep(s: State, inp: Inputs, sen: Sensors, dt: number)
		s.speed = mm.slideSpeed(s.speed, sen.slopeSin, dt)
		if not sen.grounded then
			enterAir(s, false, "Crouch", inp.speedMult)
			return
		end
		if mm.bufferOpen(s.sincePress) then
			s.speed = mm.slideJumpSpeed(s.speed)
			s.sincePress = HUGE
			table.insert(s.events, "SlideJump")
			enterAir(s, true, "Sprint", inp.speedMult) -- lands back into sprint (if still wanted) with the speed carried
			return
		end
		-- Slide cancel: crouch again stands up at once, keeping the slide speed (it bleeds off at OVERSPEED_DECEL).
		if inp.crouchPressed and s.modeTime >= cfg.SLIDE_CANCEL_MIN_TIME and sen.headroomClear then
			s.sinceCrouchPress = HUGE
			table.insert(s.events, "SlideCancel")
			setMode(s, if sprintOk(s, inp, true) then "Sprint" else "Walk")
			return
		end
		if s.modeTime >= cfg.SLIDE_MIN_TIME and inp.sprintPressed and sprintOk(s, inp, true) and sen.headroomClear then
			setMode(s, "Sprint")
			return
		end
		if s.speed <= cfg.SLIDE_EXIT_SPEED or s.modeTime >= cfg.SLIDE_MAX_TIME then
			setMode(s, "Crouch")
		end
	end

	local function airStep(s: State, inp: Inputs, sen: Sensors, dt: number)
		local target = if inp.moveMag > 0.01 then s.airCap * math.clamp(inp.moveMag, 0, 1) else 0
		s.speed = mm.airApproach(s.speed, target, s.airCap, dt)

		if (inp.jumpPressed or inp.jumpHeld) and mantleOk(sen) then
			startMantle(s)
			s.sincePress = HUGE
			return
		end

		if sen.grounded and s.modeTime >= cfg.LAND_IGNORE_TIME then
			s.landImpact = sen.fallSpeed
			table.insert(s.events, "Land")
			-- a crouch pressed up to JUMP_BUFFER before touching down slides at once (slide-jump chaining); a buffered jump wins
			if not mm.bufferOpen(s.sincePress) and mm.bufferOpen(s.sinceCrouchPress) and canSlide(s, sen) then
				s.sinceCrouchPress = HUGE
				startSlide(s)
				return
			end
			setMode(
				s,
				if s.prevGround == "Crouch" then "Crouch" elseif s.prevGround == "Sprint" then "Sprint" else "Walk"
			)
			groundStep(s, inp, sen, dt)
			return
		end

		if inp.jumpPressed and not s.leftByJump and mm.coyoteOpen(s.modeTime) then
			s.sincePress = HUGE
			table.insert(s.events, "CoyoteJump")
			enterAir(s, true, s.prevGround, inp.speedMult)
		end
	end

	local function mantleStep(s: State, inp: Inputs, _sen: Sensors, _dt: number)
		if s.modeTime < cfg.MANTLE_TIME then
			return
		end
		s.speed = cfg.MANTLE_EXIT_SPEED * inp.speedMult
		table.insert(s.events, "MantleEnd")
		setMode(s, if sprintOk(s, inp, false) then "Sprint" else "Walk")
	end

	local function step(state: State, inp: Inputs, sen: Sensors, dt: number): State
		local s = table.clone(state)
		s.events = {}
		s.landImpact = 0
		s.modeTime += dt
		s.slideCooldown = math.max(0, s.slideCooldown - dt)
		s.sinceSprint = if state.mode == "Sprint" then 0 else s.sinceSprint + dt
		if s.tacTime > 0 then
			s.tacTime = math.max(0, s.tacTime - dt)
			if s.tacTime == 0 then
				s.tacCooldown = cfg.TAC_SPRINT_RECHARGE
			end
		else
			s.tacCooldown = math.max(0, s.tacCooldown - dt)
		end
		s.sincePress = if inp.jumpPressed then 0 else s.sincePress + dt
		s.sinceCrouchPress = if inp.crouchPressed then 0 else s.sinceCrouchPress + dt

		if inp.locked then
			endTac(s)
			if s.mode ~= "Locked" then
				setMode(s, "Locked")
			end
			s.speed = 0
			s.sincePress = HUGE -- presses made while locked must not fire on unlock
			s.sinceCrouchPress = HUGE
			s.stamina = mm.stepStamina(s.stamina, false, dt, inp.staminaMult)
			return s
		end
		if s.mode == "Locked" then
			s.speed = 0
			if sen.grounded then
				setMode(s, "Idle")
			else
				s.leftByJump = true
				s.prevGround = "Walk"
				s.airCap = cfg.WALK_SPEED
				setMode(s, "Air")
			end
			s.stamina = mm.stepStamina(s.stamina, false, dt, inp.staminaMult)
			return s -- one transition per step: Locked only ever leads to Idle or Air
		end

		local mode = s.mode
		if mode == "Slide" then
			slideStep(s, inp, sen, dt)
		elseif mode == "Air" then
			airStep(s, inp, sen, dt)
		elseif mode == "Mantle" then
			mantleStep(s, inp, sen, dt)
		else
			groundStep(s, inp, sen, dt)
		end

		local draining = s.mode == "Sprint" and inp.moveMag > 0.01
		local drainMult = if s.tacTime > 0 then cfg.TAC_SPRINT_DRAIN_MULT else 1
		s.stamina = mm.stepStamina(s.stamina, draining, dt, inp.staminaMult, drainMult)
		return s
	end

	return table.freeze({ initial = initial, step = step, canTransition = canTransition })
end

return table.freeze(MovementStateMachine)
