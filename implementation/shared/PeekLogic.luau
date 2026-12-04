--!strict
-- PeekLogic (D-042): pure shoulder-peek rules (Lune-tested). PeekController applies them to the camera.

local PeekLogic = {}

-- Lean direction from the keys: -1 left, 1 right, 0 none. Hold mode: both keys held = none.
-- Toggle mode: `pressed` is the key pressed this frame ("left" / "right" / nil); `current` the current lean.
function PeekLogic.target(
	mode: string,
	leftHeld: boolean,
	rightHeld: boolean,
	pressed: string?,
	current: number
): number
	if mode == "toggle" then
		if pressed == "left" then
			return if current == -1 then 0 else -1
		elseif pressed == "right" then
			return if current == 1 then 0 else 1
		end
		return current
	end
	if leftHeld == rightHeld then
		return 0
	end
	return if leftHeld then -1 else 1
end

-- Moves `alpha` (-1..1) toward `target` at `speed` (1/s, exponential), snapping when close.
function PeekLogic.step(alpha: number, target: number, speed: number, dt: number): number
	local k = 1 - math.exp(-speed * math.max(dt, 0))
	local nextAlpha = alpha + (target - alpha) * k
	if math.abs(target - nextAlpha) < 0.001 then
		return target
	end
	return nextAlpha
end

-- Sideways camera offset (studs, signed) for a lean, never closer than `gap` to a wall `wallDist` studs away on that
-- side (wallDist = nil: no wall).
function PeekLogic.offset(alpha: number, maxOffset: number, wallDist: number?, gap: number): number
	local want = alpha * maxOffset
	if wallDist == nil then
		return want
	end
	local room = math.max(0, wallDist - gap)
	return math.clamp(want, -room, room)
end

-- D-048 body lean seen by others. The client sends its lean as a whole number -steps..steps (only when it changes).
function PeekLogic.quantize(alpha: number, steps: number): number
	if alpha ~= alpha then
		return 0
	end
	return math.clamp(math.floor(alpha * steps + 0.5), -steps, steps)
end

-- Server check of a client lean value: a finite whole number inside -steps..steps, else nil (rejected).
function PeekLogic.sanitize(value: any, steps: number): number?
	if type(value) ~= "number" or value ~= value or value % 1 ~= 0 or math.abs(value) > steps then
		return nil
	end
	return value
end

return table.freeze(PeekLogic)
