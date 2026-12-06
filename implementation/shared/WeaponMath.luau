--!strict
-- WeaponMath: pure gun formulas (architecture/weapons.md sections 2-6, 8; D-015 APPROVED). No Roblox APIs, so it runs under
-- Lune. Every function takes the weapon definition (WeaponConfig.WeaponDef-shaped table) as a parameter: no module requires
-- another (Lune and Roblox resolve require paths differently). Vectors are { x, y, z } tables.
-- Gun numbers are placeholders (UQ-009); the formulas are our own design, not BO3 values.

export type Vec = { x: number, y: number, z: number }
export type Def = any

export type Bucket = { tokens: number, last: number }
export type RecoilState = {
	shots: number, -- shots in the current burst (pattern index)
	acc: number, -- pitch kick still on the camera (bookkeeping)
	target: number, -- pitch the recovery will still hand back
	sinceShot: number, -- seconds since the last shot
}
export type SpreadCtx = {
	adsAlpha: number, -- 0 hip .. 1 fully aimed
	bloom: number, -- current bloom (deg)
	speed01: number, -- 0..1 movement speed fraction
	airborne: boolean,
	crouched: boolean,
}

local WeaponMath = {}

local EPS = 1e-6
local MAX_COMPONENT = 1e5 -- anything larger is not a believable world position

local function finite(n: number): boolean
	return n == n and n ~= math.huge and n ~= -math.huge
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

---------------------------------------------------------------------------------------------------- fire rate

-- A full token bucket (capacity FIRE_BURST_TOLERANCE) at time `now`.
function WeaponMath.newBucket(def: Def, now: number): Bucket
	return { tokens = def.FIRE_BURST_TOLERANCE, last = now }
end

-- Token bucket: refills RPM/60 tokens per second up to FIRE_BURST_TOLERANCE; a shot costs 1. Returns (newBucket, accepted).
-- Over any window t the accepted shots never exceed RPM/60 * t + FIRE_BURST_TOLERANCE.
-- rateMult (default 1) scales RPM, e.g. the fire-rate perk (D-028).
function WeaponMath.fireBucket(b: Bucket, now: number, def: Def, rateMult: number?): (Bucket, boolean)
	local elapsed = math.max(0, now - b.last)
	local tokens = math.min(def.FIRE_BURST_TOLERANCE, b.tokens + elapsed * def.RPM * (rateMult or 1) / 60)
	if tokens >= 1 - EPS then
		return { tokens = tokens - 1, last = now }, true
	end
	return { tokens = tokens, last = now }, false
end

---------------------------------------------------------------------------------------------------- damage

-- Hit-location name for an R6 part (architecture/weapons.md section 2). Unknown parts count as "other".
-- Run item 2: zombies carry invisible hit parts (ZombieBodyConfig.HITBOXES); the visible parts are not queryable.
-- "legs" (leg hitboxes) uses LIMB_MULT like "other" and lets the client play a limp.
function WeaponMath.locationOf(partName: string): string
	if partName == "Head" or partName == "Hitbox_Head" then
		return "head"
	elseif partName == "Torso" or partName == "HumanoidRootPart" or partName == "Hitbox_Torso" then
		return "torso_upper"
	elseif string.sub(partName, 1, 10) == "Hitbox_Leg" then
		return "legs"
	end
	return "other"
end

-- Distance multiplier: 1 up to FALLOFF_START, linear down to FALLOFF_MIN_MULT at FALLOFF_END, flat after.
function WeaponMath.falloff(def: Def, dist: number): number
	if dist <= def.FALLOFF_START then
		return 1
	elseif dist >= def.FALLOFF_END then
		return def.FALLOFF_MIN_MULT
	end
	local t = (dist - def.FALLOFF_START) / (def.FALLOFF_END - def.FALLOFF_START)
	return lerp(1, def.FALLOFF_MIN_MULT, t)
end

-- Damage of one hit (whole points, at least 1): DAMAGE x location multiplier x falloff, rounded to nearest.
function WeaponMath.damageAt(def: Def, dist: number, location: string): number
	local mult = 1
	if location == "head" then
		mult = def.HEADSHOT_MULT
	elseif location == "other" or location == "legs" then
		mult = def.LIMB_MULT
	end
	return math.max(1, math.floor(def.DAMAGE * mult * WeaponMath.falloff(def, math.max(0, dist)) + 0.5))
