--!strict
-- MovementMath: pure movement formulas (architecture/movement.md sections 4-6, 9, 10; D-014). No Roblox APIs, so it runs under Lune.
-- All tunables come from a MovementConfig-shaped table passed to MovementMath.new(cfg) (dependency injection: Lune and Roblox
-- resolve require() paths differently, so shared modules do not require each other). Runtime: MovementMath.new(MovementConfig).
-- Positive slopeSin means DOWNHILL along the travel direction.

export type Cfg = any

export type StaminaState = { value: number, regenTimer: number }

export type GuardState = {
	hasLast: boolean,
	x: number,
	y: number,
	z: number,
	groundY: number,
	bucket: number,
	flyTimer: number,
}

export type GuardSample = {
	x: number,
	y: number,
	z: number,
	height: number, -- feet height above the ground ray hit; math.huge when the ray found nothing
	grounded: boolean,
}

export type Violation = { check: string, magnitude: number }

export type Math = {
	approach: (v: number, target: number, accel: number, dt: number) -> number,
	groundApproach: (v: number, target: number, dt: number) -> number,
	airApproach: (v: number, target: number, cap: number, dt: number) -> number,
	airCap: (entrySpeed: number, speedMult: number) -> number,
	slideStartSpeed: (entrySpeed: number) -> number,
	slideSpeed: (v: number, slopeSin: number, dt: number) -> number,
	slideJumpSpeed: (v: number) -> number,
	slopeSinDownhill: (nx: number, ny: number, nz: number, dx: number, dz: number) -> number,
	staminaMax: (maxMult: number) -> number,
	newStamina: (maxMult: number) -> StaminaState,
	stepStamina: (
		st: StaminaState,
		draining: boolean,
		dt: number,
		maxMult: number,
		drainMult: number?
	) -> StaminaState,
	spendStamina: (st: StaminaState, cost: number) -> StaminaState,
	jumpVelocity: (gravity: number?) -> number,
	coyoteOpen: (timeSinceGrounded: number) -> boolean,
	bufferOpen: (timeSincePress: number) -> boolean,
	mantleHeightOk: (heightAboveFeet: number) -> boolean,
	mantleAlpha: (t: number) -> number,
	allowedDisplacement: (dt: number, maxSpeed: number, pingS: number, speedMult: number?) -> number,
	newGuardState: () -> GuardState,
	guardStep: (
		g: GuardState,
		s: GuardSample,
		dt: number,
		pingS: number,
		speedMult: number
	) -> (GuardState, Violation?),
	lerpFactor: (dt: number, tau: number) -> number,
	fovTarget: (mode: string, tacSprint: boolean?) -> number,
	springStep: (
		x: number,
		v: number,
		target: number,
		freq: number,
		damping: number,
		dt: number
	) -> (number, number),
	landingDip: (impactSpeed: number) -> number,
	recoverDip: (dip: number, dt: number) -> number,
	bobOffsets: (phaseCycles: number, amp01: number) -> (number, number),
}

local MovementMath = {}

