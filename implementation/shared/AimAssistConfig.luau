--!strict
-- AimAssistConfig (2026-12-05, owner go "do all"): controller / touch aim assist. [ROBLOX] Roblox has no aim-assist API
-- (docs searched, research/roblox/mobile-gamepad-pass.md), so this is ours. [HYPOTHESIS] BO3-like feel on console
-- (pressing aim pulls toward a nearby target; the view sticks a little to a target) — values are our guesses, tune in
-- playtest.
--   * Snap: on the frame aim is pressed, if a visible zombie is within SNAP_ANGLE degrees of the crosshair and RANGE
--     studs, the view turns to it over SNAP_TIME s.
--   * Follow: while aiming, when the crosshair is within FOLLOW_ANGLE of a zombie, the view follows FOLLOW share of that
--     zombie's sideways movement (works the same for stick and touch, unlike a mouse-sensitivity slowdown).
--   * Only for the last input being a gamepad or touch, never mouse; never fires; setting "AIM ASSIST" On / Off.
-- Client presentation only: the server still checks every shot. Pure rules (Lune-tested: AimAssist.spec).

export type Candidate = { angle: number, distance: number }

local AimAssistConfig = {
	SNAP_ANGLE = 8, -- degrees from the crosshair
	SNAP_TIME = 0.15, -- s
	FOLLOW_ANGLE = 3, -- degrees
	FOLLOW = 0.4, -- share of the target's angular movement the view follows
	RANGE = 150, -- studs
}

local Logic = {}

-- Index of the best candidate (smallest angle) inside the cone and range, or nil.
function Logic.pick(cands: { Candidate }, maxAngle: number, range: number): number?
	local best, bestAngle = nil, math.huge
	for i, c in cands do
		if c.angle <= maxAngle and c.distance <= range and c.angle < bestAngle then
			best, bestAngle = i, c.angle
		end
	end
	return best
end

-- Share of the remaining turn to apply this frame so the snap ends at `total` s (1 on the last frame).
function Logic.snapStep(elapsed: number, dt: number, total: number): number
	local left = total - elapsed
	if left <= dt or left <= 0 then
		return 1
	end
	return math.clamp(dt / left, 0, 1)
end

-- Aim assist applies only for these input kinds with the setting On.
function Logic.eligible(inputKind: string, setting: string): boolean
	return setting ~= "Off" and (inputKind == "Gamepad" or inputKind == "Touch")
end

AimAssistConfig.logic = table.freeze(Logic)
return AimAssistConfig