end

-- Run item 4: shotgun pellet directions (unit { x, y, z } tables). Pellet 1 = the aimed direction; the others sit on two
-- rings (outer = PELLET_SPREAD deg, inner = 55 %) rotated by a shot-id based angle so the pattern varies shot to shot but
-- the client and the server compute exactly the same directions from (dir, shotId). PELLETS <= 1 returns { dir }.
function WeaponMath.pelletDirs(dir: Vec, def: Def, shotId: number): { Vec }
	local count = math.max(1, math.floor(def.PELLETS or 1))
	local out: { Vec } = { dir }
	if count == 1 then
		return out
	end
	-- basis perpendicular to dir
	local ux, uy, uz = 0, 1, 0
	if math.abs(dir.y) > 0.95 then
		ux, uy, uz = 1, 0, 0
	end
	-- right = dir x up, up2 = right x dir
	local rx, ry, rz = dir.y * uz - dir.z * uy, dir.z * ux - dir.x * uz, dir.x * uy - dir.y * ux
	local rl = math.sqrt(rx * rx + ry * ry + rz * rz)
	rx, ry, rz = rx / rl, ry / rl, rz / rl
	local vx, vy, vz = ry * dir.z - rz * dir.y, rz * dir.x - rx * dir.z, rx * dir.y - ry * dir.x
	local rot = ((shotId * 0.6180339887) % 1) * 2 * math.pi
	local ring = count - 1
	for i = 1, ring do
		local a = rot + (i - 1) / ring * 2 * math.pi
		local radius = if i % 2 == 0 then def.PELLET_SPREAD * 0.55 else def.PELLET_SPREAD
		local t = math.tan(math.rad(radius))
		local ca, sa = math.cos(a) * t, math.sin(a) * t
		local x = dir.x + rx * ca + vx * sa
		local y = dir.y + ry * ca + vy * sa
		local z = dir.z + rz * ca + vz * sa
		local l = math.sqrt(x * x + y * y + z * z)
		table.insert(out, { x = x / l, y = y / l, z = z / l })
	end
	return out
end

-- Best HitConfirm kind of several pellet hits: headkill > kill > head > hit; nil when none hit a zombie.
function WeaponMath.bestHitKind(kinds: { string }): string?
	local rank = { hit = 1, head = 2, kill = 3, headkill = 4 }
	local best: string? = nil
	for _, k in kinds do
		if best == nil or (rank[k] or 0) > (rank[best] or 0) then
			best = k
		end
	end
	return best
end

-- D-039 explosive: damage at `dist` studs from the blast centre. Full EXPLOSION_DAMAGE at 0, linear down to
-- EXPLOSION_MIN_MULT x at the radius, 0 outside it. Whole numbers, at least 1 inside the radius.
function WeaponMath.explosionDamage(def: Def, dist: number): number
	local radius = def.EXPLOSION_RADIUS or 0
	if radius <= 0 or dist > radius or dist ~= dist then
		return 0
	end
	local t = math.clamp(dist / radius, 0, 1)
	local mult = lerp(1, def.EXPLOSION_MIN_MULT or 1, t)
	return math.max(1, math.floor(def.EXPLOSION_DAMAGE * mult + 0.5))
end

-- D-039 explosive: seconds the rocket flies before it bursts (0 = instant).
function WeaponMath.rocketFlightTime(def: Def, dist: number): number
	local speed = def.PROJECTILE_SPEED or 0
	if speed <= 0 then
		return 0
	end
	return math.max(0, dist) / speed
end

