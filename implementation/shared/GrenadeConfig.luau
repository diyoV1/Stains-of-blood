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
	-- Gap step 24 (2026-12-05): BO3 refill (S01 `_zm.gsc :: award_grenades_for_survivors`, local dump read 2026-12-05 —
	-- [DECOMP] STRONGLY SUPPORTED): at each new round every player who is not downed gets 2 if they hold under 25 % of
	-- the max, 3 if under 50 %, else 4 (Logic.refill). Max 4 frags is BO3's usual count [HYPOTHESIS, asset data].
	-- Cooking [HYPOTHESIS genre rule]: the fuse starts when the pin is out; held longer, the grenade flies with less
	-- fuse left (never under COOK_MIN_FUSE); held for the whole FUSE it goes off in your hand (IN_HAND_DAMAGE to you).
	COOK_MIN_FUSE = 0.25, -- s
	IN_HAND_DAMAGE = 60, -- [HYPOTHESIS]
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
	MODEL_ID = "frag_grenade", -- ReplicatedStorage.SoBWeapons.<id>: "M69 Frag Grenade" by Riley Lewand, CC BY 4.0 (v2 2026-12-06)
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

-- Grenades after a new round starts (BO3 table; the caller skips downed players).
function Logic.refill(current: number): number
	local frac = math.max(0, current) / GrenadeConfig.MAX_COUNT
	if frac < 0.25 then
		return math.max(current, 2)
	elseif frac < 0.5 then
		return math.max(current, 3)
	end
	return math.max(current, GrenadeConfig.MAX_COUNT)
end

-- Fuse left after cooking for `cooked` s; and whether it went off in the hand.
function Logic.fuseAfterCook(cooked: number): (number, boolean)
	local c = if cooked == cooked then math.clamp(cooked, 0, GrenadeConfig.FUSE) else 0
	if c >= GrenadeConfig.FUSE - 0.05 then
		return 0, true
	end
	return math.max(GrenadeConfig.COOK_MIN_FUSE, GrenadeConfig.FUSE - c), false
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
