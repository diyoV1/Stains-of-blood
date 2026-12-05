--!strict
-- GrenadeConfig (owner request 2026-12-04: "add a grenade you can throw"): frag grenade numbers + the pure rules
-- (count refill, damage per round). GrenadeService (server) runs the throw, the physics ball and the blast through
-- DamageService.explode; GrenadeController (client) sends the throw intent. Count rules follow the stock idea of a
-- lethal refilled each round ([STOCK] from play memory, not researched: HYPOTHESIS); every number [ROBLOX] HYPOTHESIS.

local GrenadeConfig = table.freeze({
	ATTRIBUTE = "Grenades", -- Player attribute: grenades carried
	REMOTES_FOLDER = "GrenadeRemotes",
	THROW_REMOTE = "Throw", -- C->S (origin: Vector3, direction: Vector3)
	KEY = "T", -- Enum.KeyCode name; gamepad: ButtonR1
	GAMEPAD_KEY = "ButtonR1",
	START_COUNT = 2,
	MAX_COUNT = 4,
	REFILL_PER_ROUND = 2,
	COOLDOWN = 0.9, -- s between throws (server rate limit)
	FUSE = 2.0, -- s from throw to blast
	THROW_SPEED = 62, -- studs/s along the aim
	THROW_LIFT = 10, -- studs/s extra upward
	SPAWN_AHEAD = 2.2, -- studs in front of the eye
	MAX_ORIGIN_OFFSET = 6, -- studs: origin must be this close to the thrower's head
	RADIUS = 16, -- studs
	EDGE_MULT = 0.25, -- damage at the edge of the radius
	-- damage at the centre: BASE + PER_ROUND x round, capped (round 1 = 450, round 10 = 1350: kills a crowd early,
	-- softens it later). [ROBLOX] HYPOTHESIS balance
	DAMAGE_BASE = 350,
	DAMAGE_PER_ROUND = 100,
	DAMAGE_MAX = 3000,
	BALL_SIZE = 0.8,
	-- 2026-12-05 owner: "open the bomb, hold it and it marks where it will land, then throw" (client animation)
	MODEL_ID = "frag_grenade", -- ReplicatedStorage.SoBWeapons.<id>: "M67 Fragmentation Grenade" by Vextin, CC BY 4.0
	MODEL_LENGTH = 0.75, -- studs, longest side of the world model (the thrown one)
	VIEW_LENGTH = 0.42, -- studs, longest side of the first-person one
	PIN_TIME = 0.32, -- s: raise + pull the pin (a quick tap pulls, then throws)
	THROW_TIME = 0.28, -- s: arm swings forward; the grenade leaves the hand at RELEASE_AT
	RELEASE_AT = 0.1,
	ARC_STEP = 0.04, -- s between predicted arc points
	ARC_MAX_TIME = 3, -- s of flight shown at most
	ARC_DOTS = 40,
})

local Logic = {}

-- Grenades after a new round starts.
function Logic.refill(current: number): number
	return math.min(GrenadeConfig.MAX_COUNT, math.max(0, current) + GrenadeConfig.REFILL_PER_ROUND)
end

-- Centre damage of a grenade thrown on `round`.
function Logic.centreDamage(round: number): number
	local r = math.max(1, math.floor(round))
	return math.min(GrenadeConfig.DAMAGE_MAX, GrenadeConfig.DAMAGE_BASE + GrenadeConfig.DAMAGE_PER_ROUND * r)
end

-- Where the grenade starts and how fast it goes, from the thrower's eye and aim (server and the client marker use
-- the same numbers, so the marker shows where it really lands).
function Logic.launch(origin: Vector3, direction: Vector3): (Vector3, Vector3)
	local dir = direction.Unit
	return origin + dir * GrenadeConfig.SPAWN_AHEAD,
		dir * GrenadeConfig.THROW_SPEED + Vector3.new(0, GrenadeConfig.THROW_LIFT, 0)
end

-- Point on the flight arc `t` seconds after the throw (no drag; gravity in studs/s^2, pointing down).
function Logic.arcPoint(start: Vector3, velocity: Vector3, gravity: number, t: number): Vector3
	return start + velocity * t + Vector3.new(0, -0.5 * gravity * t * t, 0)
end

return {
	config = GrenadeConfig,
	logic = table.freeze(Logic),
}
