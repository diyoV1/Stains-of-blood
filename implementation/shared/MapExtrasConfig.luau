--!strict
-- MapExtrasConfig (D-137): the Grave Gun (a turret you rent), the Blood Gates (a pair of teleporters) and the Bone
-- Springs (jump pads). [ROBLOX] our own design; every number is a [HYPOTHESIS]. They are placed by MapExtrasService
-- from the map's own zones, so a new map gets them for free. Pure data + rules (Lune-tested: MapExtras.spec).

local MapExtrasConfig = {
	SKIP_MAPS = { TestArena = true }, -- practice yard: no room

	TURRET_NAME = "Grave Gun",
	TURRET_COST = 1500,
	TURRET_TIME = 30, -- s it fires
	TURRET_COOLDOWN = 90, -- s after it stops
	TURRET_RANGE = 60, -- studs
	TURRET_EVERY = 0.16, -- s between shots
	TURRET_SHARE = 0.12, -- of the zombie's full health per shot (so it keeps up with every round)
	TURRET_MIN = 25,

	GATE_NAME = "Blood Gate",
	GATE_COST = 750,
	GATE_CHARGE = 2.5, -- s between paying and leaving: stay on the pad
	GATE_COOLDOWN = 45, -- s, shared by both gates
	GATE_RADIUS = 7, -- studs: everyone this close goes along
	GATE_BLAST = 12, -- studs: zombies this close to where you arrive are thrown back (staggered)

	SPRING_NAME = "Bone Spring",
	SPRING_SPEED_UP = 62, -- studs/s
	SPRING_REST = 1.2, -- s before the same player can use it again
	SPRING_CLEAR = 22, -- studs of open air needed above a spring
	SPRINGS = 2,
}

local Logic = {}

-- Phase of the turret `t` s after it was bought (nil = never): "ready" | "active" | "cooldown", and s left.
function Logic.turretPhase(t: number?): (string, number)
	local c = MapExtrasConfig
	if t == nil or t >= c.TURRET_TIME + c.TURRET_COOLDOWN then
		return "ready", 0
	elseif t < c.TURRET_TIME then
		return "active", c.TURRET_TIME - t
	end
	return "cooldown", c.TURRET_TIME + c.TURRET_COOLDOWN - t
end

function Logic.turretDamage(maxHealth: number): number
	return math.max(MapExtrasConfig.TURRET_MIN, math.ceil(maxHealth * MapExtrasConfig.TURRET_SHARE))
end

-- The two points farthest apart: their indexes (nil with fewer than two).
function Logic.farthest(points: { { number } }): (number?, number?)
	local a, b, best = nil, nil, -1
	for i = 1, #points do
		for j = i + 1, #points do
			local dx, dz = points[i][1] - points[j][1], points[i][3] - points[j][3]
			local d = dx * dx + dz * dz
			if d > best then
				a, b, best = i, j, d
			end
		end
	end
	return a, b
end

MapExtrasConfig.logic = table.freeze(Logic)
return MapExtrasConfig
