--!strict
-- DifficultyConfig (D-094, 20-step list item 2): Easy / Normal / Hard, picked by the first player in the menu together
-- with the map (MapSelect.Choose(mapId, difficulty)) and published as ReplicatedStorage attribute "Difficulty".
-- A place with a fixed map (no map step) plays Normal. Normal is exactly the game as tuned before D-094.
-- What each preset scales (read by the server at the moment it is used):
--   HEALTH       zombie health (NPCService), so the bosses too (their health is a multiple of zombie health)
--   COUNT        zombies per round (SpawnService budget)
--   DAMAGE       damage players take (PlayerStateService filter)
--   START_POINTS points every player starts a game with (EconomyService)
--   SPEED_ROUNDS added to the round when a zombie's speed tier is rolled (Hard: runners come earlier)
-- Every number is a [HYPOTHESIS] balance placeholder (BO3 has no difficulty setting in stock Zombies).
-- Pure data + rules (Lune-tested: Difficulty.spec).

export type Preset = {
	id: string,
	name: string,
	blurb: string,
	HEALTH: number,
	COUNT: number,
	DAMAGE: number,
	START_POINTS: number,
	SPEED_ROUNDS: number,
}

local PRESETS: { Preset } = {
	{
		id = "easy",
		name = "Easy",
		blurb = "Weaker, fewer, slower dead. Start with 1500 points. For learning the maps.",
		HEALTH = 0.7,
		COUNT = 0.8,
		DAMAGE = 0.6,
		START_POINTS = 1500,
		SPEED_ROUNDS = -2,
	},
	{
		id = "normal",
		name = "Normal",
		blurb = "The night as it was meant to be.",
		HEALTH = 1,
		COUNT = 1,
		DAMAGE = 1,
		START_POINTS = 500,
		SPEED_ROUNDS = 0,
	},
	{
		id = "hard",
		name = "Hard",
		blurb = "Tougher, more of them, they hit harder and start running early.",
		HEALTH = 1.35,
		COUNT = 1.2,
		DAMAGE = 1.4,
		START_POINTS = 500,
		SPEED_ROUNDS = 3,
	},
	{
		id = "arcade", -- D-138: for fun; does not count for the highest round
		name = "Arcade",
		blurb = "Every door open, power on, 5000 Blood. A fast, crowded night. Rounds don't count for your record.",
		HEALTH = 0.9,
		COUNT = 1.5,
		DAMAGE = 0.8,
		START_POINTS = 5000,
		SPEED_ROUNDS = 3,
	},
}

local DifficultyConfig = {
	ATTRIBUTE = "Difficulty", -- on ReplicatedStorage
	DEFAULT = "normal",
	PRESETS = PRESETS,
}

local Logic = {}

-- The preset for an id; anything unknown (nil, a typo, an exploit string) is Normal.
function Logic.preset(id: any): Preset
	for _, p in PRESETS do
		if p.id == id then
			return p
		end
	end
	return PRESETS[2]
end

function Logic.isValid(id: any): boolean
	if type(id) ~= "string" then
		return false
	end
	for _, p in PRESETS do
		if p.id == id then
			return true
		end
	end
	return false
end

-- Zombies in a round after the difficulty: at least 1.
function Logic.count(total: number, preset: Preset): number
	return math.max(1, math.floor(total * preset.COUNT + 0.5))
end

-- Zombie health after the difficulty: at least 1.
function Logic.health(health: number, preset: Preset): number
	return math.max(1, math.floor(health * preset.HEALTH + 0.5))
end

-- The round used to roll the speed tier: never below 1.
function Logic.speedRound(round: number, preset: Preset): number
	return math.max(1, round + preset.SPEED_ROUNDS)
end

DifficultyConfig.logic = table.freeze(Logic)
return DifficultyConfig
