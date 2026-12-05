--!strict
-- MineConfig (D-091, leftover list "placeable mines"): the "Grave Charge", our placeable mine (BO3 claymore mechanics).
-- Research: research/zombies/placeable-mines.md. Pure data + rules (Lune-tested: Mine.spec).

local MineConfig = {
	NAME = "Grave Charge",
	-- damage per zombie = round x random(DAMAGE_MIN, DAMAGE_MAX)
	-- — `_zm_spawner.gsc :: zombie_damage` — [DECOMP] STRONGLY SUPPORTED
	DAMAGE_MIN = 100,
	DAMAGE_MAX = 200,
	-- everything below — `_zm_placeable_mine.gsc` is missing from the dump — [HYPOTHESIS]
	HOLD = 2, -- mines carried after buying / at each round start
	MAX_PLANTED = 6, -- per player; a 7th removes the oldest
	ARM_TIME = 1, -- s after planting before it can go off
	TRIGGER_REACH = 5, -- studs in front of the mine
	TRIGGER_ARC = 60, -- degrees either side of its facing
	BLAST_RADIUS = 10, -- studs
	BLAST_MIN_MULT = 0.5, -- damage at the blast edge
	PLANT_DISTANCE = 2.5, -- studs in front of the player
	PLANT_COOLDOWN = 0.6, -- s between plants
	CHECK_RATE = 0.1, -- s between trigger checks
	ATTRIBUTE = "Mines", -- Player attribute: mines carried (nil = never bought)
	REMOTES = "MineRemotes",
	PLANT_REMOTE = "Plant",
}

local Logic = {}

-- Damage a mine blast does at the core on `round` (`r` = a number in [0, 1) for the random roll).
function Logic.damage(round: number, r: number): number
	local c = MineConfig
	return math.max(1, round) * (c.DAMAGE_MIN + math.floor(r * (c.DAMAGE_MAX - c.DAMAGE_MIN + 1)))
end

-- Does a zombie at offset (dx, dz) from the mine, which faces (fx, fz) (unit), set it off?
function Logic.triggers(dx: number, dz: number, fx: number, fz: number): boolean
	local c = MineConfig
	local dist = math.sqrt(dx * dx + dz * dz)
	if dist > c.TRIGGER_REACH then
		return false
	end
	if dist < 0.75 then
		return true -- standing on it
	end
	local cos = (dx * fx + dz * fz) / dist
	return cos >= math.cos(math.rad(c.TRIGGER_ARC))
end

-- Mines held after a round starts (bought players only: nil stays nil).
function Logic.refill(held: number?): number?
	if held == nil then
		return nil
	end
	return math.max(held, MineConfig.HOLD)
end

MineConfig.logic = table.freeze(Logic)
return MineConfig
