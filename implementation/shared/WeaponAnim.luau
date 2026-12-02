--!strict
-- WeaponAnim: pure keyframe sampling for the procedural gun animations (architecture/weapons.md sections 2 and 6, D-015).
-- No Roblox APIs (so it runs under Lune): a sample is a plain Pose table, the client turns it into a CFrame.
-- Timeline keys use NORMALISED time 0..1; the caller scales it by the real duration (e.g. the server reload time).
-- A channel missing from a key keeps its previous value (initial value = DEFAULTS), so a key lists only what changes.
-- Between keys the value eases with smoothstep. Two keys with (almost) the same t make a quick step (magazine pop in/out).

export type Key = {
	t: number,
	px: number?,
	py: number?,
	pz: number?,
	rx: number?,
	ry: number?,
	rz: number?,
	magY: number?,
	magVis: number?,
	boltZ: number?,
}
export type Timeline = { keys: { Key } }

export type Pose = {
	px: number,
	py: number,
	pz: number,
	rx: number,
	ry: number,
	rz: number,
	magY: number,
	magVis: number,
	boltZ: number,
}

local WeaponAnim = {}

-- Channel names in a fixed order (iteration must be deterministic).
local CHANNELS: { string } = { "px", "py", "pz", "rx", "ry", "rz", "magY", "magVis", "boltZ" }
local DEFAULTS: { [string]: number } = {
	px = 0,
	py = 0,
	pz = 0,
	rx = 0,
	ry = 0,
	rz = 0,
	magY = 0,
	magVis = 1,
	boltZ = 0,
}

local function smoothstep(x: number): number
	return x * x * (3 - 2 * x)
end

-- Rest pose: gun at its anchor, magazine in and visible, bolt forward.
function WeaponAnim.identity(): Pose
	return {
		px = 0,
		py = 0,
		pz = 0,
		rx = 0,
		ry = 0,
		rz = 0,
		magY = 0,
		magVis = 1,
		boltZ = 0,
	}
end

local function channelValue(keys: { Key }, channel: string, u: number): number
	local default = DEFAULTS[channel]
	local prevT, prevV = 0, default
	local nextT: number? = nil
	local nextV = default
	for _, key in keys do
		local v = (key :: any)[channel]
		if v ~= nil then
			if key.t <= u then
				prevT, prevV = key.t, v
			else
				nextT, nextV = key.t, v
				break
			end
		end
	end
	if nextT == nil then
		return prevV
	end
	local span = nextT - prevT
	if span <= 1e-9 then
		return nextV
	end
	return prevV + (nextV - prevV) * smoothstep((u - prevT) / span)
end

-- Pose at normalised time u (clamped to 0..1: before the start = start values, past the end = end values).
function WeaponAnim.sample(timeline: Timeline, u: number): Pose
	local t = math.clamp(u, 0, 1)
	local pose = WeaponAnim.identity()
	local out = pose :: any
	for _, channel in CHANNELS do
		out[channel] = channelValue(timeline.keys, channel, t)
	end
	return pose
end

-- Pose from a single key (static poses such as the sprint pose); absent channels use the defaults.
function WeaponAnim.fromKey(key: Key): Pose
	local pose = WeaponAnim.identity()
	local out = pose :: any
	for _, channel in CHANNELS do
		local v = (key :: any)[channel]
		if v ~= nil then
			out[channel] = v
		end
	end
	return pose
end

-- Linear blend a -> b by alpha (0..1). magVis blends too; callers threshold it.
function WeaponAnim.lerpPose(a: Pose, b: Pose, alpha: number): Pose
	local f = math.clamp(alpha, 0, 1)
	local out = WeaponAnim.identity()
	local o = out :: any
	local pa, pb = a :: any, b :: any
	for _, channel in CHANNELS do
		o[channel] = pa[channel] + (pb[channel] - pa[channel]) * f
	end
	return out
end

-- Pose with its movement channels scaled by alpha (rest pose = 0); the magazine channels are left alone.
function WeaponAnim.scaleMotion(pose: Pose, alpha: number): Pose
	local out = WeaponAnim.identity()
	out.px, out.py, out.pz = pose.px * alpha, pose.py * alpha, pose.pz * alpha
	out.rx, out.ry, out.rz = pose.rx * alpha, pose.ry * alpha, pose.rz * alpha
	out.magY, out.magVis, out.boltZ = pose.magY, pose.magVis, pose.boltZ
	return out
end

return table.freeze(WeaponAnim)