-- D-039 melee: is `target` inside the swing (within MELEE_RANGE of `eye` and within half of MELEE_ARC_DEG of `look`,
-- measured flat on the ground plane so a zombie a little below the eye still counts)? `look` must be a unit vector.
function WeaponMath.inMeleeArc(def: Def, eye: Vec, look: Vec, target: Vec): boolean
	local dx, dy, dz = target.x - eye.x, target.y - eye.y, target.z - eye.z
	local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
	if dist > (def.MELEE_RANGE or 0) then
		return false
	end
	local flat = math.sqrt(dx * dx + dz * dz)
	local lflat = math.sqrt(look.x * look.x + look.z * look.z)
	if flat < 1.5 or lflat < 1e-3 then
		return true -- right on top of the player: always hit
	end
	local cos = (dx * look.x + dz * look.z) / (flat * lflat)
	return cos >= math.cos(math.rad((def.MELEE_ARC_DEG or 0) / 2))
end

-- HitConfirm kind for a hit: "hit" | "head" | "kill" | "headkill".
function WeaponMath.hitKind(location: string, killed: boolean): string
	if location == "head" then
		return if killed then "headkill" else "head"
	end
	return if killed then "kill" else "hit"
end

---------------------------------------------------------------------------------------------------- spread

-- Cone half-angle (deg): lerp(hip, ADS) + clamped bloom + movement + airborne, times the crouch multiplier.
function WeaponMath.spreadDeg(def: Def, ctx: SpreadCtx): number
	local base = lerp(def.SPREAD_HIP, def.SPREAD_ADS, math.clamp(ctx.adsAlpha, 0, 1))
	local spread = base
		+ math.clamp(ctx.bloom, 0, def.SPREAD_BLOOM_MAX)
		+ def.SPREAD_MOVE * math.clamp(ctx.speed01, 0, 1)
	if ctx.airborne then
		spread += def.SPREAD_AIR
	end
	if ctx.crouched then
		spread *= def.SPREAD_CROUCH_MULT
	end
	return spread
end

function WeaponMath.bloomStep(bloom: number, def: Def): number
	return math.min(def.SPREAD_BLOOM_MAX, bloom + def.SPREAD_BLOOM_PER_SHOT)
end

function WeaponMath.bloomDecay(bloom: number, def: Def, dt: number): number
	return math.max(0, bloom - def.SPREAD_BLOOM_DECAY * dt)
end

