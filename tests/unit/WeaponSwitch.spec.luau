--!strict
-- Unit tests for implementation/shared/WeaponSwitch.luau and WeaponFeelConfig (D-019): lower -> swap -> raise timing, no firing
-- until raised, interrupt / cancel / spam behaviour (never queues), stability, and config sanity.

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local WeaponFeelConfig = require("../../implementation/shared/WeaponFeelConfig")
local WeaponSwitch = require("../../implementation/shared/WeaponSwitch")

local F = WeaponFeelConfig
local DT = 1 / 60
local sw = WeaponSwitch.new(F)

type State = WeaponSwitch.State

-- Steps until `until_(s)` or `maxFrames`; returns state, frames used, and how many Swap events happened.
local function stepUntil(
	s: State,
	t: number,
	maxFrames: number,
	until_: (State) -> boolean
): (State, number, number, number)
	local swaps = 0
	for i = 1, maxFrames do
		t += DT
		local events
		s, events = sw.step(s, DT, t)
		if table.find(events, "Swap") then
			swaps += 1
		end
		if until_(s) then
			return s, i, swaps, t
		end
	end
	return s, maxFrames, swaps, t
end

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("WeaponSwitch", function()
		it("starts Ready on the given slot and can fire", function()
			local s = sw.initial(1)
			expect(s.shown).toBe(1)
			expect(sw.canFire(s)).toBeTruthy()
		end)

		it("a normal switch lowers, swaps once, raises, and only then allows firing (about 0.3-0.45 s)", function()
			local s = sw.initial(1)
			local events
			s, events = sw.request(s, 2, 0)
			expect(#events).toBe(0)
			expect(sw.canFire(s)).toBeFalsy()
			local frames, swaps, t
			s, frames, swaps, t = stepUntil(s, 0, 120, function(x)
				return x.shown == 2
			end)
			expect(swaps).toBe(1)
			expect(frames * DT < 0.15).toBeTruthy() -- quick lower
			local swapTime = t
			local f2
			s, f2 = stepUntil(s, t, 120, function(x)
				return sw.canFire(x)
			end)
			expect(sw.canFire(s)).toBeTruthy()
			local total = swapTime + f2 * DT
			expect(total >= F.SWITCH_RAISE_TIME).toBeTruthy()
			expect(total < 0.45).toBeTruthy()
			expect(s.h <= F.SWITCH_READY_EPS).toBeTruthy()
		end)

		it("the new gun cannot fire before SWITCH_RAISE_TIME after the swap", function()
			local s = sw.request(sw.initial(1), 2, 0)
			local t
			s, _, _, t = stepUntil(s, 0, 120, function(x)
				return x.shown == 2
			end)
			local swapAt = s.swapAt
			s, _, _, t = stepUntil(s, t, 120, function(x)
				return sw.canFire(x)
			end)
			expect(t - swapAt >= F.SWITCH_RAISE_TIME - 1e-9).toBeTruthy()
		end)

		it("requesting the same slot does nothing", function()
			local s, events = sw.request(sw.initial(1), 1, 0)
			expect(s.phase).toBe("Ready")
			expect(#events).toBe(0)
		end)

		it("cancel while lowering: the same gun comes back up, no swap, whip kick, fire right when it is up", function()
			local s = sw.request(sw.initial(1), 2, 0)
			s = sw.step(s, DT, DT) -- one frame of lowering
			local events
			s, events = sw.request(s, 1, DT)
			expect(s.phase).toBe("Raising")
			expect(s.shown).toBe(1)
			expect(table.find(events, "Swap")).toBeNil()
			expect(table.find(events, "Whip") ~= nil).toBeTruthy()
			local frames, swaps
			s, frames, swaps = stepUntil(s, DT, 120, function(x)
				return sw.canFire(x)
			end)
			expect(swaps).toBe(0)
			expect(frames * DT < F.SWITCH_RAISE_TIME).toBeTruthy() -- no raise delay for a gun that never left
		end)

		it("switch while raising swaps INSTANTLY with a flick (no queued lower)", function()
			local s = sw.request(sw.initial(1), 2, 0)
			local t
			s, _, _, t = stepUntil(s, 0, 120, function(x)
				return x.shown == 2
			end)
			local hBefore = s.h
			local whipBefore = s.whipVel
			local events
			s, events = sw.request(s, 1, t)
			expect(s.shown).toBe(1)
			expect(table.find(events, "Swap") ~= nil).toBeTruthy()
			expect(s.h).toBe(hBefore) -- swapped from where it was, nothing re-lowered
			expect(s.whipVel - whipBefore).toBeCloseTo(F.WHIP_IMPULSE) -- slot 1 flicks positive
		end)

		it(
			"spamming 1/2 every 2 frames for 1 s: never stuck, each swap is one event, settles fast afterwards",
			function()
				local s = sw.initial(1)
				local t = 0
				local swaps = 0
				for i = 1, 60 do
					t += DT
					local events
					if i % 2 == 0 then
						s, events = sw.request(s, if s.wanted == 1 then 2 else 1, t)
						if table.find(events, "Swap") then
							swaps += 1
						end
					end
					s, events = sw.step(s, DT, t)
					if table.find(events, "Swap") then
						swaps += 1
					end
					expect(s.h == s.h and s.whip == s.whip).toBeTruthy() -- no NaN
					expect(math.abs(s.whip) <= F.WHIP_MAX_DEG + 1e-9).toBeTruthy()
					expect(s.h > -0.5 and s.h < 1.5).toBeTruthy()
				end
				expect(swaps >= 10).toBeTruthy() -- the visible gun really flicked back and forth
				local frames
				s, frames = stepUntil(s, t, 120, function(x)
					return sw.canFire(x)
				end)
				expect(sw.canFire(s)).toBeTruthy()
				expect(frames * DT <= F.SWITCH_RAISE_TIME + 0.2).toBeTruthy() -- no backlog of queued animations
				expect(s.shown).toBe(s.wanted)
			end
		)

		it("D-051: the new gun overshoots a little (lands) and then settles", function()
			local s = sw.request(sw.initial(1), 2, 0)
			local t = 0
			local minH = math.huge
			for _ = 1, 120 do
				t += DT
				s = sw.step(s, DT, t)
				minH = math.min(minH, s.h)
			end
			expect(minH < 0).toBeTruthy() -- overshoot past fully up
			expect(minH > -0.2).toBeTruthy() -- but only a little
			expect(math.abs(s.h) < 0.02).toBeTruthy()
			expect(sw.canFire(s)).toBeTruthy()
		end)

		it("D-051: a switch (lower + raise) is ready in under 0.45 s", function()
			local s = sw.request(sw.initial(1), 2, 0)
			local _, frames = stepUntil(s, 0, 120, function(x)
				return sw.canFire(x)
			end)
			expect(frames * DT < 0.45).toBeTruthy()
		end)

		it("is stable with a long frame", function()
			local s = sw.request(sw.initial(1), 2, 0)
			s = sw.step(s, 0.1, 0.1)
			expect(s.h >= 0 and s.h < 1.5).toBeTruthy()
		end)
	end)

	describe("WeaponFeelConfig", function()
		it("is frozen and the switch timings are consistent", function()
			expect(table.isfrozen(F)).toBeTruthy()
			expect(table.isfrozen(F.POSE_SLIDE)).toBeTruthy()
			expect(F.SLOT_COUNT).toBe(2)
			expect(F.SWITCH_SWAP_AT > F.SWITCH_READY_EPS and F.SWITCH_SWAP_AT < 1).toBeTruthy()
			expect(F.SWITCH_FIRE_TOLERANCE < F.SWITCH_RAISE_TIME).toBeTruthy()
			expect(F.SWITCH_RESYNC_AFTER > F.SWITCH_MIN_INTERVAL).toBeTruthy()
		end)
	end)
end
