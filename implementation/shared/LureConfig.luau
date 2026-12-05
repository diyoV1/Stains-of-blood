--!strict
-- LureConfig (gap step 8, owner go 2026-12-05): the "Wailing Doll", our original lure grenade (the BO3 idea: a
-- thrown distraction that zombies chase instead of players, then it blows up).
-- BO3 rules used (research zombies/lure-grenade.md):
--   * an active point of interest overrides the player target; a zombie picks the NEAREST active one inside its
--     attract radius (default 1536 units) — [DECOMP] STRONGLY SUPPORTED (`_zm_utility.gsc :: create_zombie_point_of_
--     interest`, `get_zombie_point_of_interest`).
--   * zombies do not attack while a point of interest holds them — [DECOMP] STRONGLY SUPPORTED (melee condition
--     "no POI override", `zombie.gsc :: zombieshouldmeleecondition`).
--   * lure lifetime, explosion, count per pickup and "from the box" — the weapon script itself is not in our dump:
--     [STOCK] from play memory, HYPOTHESIS. Every stud number [ROBLOX] HYPOTHESIS (unit conversion open, D-002).
-- Pure data + rules, no Roblox APIs (Lune-tested: Lure.spec).

local LureConfig = table.freeze({
	ID = "wailing_doll", -- box result id (not a gun)
	DISPLAY_NAME = "Wailing Doll",
	ATTRIBUTE = "Lures", -- Player attribute: dolls carried
	KIND = "lure", -- 3rd argument of GrenadeRemotes.Throw
	KEY_ACTION = "lure", -- KeybindConfig action (default Z); gamepad DPadLeft
	GAMEPAD_KEY = "ButtonL1", -- gap step 25: BO3 tactical button
	COUNT_FROM_BOX = 3, -- dolls given when taken from the box (refills to this)
	MAX_COUNT = 3,
	RARITY = "rare", -- box weight class (ArmoryConfig.BOX_WEIGHTS)
	ATTRACT_RADIUS = 110, -- studs a zombie must be within to be pulled (1536 units [DECOMP], converted HYPOTHESIS)
	ARRIVE_DISTANCE = 4, -- studs: a zombie this close stops and stares at it
	SETTLE_SPEED = 4, -- studs/s: below this the thrown doll counts as landed and starts wailing
	MAX_SETTLE_TIME = 2.5, -- s: starts wailing after this even if still rolling
	ACTIVE_TIME = 8, -- s of wailing, then the blast
	BLAST_RADIUS = 18, -- studs
	BLAST_DAMAGE_MULT = 1.5, -- x the frag's centre damage for the round
	MODEL_HEIGHT = 0.9, -- studs (thrown / box)
	VIEW_HEIGHT = 0.5, -- studs (first person)
})

export type LurePoint = { x: number, y: number, z: number }

local Logic = {}

-- Index of the lure a zombie at (x, y, z) follows: the nearest one within `radius`, or nil (go for players).
function Logic.pick(x: number, y: number, z: number, lures: { LurePoint }, radius: number): number?
	local best: number? = nil
	local bestD = radius * radius
	for i, l in lures do
		local dx, dy, dz = l.x - x, l.y - y, l.z - z
		local d = dx * dx + dy * dy + dz * dz
		if d <= bestD then
			best = i
			bestD = d
		end
	end
	return best
end

-- Dolls after taking one from the box (refill to COUNT_FROM_BOX, never above MAX_COUNT, never fewer than held).
function Logic.afterPickup(current: number): number
	return math.min(LureConfig.MAX_COUNT, math.max(math.max(0, current), LureConfig.COUNT_FROM_BOX))
end

-- Has the thrown doll landed? (slow enough, or rolled for too long)
function Logic.settled(speed: number, age: number): boolean
	return speed <= LureConfig.SETTLE_SPEED or age >= LureConfig.MAX_SETTLE_TIME
end

return {
	config = LureConfig,
	logic = table.freeze(Logic),
}
