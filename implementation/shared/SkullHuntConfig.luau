--!strict
-- SkullHuntConfig (D-097, 20-step list item 5): "The Watching Skulls", a hidden secret on every zombie map.
-- Three small skulls with faint red eyes sit high on walls in three different zones (hand-placed with a BasePart
-- attribute SecretSpot = true under Workspace.Map, else found automatically: a wall seen from the zone centre, placed
-- above head height). Nothing on the HUD says they exist. Shooting one breaks it (a red flash and a whisper line for
-- everyone); breaking all three in one game rewards every player once: REWARD_POINTS and one free random perk.
-- No hidden song (sound is the owner's decision). Original design; every number is a [HYPOTHESIS] placeholder.
-- Pure data + rules (Lune-tested: SkullHunt.spec).

local SkullHuntConfig = {
	COUNT = 3,
	ATTRIBUTE = "SecretSpot", -- hand-placed spots
	TARGET_ATTRIBUTE = "SecretSkull", -- on the skull parts (index); DamageService's world-hit hook looks for it
	HEIGHT_MIN = 7, -- studs above the zone floor
	HEIGHT_MAX = 11,
	WALL_MIN = 8, -- studs from the zone centre to the wall it sits on
	WALL_MAX = 60,
	SIZE = 0.9, -- skull size (studs): small on purpose
	REWARD_POINTS = 2000,
	REWARD_PERK = true,
	-- the whisper lines (one per skull broken, then the reward line)
	WHISPERS = {
		"Something in the walls just closed an eye.",
		"Two eyes shut. The last one is watching you.",
	},
	REWARD_LINE = "The dead stop watching. They leave you a gift.",
}

local Logic = {}

-- A skull break: `broken` is the set of indices already broken. Returns the new count and whether it was the last.
function Logic.breakSkull(broken: { [number]: boolean }, index: number, count: number): (number, boolean)
	if type(index) ~= "number" or index < 1 or index > count or index ~= math.floor(index) or broken[index] then
		local n = 0
		for _ in broken do
			n += 1
		end
		return n, false
	end
	broken[index] = true
	local n = 0
	for _ in broken do
		n += 1
	end
	return n, n == count
end

-- The height of a skull above the floor for a roll in [0, 1).
function Logic.height(roll: number): number
	return SkullHuntConfig.HEIGHT_MIN
		+ (SkullHuntConfig.HEIGHT_MAX - SkullHuntConfig.HEIGHT_MIN) * math.clamp(roll, 0, 1)
end

SkullHuntConfig.logic = table.freeze(Logic)
return SkullHuntConfig
