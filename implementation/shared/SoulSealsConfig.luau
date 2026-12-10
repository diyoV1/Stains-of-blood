--!strict
-- SoulSealsConfig (D-114, owner 2026-12-06): the "Soul Seals" (SS) mission on Hollowmere. Design:
-- architecture/soul-seals.md. Five hidden seals wake from AWAKEN_ROUND; breaking one pulls the team into its soul room
-- (aura colour), WAVES waves of zombies, then a warden (mini-boss) that drops the seal's item. Five items summon a Soul
-- Companion per player and save SoulSeals = 1 on every profile (GOAT camo, D-113). Every number is our own
-- [HYPOTHESIS], to tune by playtest. Pure data + rules (Lune: SoulSeals.spec).

export type Seal = {
	id: string,
	name: string,
	aura: { number }, -- RGB: the room, the sigil, the warden
	glow: { number }, -- RGB: lights and neon trims (brighter than aura)
	item: string, -- the item's name
	itemKey: string, -- asset key (ITEM_ASSETS)
	warden: string, -- the mini-boss's name
}

local SEALS: { Seal } = {
	{
		id = "drowned",
		name = "Drowned Seal",
		aura = { 10, 22, 70 },
		glow = { 60, 120, 255 },
		item = "Drowned Lantern",
		itemKey = "drowned_lantern",
		warden = "The Drowned Warden",
	},
	{
		id = "wrath",
		name = "Wrath Seal",
		aura = { 70, 6, 6 },
		glow = { 220, 40, 30 },
		item = "Wrath Heart",
		itemKey = "wrath_heart",
		warden = "The Wrathful Warden",
	},
	{
		id = "blood",
		name = "Blood Seal",
		aura = { 120, 0, 18 },
		glow = { 255, 20, 50 },
		item = "Cradle Child",
		itemKey = "cradle_child",
		warden = "The Blood Mother",
	},
	{
		id = "hex",
		name = "Hex Seal",
		aura = { 45, 10, 70 },
		glow = { 170, 70, 255 },
		item = "Hex Doll",
		itemKey = "hex_doll",
		warden = "The Hex Weaver",
	},
	{
		id = "void",
		name = "Void Seal",
		aura = { 6, 4, 10 },
		glow = { 120, 110, 150 },
		item = "Void Skull",
		itemKey = "void_skull",
		warden = "The Void Herald",
	},
}

local SoulSealsConfig = {
	MAPS = { Hollowmere = "Hollowmere", Zone7 = "Zone-7", Ashfall = "the depot" }, -- D-137: every story map
	SEALS = SEALS,
	AWAKEN_ROUND = 8,
	BREAK_HOLD = 2.5, -- s holding E on a sigil
	TAKE_HOLD = 1.0, -- s holding E on the item
	SUMMON_HOLD = 4.0, -- s holding E on the Soul Altar
	PROMPT_REACH = 9, -- studs
	PULL_DELAY = 2.5, -- s between the break and the pull (warning on screen)
	WAVES = 3,
	WAVE_BASE = 6, -- zombies in wave 1 with one player
	WAVE_PER_PLAYER = 3,
	WAVE_STEP = 3, -- more per wave after the first
	WAVE_PER_SEAL = 2, -- more per wave for each seal already broken
	WAVE_GAP = 4, -- s between waves
	WAVE_SPAWN_GAP = 0.35, -- s between two zombies of a wave
	WARDEN_HEALTH_MULT = 45, -- x a normal zombie of this round, per player
	WARDEN_SCALE = 2.0,
	WARDEN_DAMAGE_MULT = 1.4,
	PULSE_EVERY = 7, -- s between soul pulses
	PULSE_WARN = 1.3, -- s of warning ring before it hits
	PULSE_RADIUS = 14, -- studs
	PULSE_DAMAGE = 45,
	RETURN_DELAY = 4, -- s after the item is taken
	RETRY_DELAY = 30, -- s before a failed seal can be tried again
	ROOM_ORIGIN = { -6000, 400, -6000 }, -- far from every map (Vector3 built by the server)
	ROOM_RADIUS = 52,
	-- the Soul Companion
	COMPANION_FIRE = 0.45, -- s between shots
	COMPANION_RANGE = 70, -- studs
	COMPANION_DAMAGE_SHARE = 0.4, -- of the target zombie's max health per shot (3 shots kill)
	COMPANION_DAMAGE_MIN = 60,
	COMPANION_MAX = 4,
	-- uploaded Sketchfab models (CC BY 4.0, content/asset-register.md section 6f); 0 = code-built stand-in
	ITEM_ASSETS = {
		drowned_lantern = 132888851705393,
		wrath_heart = 90306720755777,
		cradle_child = 102035204640150,
		hex_doll = 106709805185849,
		void_skull = 101266657534243,
	} :: { [string]: number },
	ITEM_SIZE = 2.2, -- studs: the item is scaled so its longest side is this
	FOLDER = "SoulSeals", -- ReplicatedStorage folder: attributes + RemoteEvent "Event"
	ROOM_ATTRIBUTE = "InSoulRoom", -- Player attribute: seal number while in its room (client lighting)
	COMPANION_ATTRIBUTE = "SoulCompanion", -- Player attribute: true once summoned
}

local Logic = {}

-- Zombies in wave `wave` (1..WAVES) with `players` players and `broken` seals already broken before this one.
function Logic.waveSize(wave: number, players: number, broken: number): number
	local c = SoulSealsConfig
	local p = math.max(1, math.floor(players))
	return c.WAVE_BASE + c.WAVE_PER_PLAYER * (p - 1) + c.WAVE_STEP * (math.max(1, wave) - 1) + c.WAVE_PER_SEAL * broken
end

-- Warden health from a normal zombie's health this round.
function Logic.wardenHealth(zombieHealth: number, players: number): number
	return math.floor(math.max(1, zombieHealth) * SoulSealsConfig.WARDEN_HEALTH_MULT * math.max(1, players))
end

-- Companion damage per shot against a zombie of `maxHealth`.
function Logic.companionDamage(maxHealth: number): number
	local c = SoulSealsConfig
	return math.max(c.COMPANION_DAMAGE_MIN, math.ceil(maxHealth * c.COMPANION_DAMAGE_SHARE))
end

-- Taken items as a bitmask: is seal `i` taken? / set it / count / all five?
function Logic.has(mask: number, i: number): boolean
	return bit32.btest(mask, bit32.lshift(1, i - 1))
end

function Logic.add(mask: number, i: number): number
	return bit32.bor(mask, bit32.lshift(1, i - 1))
end

function Logic.count(mask: number): number
	local n = 0
	for i = 1, #SEALS do
		if Logic.has(mask, i) then
			n += 1
		end
	end
	return n
end

function Logic.complete(mask: number): boolean
	return Logic.count(mask) == #SEALS
end

function SoulSealsConfig.rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

return {
	config = SoulSealsConfig,
	logic = table.freeze(Logic),
}
