--!strict
-- WeaponSwitch: pure, interruptible weapon-switch state machine (owner request 2026-12-02, D-019). No Roblox APIs (Lune tests).
-- The gun is driven by a "lowered" amount h (0 = up, 1 = fully down) on a damped spring, plus a whip angle spring for flicks.
--   Ready     -> request(other)  -> Lowering (h springs toward 1)
--   Lowering  -> h >= SWAP_AT    -> Raising, the visible gun becomes the wanted one ("Swap" event)
--   Lowering  -> request(shown)  -> Raising the same gun again (cancel, whip back; no swap, no raise delay)
--   Raising   -> request(other)  -> instant swap from wherever h is, with a big whip kick (never queues a long animation)
--   Raising   -> h <= READY_EPS and SWITCH_RAISE_TIME since the swap -> Ready (may fire)
-- D-051: the raise spring may be underdamped (SWITCH_RAISE_DAMPING) so h overshoots below 0 briefly (the gun "lands").
-- Events (valid for one call): "Swap" (shown slot changed: caller swaps the model and tells the server), "Whip".
-- Config is injected: WeaponSwitch.new(WeaponFeelConfig).

export type State = {
	phase: string, -- "Ready" | "Lowering" | "Raising"
	shown: number, -- slot whose model is visible / equipped on the server
	wanted: number, -- slot the player asked for last
	h: number,
	hv: number,
	whip: number, -- degrees
	whipVel: number,
	swapAt: number, -- os.clock() of the last swap (-math.huge = no raise delay)
}

export type Switcher = {
	initial: (slot: number) -> State,
	request: (s: State, slot: number, now: number) -> (State, { string }),
	step: (s: State, dt: number, now: number) -> (State, { string }),
	canFire: (s: State) -> boolean,
}

local WeaponSwitch = {}

-- Semi-implicit damped spring in sub-steps of at most 1/240 s (stable for any frame time).
local function spring(x: number, v: number, target: number, freq: number, damping: number, dt: number): (number, number)
	if dt <= 0 then
		return x, v
	end
	local omega = 2 * math.pi * freq
	local steps = math.max(1, math.ceil(dt * 240))
	local h = dt / steps
	for _ = 1, steps do
		v += (-omega * omega * (x - target) - 2 * damping * omega * v) * h
		x += v * h
	end
	return x, v
end

function WeaponSwitch.new(cfg: any): Switcher
	local function whipSign(slot: number): number
		return if slot % 2 == 1 then 1 else -1
	end

	local function initial(slot: number): State
		return {
			phase = "Ready",
			shown = slot,
			wanted = slot,
			h = 0,
			hv = 0,
			whip = 0,
			whipVel = 0,
			swapAt = -math.huge,
		}
	end

	local function request(state: State, slot: number, now: number): (State, { string })
		local s = table.clone(state)
		local events: { string } = {}
		if slot == s.wanted then
			return s, events
		end
		s.wanted = slot
		if s.phase == "Ready" then
			s.phase = "Lowering"
		elseif s.phase == "Lowering" then
			if slot == s.shown then
				-- changed their mind before the swap: bring the same gun straight back up with a flick
				s.phase = "Raising"
				s.swapAt = -math.huge
				s.whipVel += cfg.WHIP_IMPULSE * whipSign(slot)
				table.insert(events, "Whip")
			end
		else -- Raising: swap instantly, keep the current lowered amount, whip
			s.shown = slot
			s.swapAt = now
			s.phase = "Raising"
			s.whipVel += cfg.WHIP_IMPULSE * whipSign(slot)
			table.insert(events, "Swap")
			table.insert(events, "Whip")
		end
		return s, events
	end

	local function step(state: State, dt: number, now: number): (State, { string })
		local s = table.clone(state)
		local events: { string } = {}
		local lowering = s.phase == "Lowering"
		s.h, s.hv = spring(
			s.h,
			s.hv,
			if lowering then 1 else 0,
			if lowering then cfg.SWITCH_LOWER_FREQ else cfg.SWITCH_RAISE_FREQ,
			if lowering then cfg.SWITCH_DAMPING else (cfg.SWITCH_RAISE_DAMPING or cfg.SWITCH_DAMPING),
			dt
		)
		s.whip, s.whipVel = spring(s.whip, s.whipVel, 0, cfg.WHIP_FREQ, cfg.WHIP_DAMPING, dt)
		s.whip = math.clamp(s.whip, -cfg.WHIP_MAX_DEG, cfg.WHIP_MAX_DEG)

		if lowering and s.h >= cfg.SWITCH_SWAP_AT then
			if s.wanted ~= s.shown then
				s.shown = s.wanted
				s.swapAt = now
				s.whipVel += cfg.WHIP_SWAP_IMPULSE * whipSign(s.shown)
				table.insert(events, "Swap")
			end
			s.phase = "Raising"
		elseif s.phase == "Raising" and s.h <= cfg.SWITCH_READY_EPS and now - s.swapAt >= cfg.SWITCH_RAISE_TIME then
			s.phase = "Ready"
		end
		return s, events
	end

	local function canFire(s: State): boolean
		return s.phase == "Ready"
	end

	return table.freeze({ initial = initial, request = request, step = step, canFire = canFire })
end

return table.freeze(WeaponSwitch)
