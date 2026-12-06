--!strict
-- PhoneConfig (D-104, owner request 2026-12-06: "the phone you can pull to detect where the objects of the current
-- mission are"): the tracker phone. Pull it out (KEY BINDS "Phone", default M; gamepad hold Y; touch "Phone") and its
-- radar shows the current objective: an arrow / blip, the distance, above / below, and a ping that speeds up as you get
-- closer. While it is out the gun is lowered (no fire / aim / reload). It runs on a battery that drains while out and
-- recharges while away. Our own design ([HYPOTHESIS] design, [ROBLOX] HYPOTHESIS values).
-- Objectives are parts tagged TAG (CollectionService, replicated) by the server services that own them (QuestService:
-- the three items while not taken, then the altar), with attributes LABEL_ATTR (text), PRIORITY_ATTR (lower = first)
-- and ACTIVE_ATTR (false = hidden from the phone). Pure data + rules (Lune: Phone.spec); the UI is Hud/PhoneController.

local PhoneConfig = {
	KEY_ACTION = "phone", -- KeybindConfig action (default M)
	GAMEPAD_KEY = "ButtonY", -- hold; a tap stays "swap weapon"
	GAMEPAD_HOLD = 0.35, -- s
	TAG = "SoB_Objective",
	LABEL_ATTR = "ObjectiveLabel",
	PRIORITY_ATTR = "ObjectivePriority",
	ACTIVE_ATTR = "ObjectiveActive",
	-- owner request 2026-12-06: "select before what mission you want to trace". Each objective names its mission;
	-- the phone lists the missions that have something to track and follows only the chosen one.
	MISSION_ATTR = "ObjectiveMission",
	MAX_MISSIONS = 6, -- rows on the pick page (keys 1..6)

	-- battery (share of a full charge)
	DRAIN_PER_SEC = 1 / 40, -- 40 s of use on a full battery
	CHARGE_PER_SEC = 1 / 60, -- a full recharge in 60 s while put away
	RESTART_AT = 0.25, -- an empty phone turns on again only from this charge

	-- radar
	RADAR_RANGE = 160, -- studs at the rim; farther objectives sit on the rim as an arrow
	NEAR = 12, -- studs: "HERE"
	HEIGHT_HINT = 8, -- studs of height difference before "ABOVE" / "BELOW"
	PING_FAR = 2.0, -- s between pings at RADAR_RANGE or farther
	PING_NEAR = 0.25, -- s between pings at NEAR or closer
	SLIDE_TIME = 0.25, -- s to raise / lower the phone

	-- sounds: empty until the owner uploads them (like SoundConfig); an empty id plays nothing
	SOUND_PING = "rbxassetid://9113880475", -- ProSoundEffects monitor beep
	SOUND_RAISE = "rbxassetid://9125434359", -- ProSoundEffects phone button clicks
}

-- Positions are plain { X, Y, Z } tables (a Vector3 works too), so the rules run in Lune without Roblox types.
export type Vec = { X: number, Y: number, Z: number }
export type Objective = { position: Vec, label: string, priority: number, mission: string? }

local Logic = {}

local function dist(a: Vec, b: Vec): number
	local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end
Logic.distance = dist

local function missionOf(o: Objective): string
	return o.mission or o.label
end
Logic.missionOf = missionOf

-- The missions in `list`, once each, most urgent first (lowest priority of any of its objectives, then by name).
function Logic.missions(list: { Objective }): { string }
	local best: { [string]: number } = {}
	local names: { string } = {}
	for _, o in list do
		local m = missionOf(o)
		if best[m] == nil then
			table.insert(names, m)
			best[m] = o.priority
		elseif o.priority < best[m] then
			best[m] = o.priority
		end
	end
	table.sort(names, function(a: string, b: string): boolean
		if best[a] ~= best[b] then
			return best[a] < best[b]
		end
		return a < b
	end)
	return names
end

-- The objective to track from `from`: the lowest priority number, the nearest among equals. nil when there is none.
-- With `mission`, only that mission's objectives count (all of them when it has none left).
function Logic.pick(list: { Objective }, from: Vec, mission: string?): Objective?
	if mission ~= nil then
		local only: { Objective } = {}
		for _, o in list do
			if missionOf(o) == mission then
				table.insert(only, o)
			end
		end
		if #only > 0 then
			list = only
		end
	end
	local best: Objective? = nil
	local bestDist = math.huge
	for _, o in list do
		local d = dist(o.position, from)
		if best == nil or o.priority < best.priority or (o.priority == best.priority and d < bestDist) then
			best = o
			bestDist = d
		end
	end
	return best
end

-- Bearing of `target` seen from `from` with the camera looking along `look` (only X / Z used): radians, 0 = straight
-- ahead, positive = to the right. A `look` with no flat part counts as looking along -Z.
function Logic.bearing(from: Vec, look: Vec, target: Vec): number
	local fx, fz = look.X, look.Z
	local fl = math.sqrt(fx * fx + fz * fz)
	if fl < 1e-6 then
		fx, fz, fl = 0, -1, 1
	end
	fx, fz = fx / fl, fz / fl
	local dx, dz = target.X - from.X, target.Z - from.Z
	if dx * dx + dz * dz < 1e-9 then
		return 0
	end
	-- the right vector of a camera looking along (fx, 0, fz) is (-fz, 0, fx)
	local ahead = dx * fx + dz * fz
	local right = dx * -fz + dz * fx
	return math.atan2(right, ahead)
end

-- Blip position on the radar: (x, y) in -1..1 (x right, y up = ahead) and whether it was clamped to the rim.
function Logic.blip(from: Vec, look: Vec, target: Vec): (number, number, boolean)
	local dx, dz = target.X - from.X, target.Z - from.Z
	local r = math.sqrt(dx * dx + dz * dz) / PhoneConfig.RADAR_RANGE
	local clamped = r > 1
	if clamped then
		r = 1
	end
	local a = Logic.bearing(from, look, target)
	return math.sin(a) * r, math.cos(a) * r, clamped
end

-- Seconds between pings for a distance (linear from PING_NEAR at NEAR to PING_FAR at RADAR_RANGE).
function Logic.pingInterval(distance: number): number
	local c = PhoneConfig
	local u = math.clamp((distance - c.NEAR) / (c.RADAR_RANGE - c.NEAR), 0, 1)
	return c.PING_NEAR + (c.PING_FAR - c.PING_NEAR) * u
end

-- "ABOVE" / "BELOW" / "" for a height difference (target minus player).
function Logic.heightHint(dy: number): string
	if dy > PhoneConfig.HEIGHT_HINT then
		return "ABOVE"
	elseif dy < -PhoneConfig.HEIGHT_HINT then
		return "BELOW"
	end
	return ""
end

-- Distance text: "HERE" when near, else whole studs ("34 studs").
function Logic.distanceText(distance: number): string
	if distance <= PhoneConfig.NEAR then
		return "HERE"
	end
	return string.format("%d studs", math.floor(distance + 0.5))
end

-- One battery step. Returns the new charge (0..1) and whether the phone may stay / come out:
-- out = drain; away = charge; an empty phone stays off until RESTART_AT ("dead" until then).
function Logic.battery(charge: number, out: boolean, dead: boolean, dt: number): (number, boolean)
	local c = PhoneConfig
	if out and not dead then
		charge = math.max(0, charge - c.DRAIN_PER_SEC * dt)
		if charge <= 0 then
			return 0, true
		end
		return charge, false
	end
	charge = math.min(1, charge + c.CHARGE_PER_SEC * dt)
	if dead and charge >= c.RESTART_AT then
		dead = false
	end
	return charge, dead
end

PhoneConfig.logic = table.freeze(Logic)
return PhoneConfig
