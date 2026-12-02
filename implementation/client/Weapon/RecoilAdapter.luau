--!strict
-- RecoilAdapter (client): the ONE place that turns recoil numbers into camera rotation (architecture/weapons.md section 6 and
-- build step W-0). Isolated because it depends on how Roblox's default camera behaves, which cannot be checked outside Studio.
--
-- Two modes (WeaponConfig RECOIL_APPLY_MODE):
--   "persistent" (default, HYPOTHESIS): the recoil kick rotates Camera.CFrame once and the default camera keeps it, because
--       Roblox's BaseCamera reads its look vector back from Camera.CFrame every frame before applying mouse input. The aim then
--       really climbs, the player's mouse pull-down subtracts from it, and recovery rotates back by a fraction.
--   "visual" (fallback): the default camera ignores our rotation, so we keep an offset ourselves and re-apply it on top of the
--       default camera every frame; the offset decays fully (the view returns to where the mouse is). The pull-down cannot be
--       observed separately here, so recovery is not reduced by it.
-- Frame order: call measure() then apply() from a RenderStep bound after the default camera (Camera + 1).
-- Owner W-0 check: hold fire; if the view climbs while firing and does NOT snap back when you stop, "persistent" works. If the
-- view only twitches and snaps back instantly while firing, set RECOIL_APPLY_MODE = "visual".

local RecoilAdapter = {}

local MAX_PITCH_RAD = math.rad(80)
local VISUAL_PITCH_TAU = 0.6 -- s, visual mode: the part recovery does not return still fades
local VISUAL_YAW_TAU = 0.3 -- s, visual mode: yaw kicks fade

local mode = "persistent"
local expectedPitch: number? = nil -- persistent: pitch after our last write
local lastRawPitch: number? = nil -- visual: raw pitch of the previous frame
local visualPitchDeg = 0
local visualYawDeg = 0

local function pitchOf(cf: CFrame): number
	return math.asin(math.clamp(cf.LookVector.Y, -1, 1))
end

local function rotate(camera: Camera, pitchRad: number, yawRad: number)
	local cf = camera.CFrame
	local limited = math.clamp(pitchOf(cf) + pitchRad, -MAX_PITCH_RAD, MAX_PITCH_RAD) - pitchOf(cf)
	camera.CFrame = CFrame.new(cf.Position) * CFrame.Angles(0, yawRad, 0) * cf.Rotation * CFrame.Angles(limited, 0, 0)
end

function RecoilAdapter.setMode(newMode: string)
	mode = if newMode == "visual" then "visual" else "persistent"
	RecoilAdapter.reset()
end

function RecoilAdapter.getMode(): string
	return mode
end

function RecoilAdapter.reset()
	expectedPitch = nil
	lastRawPitch = nil
	visualPitchDeg = 0
	visualYawDeg = 0
end

-- Degrees the player moved the view up since last frame (negative = pulled down), excluding what this module applied.
-- Call once per frame, before apply(), right after the default camera has written the camera.
function RecoilAdapter.measure(camera: Camera): number
	local now = pitchOf(camera.CFrame)
	local reference: number?
	if mode == "persistent" then
		reference = expectedPitch
	else
		reference = lastRawPitch
		lastRawPitch = now
	end
	if reference == nil then
		return 0
	end
	return math.deg(now - reference)
end

-- Applies this frame's recoil: pitchDeg positive = aim up (kicks minus recovery), yawDeg positive = turn left.
function RecoilAdapter.apply(camera: Camera, pitchDeg: number, yawDeg: number, dt: number)
	if mode == "persistent" then
		if pitchDeg ~= 0 or yawDeg ~= 0 then
			rotate(camera, math.rad(pitchDeg), math.rad(yawDeg))
		end
		expectedPitch = pitchOf(camera.CFrame)
		return
	end
	visualPitchDeg += pitchDeg
	visualYawDeg += yawDeg
	visualPitchDeg *= math.exp(-dt / VISUAL_PITCH_TAU)
	visualYawDeg *= math.exp(-dt / VISUAL_YAW_TAU)
	if math.abs(visualPitchDeg) > 1e-4 or math.abs(visualYawDeg) > 1e-4 then
		rotate(camera, math.rad(visualPitchDeg), math.rad(visualYawDeg))
	end
end

return RecoilAdapter