function MovementMath.new(cfg: Cfg): Math
	local M = {} :: any

	-- Move v toward target by at most accel * dt (linear, never overshoots). Spec section 5 says "exponential approach", but
	-- its accel unit (studs/s^2) and the 0.2 s / 0.15 s figures in section 9 only hold for a linear ramp, so linear is used.
	function M.approach(v: number, target: number, accel: number, dt: number): number
		local step = accel * dt
		if v < target then
			return math.min(v + step, target)
		end
		return math.max(v - step, target)
	end

	-- Ground speed: accelerate with GROUND_ACCEL. Slowing down: to a stop (target 0) with GROUND_DECEL; to a lower but non-zero
	-- target (sprint released, fast landing, slide cancel) with the gentler OVERSPEED_DECEL so momentum carries.
	function M.groundApproach(v: number, target: number, dt: number): number
		local accel
		if target > v then
			accel = cfg.GROUND_ACCEL
		elseif target > 0 then
			accel = cfg.OVERSPEED_DECEL
		else
			accel = cfg.GROUND_DECEL
		end
		return M.approach(v, target, accel, dt)
	end

	-- Air speed: steer toward target with AIR_ACCEL; can never be pushed above cap (a speed already above it only decays).
	function M.airApproach(v: number, target: number, cap: number, dt: number): number
		local t = math.min(target, cap)
		local out = M.approach(v, t, cfg.AIR_ACCEL, dt)
		if out > cap and out > v then
			return v
		end
		return out
	end

	-- Cap on air speed: the takeoff speed, but never below walking pace so a standing jump still has air control.
	function M.airCap(entrySpeed: number, speedMult: number): number
		return math.max(entrySpeed, cfg.WALK_SPEED * speedMult)
	end

	-- max(entry, SPRINT) + boost, capped at SLIDE_SPEED_CAP.
	function M.slideStartSpeed(entrySpeed: number): number
		return math.min(math.max(entrySpeed, cfg.SPRINT_SPEED) + cfg.SLIDE_START_BOOST, cfg.SLIDE_SPEED_CAP)
	end

	-- One slide step: friction always, plus DOWNHILL_ACCEL * slopeSin (negative uphill, so uphill brakes harder). Clamped to [0, cap].
	function M.slideSpeed(v: number, slopeSin: number, dt: number): number
		local a = -cfg.SLIDE_FRICTION + cfg.SLIDE_DOWNHILL_ACCEL * slopeSin
		return math.clamp(v + a * dt, 0, cfg.SLIDE_SPEED_CAP)
	end

	function M.slideJumpSpeed(v: number): number
		return math.min(v, cfg.SLIDE_JUMP_SPEED_CAP)
	end

	-- Downhill sine along flat direction (dx, dz) on a surface with normal (nx, ny, nz). 0 for a degenerate normal.
	function M.slopeSinDownhill(nx: number, ny: number, nz: number, dx: number, dz: number): number
		if ny <= 1e-4 then
			return 0
		end
		local climb = -(nx * dx + nz * dz) / ny -- vertical rise per horizontal stud along (dx, dz)
		return -climb / math.sqrt(1 + climb * climb)
	end

	function M.staminaMax(maxMult: number): number
		return cfg.STAMINA_MAX * maxMult
	end

	function M.newStamina(maxMult: number): StaminaState
		return { value = M.staminaMax(maxMult), regenTimer = cfg.STAMINA_REGEN_DELAY }
	end

	-- Drain while sprinting (resets the regen delay); otherwise count the delay, then refill. Exact when the delay ends mid-step.
	-- drainMult (default 1) speeds up the drain, e.g. TAC_SPRINT_DRAIN_MULT during a tactical sprint.
	function M.stepStamina(
		st: StaminaState,
		draining: boolean,
		dt: number,
		maxMult: number,
		drainMult: number?
	): StaminaState
		local maxV = M.staminaMax(maxMult)
		if draining then
			local rate = cfg.STAMINA_DRAIN_RATE * (drainMult or 1)
			return { value = math.max(0, math.min(st.value, maxV) - rate * dt), regenTimer = 0 }
		end
		local timer = st.regenTimer + dt
		local regenDt = math.clamp(timer - cfg.STAMINA_REGEN_DELAY, 0, dt)
		return { value = math.min(maxV, st.value + cfg.STAMINA_REGEN_RATE * regenDt), regenTimer = timer }
	end

	function M.spendStamina(st: StaminaState, cost: number): StaminaState
		return { value = math.max(0, st.value - cost), regenTimer = 0 }
	end

	-- v0 = sqrt(2 g h)
	function M.jumpVelocity(gravity: number?): number
		return math.sqrt(2 * (gravity or cfg.GRAVITY) * cfg.JUMP_HEIGHT)
	end

	function M.coyoteOpen(timeSinceGrounded: number): boolean
		return timeSinceGrounded <= cfg.COYOTE_TIME
	end

	function M.bufferOpen(timeSincePress: number): boolean
		return timeSincePress <= cfg.JUMP_BUFFER
	end

	function M.mantleHeightOk(heightAboveFeet: number): boolean
		return heightAboveFeet >= cfg.MANTLE_MIN_HEIGHT and heightAboveFeet <= cfg.MANTLE_MAX_HEIGHT
	end

	-- Ease-in-out progress 0..1 of a mantle at time t.
	function M.mantleAlpha(t: number): number
		local a = math.clamp(t / cfg.MANTLE_TIME, 0, 1)
		return a * a * (3 - 2 * a)
	end

	-- Max believable horizontal displacement in one guard sample: maxSpeed * mult * tolerance * dt + slack + ping * maxSpeed * mult.
	function M.allowedDisplacement(dt: number, maxSpeed: number, pingS: number, speedMult: number?): number
		local mult = speedMult or 1
		local ping = math.clamp(pingS, 0, cfg.GUARD_MAX_PING_S)
		return maxSpeed * mult * cfg.GUARD_SPEED_TOLERANCE * dt + cfg.GUARD_LAG_SLACK + ping * maxSpeed * mult
	end

	function M.newGuardState(): GuardState
		return { hasLast = false, x = 0, y = 0, z = 0, groundY = 0, bucket = 0, flyTimer = 0 }
	end

	-- One guard sample. Returns the next state and, if a check failed, the violation (state is then reset: bucket and fly
	-- timer cleared; the caller pulls the character back and re-seeds position with newGuardState / its own copy).
	function M.guardStep(
		g: GuardState,
		s: GuardSample,
		dt: number,
		pingS: number,
		speedMult: number
	): (GuardState, Violation?)
		if not g.hasLast then
			return { hasLast = true, x = s.x, y = s.y, z = s.z, groundY = s.y, bucket = 0, flyTimer = 0 }, nil
		end
		local dx, dy, dz = s.x - g.x, s.y - g.y, s.z - g.z
		local dxz = math.sqrt(dx * dx + dz * dz)
		local allowed = M.allowedDisplacement(dt, cfg.SLIDE_SPEED_CAP, pingS, speedMult)

		local violation: Violation? = nil
		local bucket = math.max(0, g.bucket - cfg.GUARD_BUCKET_DRAIN * dt)
		local flyTimer = g.flyTimer

		-- Falling is not a teleport: downward motion under gravity is ignored, only horizontal + upward displacement counts.
		local rise = math.max(0, dy)
		local teleportDist = math.sqrt(dxz * dxz + rise * rise)
		if teleportDist > cfg.GUARD_TELEPORT_DIST and teleportDist > allowed then
			violation = { check = "teleport", magnitude = teleportDist }
		end

		-- The bucket uses the TIGHT bound (no lag slack, no ping term): with the slack added per sample, a 100 stud/s
		-- speed hack (10 studs per 0.1 s sample) would stay under the 9 stud allowance forever and never trip it.
		-- Lag bursts are absorbed by the bucket's size and drain instead; the slack/ping-widened bound is used for the
		-- immediate teleport check only.
		local tight = cfg.SLIDE_SPEED_CAP * speedMult * cfg.GUARD_SPEED_TOLERANCE * dt
		bucket += math.max(0, dxz - tight)
		local riseLimit = cfg.JUMP_HEIGHT + cfg.MANTLE_MAX_HEIGHT + cfg.GUARD_VERTICAL_SLACK
		bucket += math.max(0, (s.y - g.groundY) - riseLimit)

		if s.height > cfg.GUARD_FLY_HEIGHT and s.y >= g.y - 0.05 then
			flyTimer += dt
		else
			flyTimer = 0
		end
		if violation == nil and flyTimer > cfg.GUARD_FLY_TIME then
			violation = { check = "fly", magnitude = flyTimer }
		end
		if violation == nil and bucket > cfg.GUARD_BUCKET_MAX then
			violation = { check = "bucket", magnitude = bucket }
		end

		if violation then
			return { hasLast = true, x = g.x, y = g.y, z = g.z, groundY = g.groundY, bucket = 0, flyTimer = 0 },
				violation
		end
		return {
			hasLast = true,
			x = s.x,
			y = s.y,
			z = s.z,
			groundY = if s.grounded then s.y else g.groundY,
			bucket = bucket,
			flyTimer = flyTimer,
		},
			nil
	end

	-- Frame-rate independent smoothing factor for x += (target - x) * factor.
	function M.lerpFactor(dt: number, tau: number): number
		if tau <= 0 then
			return 1
		end
		return 1 - math.exp(-dt / tau)
	end

	function M.fovTarget(mode: string, tacSprint: boolean?): number
		local kick = 0
		if mode == "Sprint" then
			kick = if tacSprint then cfg.FOV_TAC_SPRINT_KICK else cfg.FOV_SPRINT_KICK
		elseif mode == "Slide" then
			kick = cfg.FOV_SLIDE_KICK
		end
		return cfg.FOV_BASE + kick * cfg.FEEL_SCALE
	end

	-- Damped spring toward target (freq in Hz, damping ratio). Semi-implicit Euler in sub-steps of at most 1/240 s, so it stays
	-- stable at any frame rate (a 0.1 s hitch is 24 small steps). Returns the new position and velocity.
	function M.springStep(
		x: number,
		v: number,
		target: number,
		freq: number,
		damping: number,
		dt: number
	): (number, number)
		if dt <= 0 then
			return x, v
		end
		local omega = 2 * math.pi * freq
		local steps = math.max(1, math.ceil(dt * 240))
		local h = dt / steps
		for _ = 1, steps do
			local a = -omega * omega * (x - target) - 2 * damping * omega * v
			v += a * h
			x += v * h
		end
		return x, v
	end

	-- Camera dip (studs) for a landing at downward speed impactSpeed.
	function M.landingDip(impactSpeed: number): number
		if impactSpeed < cfg.LAND_DIP_MIN_IMPACT then
			return 0
		end
		return math.min(cfg.LAND_DIP_MAX, impactSpeed * cfg.LAND_DIP_PER_SPEED) * cfg.FEEL_SCALE
	end

	function M.recoverDip(dip: number, dt: number): number
		return math.max(0, dip - (cfg.LAND_DIP_MAX / cfg.LAND_RECOVER_TIME) * dt)
	end

	-- Camera bob offsets (x lateral, y vertical) for a phase in stride cycles; y bobs twice per cycle (one per footfall).
	function M.bobOffsets(phaseCycles: number, amp01: number): (number, number)
		local s = cfg.FEEL_SCALE * amp01
		return cfg.BOB_AMP_X * s * math.sin(phaseCycles * 2 * math.pi),
			cfg.BOB_AMP_Y * s * math.sin(phaseCycles * 4 * math.pi)
	end

	return M :: Math
end

return table.freeze(MovementMath)