-- Random unit direction within a cone of half-angle `deg` around `dir` (uniform over the cone's disc).
-- rand() must return a number in [0, 1).
function WeaponMath.sampleCone(dir: Vec, deg: number, rand: () -> number): Vec
	local len = math.sqrt(dir.x * dir.x + dir.y * dir.y + dir.z * dir.z)
	local dx, dy, dz = dir.x / len, dir.y / len, dir.z / len
	local theta = math.rad(math.max(0, deg)) * math.sqrt(rand())
	local phi = 2 * math.pi * rand()
	-- orthonormal basis (u, v) perpendicular to dir
	local rx, ry, rz = 0, 1, 0
	if math.abs(dy) > 0.99 then
		rx, ry, rz = 1, 0, 0
	end
	local ux, uy, uz = dy * rz - dz * ry, dz * rx - dx * rz, dx * ry - dy * rx
	local ul = math.sqrt(ux * ux + uy * uy + uz * uz)
	ux, uy, uz = ux / ul, uy / ul, uz / ul
	local vx, vy, vz = dy * uz - dz * uy, dz * ux - dx * uz, dx * uy - dy * ux
	local s, c = math.sin(theta), math.cos(theta)
	local cp, sp = math.cos(phi), math.sin(phi)
	local ox = dx * c + (ux * cp + vx * sp) * s
	local oy = dy * c + (uy * cp + vy * sp) * s
	local oz = dz * c + (uz * cp + vz * sp) * s
	local ol = math.sqrt(ox * ox + oy * oy + oz * oz)
	return { x = ox / ol, y = oy / ol, z = oz / ol }
end

---------------------------------------------------------------------------------------------------- recoil

function WeaponMath.newRecoil(): RecoilState
	return { shots = 0, acc = 0, target = 0, sinceShot = 0 }
end

-- Pattern slot for shot n (1-based): the table in order, then the last 4 entries repeat.
function WeaponMath.patternIndex(def: Def, n: number): number
	local len = #def.RECOIL_PATTERN
	if n <= len then
		return math.max(1, n)
	end
	local cycle = math.min(4, len)
	return len - cycle + ((n - len - 1) % cycle) + 1
end

-- One shot's aim kick. Returns (newState, pitchDeg, yawDeg). Positive pitch = aim up. rand (optional, [0,1)) feeds the jitter;
-- without it no jitter is added. The recovery target grows by RECOIL_RECOVERY_FRACTION of the new pitch.
function WeaponMath.recoilStep(
	state: RecoilState,
	def: Def,
	ads: boolean,
	rand: (() -> number)?
): (RecoilState, number, number)
	local n = state.shots + 1
	local entry = def.RECOIL_PATTERN[WeaponMath.patternIndex(def, n)]
	local mult = if ads then def.RECOIL_ADS_MULT else 1
	local jp, jy = 0, 0
	if rand then
		jp = (rand() * 2 - 1) * def.RECOIL_JITTER
		jy = (rand() * 2 - 1) * def.RECOIL_JITTER
	end
	local pitch = entry[1] * mult + jp
	local yaw = entry[2] * mult + jy
	return {
		shots = n,
		acc = state.acc + pitch,
		target = state.target + def.RECOIL_RECOVERY_FRACTION * pitch,
		sinceShot = 0,
	},
		pitch,
		yaw
end

-- Time passes: after RECOIL_RECOVERY_DELAY the recovery target decays with time constant RECOIL_RECOVERY_TAU and that amount
-- of pitch (deg, positive = aim down) is handed back. After RECOIL_RESET_TIME the pattern restarts.
-- Returns (newState, recoveredPitchDeg).
function WeaponMath.recoilRecover(state: RecoilState, def: Def, dt: number): (RecoilState, number)
	local since = state.sinceShot + dt
	local shots = state.shots
	if since >= def.RECOIL_RESET_TIME then
		shots = 0
	end
	local active = math.max(0, math.min(dt, since - def.RECOIL_RECOVERY_DELAY))
	local acc, target, recovered = state.acc, state.target, 0
	if active > 0 and target > 0 then
		recovered = target * (1 - math.exp(-active / def.RECOIL_RECOVERY_TAU))
		acc -= recovered
		target -= recovered
		if target < 1e-4 then
			acc, target = 0, 0
		end
	end
	return { shots = shots, acc = acc, target = target, sinceShot = since }, recovered
end

-- The player pulled the view down by pullDownDeg: that counts toward the recovery (no double correction).
function WeaponMath.recoilCompensate(state: RecoilState, pullDownDeg: number): RecoilState
	local d = math.max(0, pullDownDeg)
	return {
		shots = state.shots,
		acc = math.max(0, state.acc - d),
		target = math.max(0, state.target - d),
		sinceShot = state.sinceShot,
	}
end

---------------------------------------------------------------------------------------------------- reload / ammo

-- (newMag, newReserve) after a reload: moves min(need, reserve) rounds into the magazine.
function WeaponMath.reloadResult(mag: number, reserve: number, magMax: number): (number, number)
	local need = math.max(0, magMax - mag)
	local take = math.min(need, math.max(0, reserve))
	return mag + take, reserve - take
end

---------------------------------------------------------------------------------------------------- validation

-- Studs the claimed origin may be away from the server's head: ORIGIN_MAX_OFFSET + min(ping, PING_CAP) x ORIGIN_SPEED_SLACK.
function WeaponMath.originAllowance(def: Def, pingSeconds: number): number
	local ping = math.min(math.max(pingSeconds, 0), def.PING_CAP)
	return def.ORIGIN_MAX_OFFSET + ping * def.ORIGIN_SPEED_SLACK
end

local function vecFinite(v: Vec): boolean
	for _, c in { v.x, v.y, v.z } do
		if type(c) ~= "number" or not finite(c) or math.abs(c) > MAX_COMPONENT then
			return false
		end
	end
	return true
end

-- Steps 1-4 of the FireWeapon validation table (architecture/weapons.md section 4) on already type-checked numbers:
-- finite origin, finite unit direction (|len - 1| <= 0.01), integer shotId with lastId < id <= lastId + SHOT_ID_MAX_GAP,
-- claim nil or a positive integer. Returns (true, "") or (false, reason).
function WeaponMath.validateFireArgs(
	o: Vec,
	d: Vec,
	id: number,
	lastId: number,
	def: Def,
	claim: number?
): (boolean, string)
	if not vecFinite(o) then
		return false, "origin_invalid"
	end
	if not vecFinite(d) then
		return false, "direction_invalid"
	end
	if math.abs(math.sqrt(d.x * d.x + d.y * d.y + d.z * d.z) - 1) > 0.01 then
		return false, "direction_not_unit"
	end
	if type(id) ~= "number" or not finite(id) or id % 1 ~= 0 then
		return false, "shot_id_invalid"
	end
	if id <= lastId then
		return false, "shot_id_replay"
	end
	if id > lastId + def.SHOT_ID_MAX_GAP then
		return false, "shot_id_gap"
	end
	if claim ~= nil and (type(claim) ~= "number" or not finite(claim) or claim % 1 ~= 0 or claim < 1) then
		return false, "claim_invalid"
	end
	return true, ""
end

---------------------------------------------------------------------------------------------------- feel helpers

-- Moves alpha toward 0/1 so a full swing takes `time` seconds.
function WeaponMath.approachAlpha(alpha: number, wantOn: boolean, dt: number, time: number): number
	local step = if time > 0 then dt / time else 1
	if wantOn then
		return math.min(1, alpha + step)
	end
	return math.max(0, alpha - step)
end

-- Walk-speed multiplier while aiming: 1 at hip, blends to the gun's ADS_MOVE_MULT (capped 0.1..1) as adsAlpha goes to 1.
function WeaponMath.adsMoveMult(adsMoveMult: number, adsAlpha: number): number
	local full = if adsMoveMult == adsMoveMult then math.clamp(adsMoveMult, 0.1, 1) else 1
	return 1 - (1 - full) * math.clamp(adsAlpha, 0, 1)
end

-- Mouse sensitivity multiplier when zoomed from baseFov to adsFov: tan(ads/2) / tan(base/2) (same screen distance per degree).
function WeaponMath.adsSensitivityScale(baseFov: number, adsFov: number): number
	return math.tan(math.rad(adsFov) / 2) / math.tan(math.rad(baseFov) / 2)
end

-- Damped spring step (semi-implicit Euler, sub-stepped so a long frame stays stable). Returns (position, velocity).
function WeaponMath.springStep(
	pos: number,
	vel: number,
	target: number,
	freqHz: number,
	zeta: number,
	dt: number
): (number, number)
	local omega = 2 * math.pi * freqHz
	local steps = math.max(1, math.ceil(dt * 120))
	local h = dt / steps
	for _ = 1, steps do
		local accel = omega * omega * (target - pos) - 2 * zeta * omega * vel
		vel += accel * h
		pos += vel * h
	end
	return pos, vel
end

-- D-045 chain lightning. From the first victim at `start`, jumps greedily to the nearest unused candidate within
-- `radius` of the LAST victim, up to `jumps` times. candidates = { { id, pos } } (the first victim excluded by the caller).
-- Returns the ids in jump order.
export type ChainCandidate = { id: number, pos: Vec }
function WeaponMath.chainTargets(start: Vec, candidates: { ChainCandidate }, radius: number, jumps: number): { number }
	local out: { number } = {}
	local used: { [number]: boolean } = {}
	local from = start
	local r2 = radius * radius
	for _ = 1, math.max(0, math.floor(jumps)) do
		local best: ChainCandidate? = nil
		local bestD = math.huge
		for _, c in candidates do
			if not used[c.id] then
				local dx, dy, dz = c.pos.x - from.x, c.pos.y - from.y, c.pos.z - from.z
				local d = dx * dx + dy * dy + dz * dz
				if d <= r2 and d < bestD then
					best = c
					bestD = d
				end
			end
		end
		if best == nil then
			break
		end
		used[best.id] = true
		table.insert(out, best.id)
		from = best.pos
	end
	return out
end

-- D-045 damage of jump `k` (1 = the first jump after the direct hit): base x falloff^k, at least 1.
function WeaponMath.chainDamage(def: Def, k: number): number
	return math.max(1, math.floor(def.DAMAGE * def.CHAIN_FALLOFF ^ k + 0.5))
end

return table.freeze(WeaponMath)
