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

return {
	config = GrenadeConfig,
	logic = table.freeze(Logic),
}
