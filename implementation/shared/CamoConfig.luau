--!strict
-- CamoConfig (D-100, rebuilt as D-105, owner request 2026-12-06): weapon camos. Cosmetic only. Our own design; the
-- ladder shape (a set of base camos from challenges, then mastery camos that each unlock the next) follows how recent
-- CoD games structure camos [COMMUNITY: PC Gamer / GameSpot BO6 camo guides, see research/game-design/camos.md].
-- Names and looks are original.
--   * 54 BASE camos per gun = 6 challenge TRACKS x 9 steps, each track counted on its own with that gun:
--     kills, headshot kills, special-zombie kills, multi-kills (MULTI_COUNT kills chained within MULTI_GAP s),
--     close kills (<= CLOSE studs), long kills (>= LONG studs). Step i of a track unlocks at steps[i].
--   * MASTERY, per gun, in order: SILVER = all 54 base camos; GOLD = GOLD_NEED headshot kills after Silver;
--     ULTRA = ULTRA_NEED multi-kills after Gold; DEVIL = DEVIL_NEED kills after Ultra. Each counter only runs once the
--     camo before it is unlocked.
--   * A forged twin counts for its base gun. The player picks the camo worn on each gun (menu CAMOS); with no pick the
--     best unlocked one is worn, and a new mastery camo is put on automatically.
-- Saved per player (DataStore STORE_NAME): { [baseWeaponId] = Stats }. The old D-100 save (kills per gun) is read as
-- the kills track. Pure data + rules, no Roblox APIs (Lune: Camo.spec). Painting / effects: CamoPaint, CamoFx.
-- Challenge counts are [HYPOTHESIS] values.

export type Look = {
	name: string,
	color: { number },
	color2: { number }?, -- every other part (two-tone)
	material: string,
	material2: string?,
	reflectance: number?,
	fx: string?, -- "shine" | "galaxy" | "hell" | "goat" | "void" | "fire" | "water" | "light" | "storm" (CamoFx)
}
export type Track = { id: string, name: string, text: string, steps: { number }, looks: { Look } }
export type Camo = Look & { index: number, track: string?, need: number?, mastery: string?, element: number? }
export type Stats = { [string]: number } -- k h s m c l g u d (counts) + eq (picked camo index, 0 = auto)

local function look(name: string, material: string, c: { number }, extra: any?): Look
	local l: any = { name = name, material = material, color = c }
	if extra then
		for k, v in extra do
			l[k] = v
		end
	end
	return l
end

local TRACKS: { Track } = {
	{
		id = "k",
		name = "Decay",
		text = "Kills",
		steps = { 25, 50, 100, 150, 250, 350, 500, 650, 800 },
		looks = {
			look("Rust", "CorrodedMetal", { 138, 72, 40 }),
			look("Bone", "Limestone", { 222, 210, 184 }),
			look("Ash", "Slate", { 92, 90, 88 }),
			look("Moss", "LeafyGrass", { 70, 92, 42 }),
			look("Bog", "Mud", { 82, 62, 40 }),
			look("Tar", "Asphalt", { 26, 23, 21 }),
			look("Kiln Clay", "ClayRoofTiles", { 160, 82, 52 }),
			look("Grave Dirt", "Ground", { 72, 56, 40 }, { color2 = { 40, 30, 22 } }),
			look("Coffin Oak", "WoodPlanks", { 92, 56, 36 }, { color2 = { 30, 22, 18 }, material2 = "Metal" }),
		},
	},
	{
		id = "h",
		name = "Stone",
		text = "Headshot kills",
		steps = { 10, 25, 50, 80, 120, 170, 230, 300, 400 },
		looks = {
			look("Tomb Marble", "Marble", { 228, 226, 220 }),
			look("Red Granite", "Granite", { 140, 82, 76 }),
			look("Basalt", "Basalt", { 46, 44, 46 }),
			look("Desert Grave", "Sandstone", { 196, 160, 110 }),
			look("Blue Slate", "Slate", { 66, 80, 98 }),
			look("Crypt Cobble", "Cobblestone", { 110, 106, 100 }, { color2 = { 60, 58, 56 } }),
			look("River Pebble", "Pebble", { 140, 130, 116 }),
			look("Old Road", "Pavement", { 90, 90, 94 }, { color2 = { 200, 170, 40 } }),
			look("Obsidian", "Glass", { 16, 14, 20 }, { reflectance = 0.35 }),
		},
	},
	{
		id = "s",
		name = "Beast",
		text = "Special zombie kills",
		steps = { 3, 6, 10, 15, 20, 30, 40, 55, 70 },
		looks = {
			look("Tanned Hide", "Leather", { 120, 78, 46 }),
			look("Stitched Skin", "Fabric", { 196, 160, 130 }, { color2 = { 120, 30, 30 } }),
			look("Scale", "DiamondPlate", { 60, 100, 56 }),
			look("Venom", "Glass", { 40, 120, 40 }, { reflectance = 0.2 }),
			look("Bile", "Mud", { 150, 160, 40 }),
			look("Acid", "SmoothPlastic", { 120, 220, 40 }, { color2 = { 30, 40, 20 } }),
			look("Ironhide", "Metal", { 110, 112, 118 }, { color2 = { 60, 30, 26 }, material2 = "CorrodedMetal" }),
			look("Crawler", "Rubber", { 44, 40, 44 }),
			look("Hound", "Fabric", { 24, 20, 20 }, { color2 = { 230, 110, 30 } }),
		},
	},
	{
		id = "m",
		name = "Fire",
		text = "Multi-kills",
		steps = { 2, 5, 10, 15, 20, 30, 40, 50, 65 },
		looks = {
			look("Ember", "CrackedLava", { 120, 40, 20 }),
			look("Cinder", "Basalt", { 34, 30, 30 }, { color2 = { 210, 90, 30 }, material2 = "SmoothPlastic" }),
			look("Char", "Asphalt", { 18, 16, 16 }),
			look("Flame", "SmoothPlastic", { 240, 110, 20 }, { color2 = { 250, 210, 60 } }),
			look("Smoke", "Concrete", { 120, 120, 124 }),
			look("Brimstone", "Sandstone", { 214, 190, 60 }),
			look("Magma", "CrackedLava", { 200, 30, 10 }),
			look("Furnace Brick", "Brick", { 150, 60, 40 }),
			look("Forge Steel", "Metal", { 220, 120, 50 }, { reflectance = 0.2 }),
		},
	},
	{
		id = "c",
		name = "Blood",
		text = "Close kills",
		steps = { 10, 25, 50, 80, 120, 160, 200, 250, 300 },
		looks = {
			look("Blood", "Glass", { 120, 8, 12 }, { reflectance = 0.15 }),
			look("Clot", "Plastic", { 90, 10, 16 }),
			look("Vein", "SmoothPlastic", { 140, 16, 20 }, { color2 = { 40, 50, 120 } }),
			look("Gore", "Carpet", { 150, 20, 24 }),
			look("Butcher Tile", "CeramicTiles", { 230, 226, 220 }, { color2 = { 150, 16, 16 } }),
			look("Scab", "Pebble", { 110, 50, 40 }),
			look("Flesh", "Rubber", { 200, 130, 120 }),
			look("Bruise", "Fabric", { 80, 40, 90 }, { color2 = { 60, 80, 40 } }),
			look("Crimson", "Foil", { 180, 10, 20 }, { reflectance = 0.25 }),
		},
	},
	{
		id = "l",
		name = "Cold",
		text = "Long-range kills",
		steps = { 10, 25, 50, 80, 120, 160, 200, 250, 300 },
		looks = {
			look("Frost", "Ice", { 170, 210, 230 }),
			look("Glacier", "Glacier", { 120, 180, 220 }),
			look("Snowfall", "Snow", { 236, 240, 244 }),
			look("Salt", "Salt", { 210, 206, 196 }),
			look("Steel", "Metal", { 150, 154, 160 }, { reflectance = 0.15 }),
			look("Gunmetal", "DiamondPlate", { 60, 64, 70 }),
			look("Night", "Fabric", { 22, 26, 48 }, { color2 = { 12, 12, 16 } }),
			look("Ghost", "Glass", { 220, 230, 240 }, { reflectance = 0.1 }),
			look("Moonlight", "Foil", { 190, 200, 220 }, { reflectance = 0.2 }),
		},
	},
}

local CamoConfig = {
	STORE_NAME = "SoB_Camo_v1", -- same store: the old save is upgraded on load
	ATTRIBUTE = "Camos", -- Player attribute: JSON { [baseWeaponId] = worn camo index } (painting)
	PROGRESS_ATTRIBUTE = "CamoProgress", -- Player attribute: JSON { [baseWeaponId] = Stats } (menu)
	FORGED_SUFFIX = "_forged",
	CLOSE = 8, -- studs
	LONG = 45, -- studs
	MULTI_COUNT = 3, -- kills chained ...
	MULTI_GAP = 1.0, -- ... each within this many seconds of the last
	GOLD_NEED = 150, -- headshot kills after Silver
	ULTRA_NEED = 30, -- multi-kills after Gold
	DEVIL_NEED = 666, -- kills after Ultra
	TRACKS = TRACKS,
	CAMOS = {} :: { Camo },
	BASE_COUNT = 0,
	SILVER = 0,
	GOLD = 0,
	ULTRA = 0,
	DEVIL = 0,
	-- G = 1: this gun may wear the GOAT camo (the server sets it on every gun once the account qualifies)
	STAT_KEYS = { "k", "h", "s", "m", "c", "l", "g", "u", "d", "G", "B" },
	GOAT = 0,
	GOAT_RANK = 60, -- 2026-12-06 owner pick: the GOAT camo = Soul Seals mission finished + top rank (60)
	GOAT_TEXT = "Finish the Soul Seals mission and reach rank 60",
	-- 2026-12-06 (owner: "another 5 camos ... like a dark hole with dark matter floating particles ... fire element and
	-- water and light ... with a 3d model"): the ELEMENTAL camos, after Devil, each needs the one before and more kills
	-- after Ultra (the Devil counter keeps running). Each has a 3D piece floating around the gun (CamoFx) and particles.
	ELEMENT_NEED = { 800, 1000, 1250, 1500, 2000 } :: { number },
	-- D-140 Satan's Blood: the best skin in the game. B = 1 on every gun once the account finished STORY chapter 4.
	SATAN = 0,
	SATAN_TEXT = "Finish the last story chapter: The Last One",
	ELEMENTS = {} :: { number }, -- camo indices, in unlock order
	-- Sketchfab models (CC BY 4.0, uploaded 2026-12-06, see content/asset-register.md 6g); void is built from parts
	ELEMENT_MODELS = {
		fire = 86873221532863,
		water = 103394013953717,
		light = 80921931041838,
		storm = 95684403584852,
		satan = 73804959714745, -- D-140: the hell kit (SatanKit)
	} :: { [string]: number },
}

-- build the list: 54 base camos, then the four mastery camos
for t, track in TRACKS do
	assert(#track.steps == #track.looks, "camo track " .. track.id)
	for i, l in track.looks do
		local camo: any = table.clone(l)
		camo.index = #CamoConfig.CAMOS + 1
		camo.track = track.id
		camo.need = track.steps[i]
		camo.step = i
		camo.trackIndex = t
		table.insert(CamoConfig.CAMOS, camo)
	end
end
CamoConfig.BASE_COUNT = #CamoConfig.CAMOS
local MASTERY: { any } = {
	{ id = "silver", name = "Silver", material = "Foil", color = { 214, 220, 228 }, reflectance = 0.5, fx = "shine" },
	{ id = "gold", name = "Gold", material = "Foil", color = { 255, 190, 52 }, reflectance = 0.5, fx = "shine" },
	{
		id = "ultra",
		name = "Ultra",
		material = "Glass",
		material2 = "ForceField",
		color = { 40, 12, 80 },
		color2 = { 110, 60, 255 },
		reflectance = 0.3,
		fx = "galaxy",
	},
	{
		id = "devil",
		name = "Devil",
		material = "CrackedLava",
		material2 = "Glass",
		color = { 70, 0, 0 },
		color2 = { 14, 4, 6 },
		reflectance = 0.25,
		fx = "hell",
	},
	-- 2026-12-06 (owner: "a legendary camo that only the goats can have with tremendous amount of effects and
	-- tracers"): account-wide, not per gun. Every mastery effect at once in gold, violet and crimson.
	{
		id = "goat",
		name = "GOAT",
		material = "Foil",
		material2 = "ForceField",
		color = { 255, 196, 60 },
		color2 = { 170, 90, 255 },
		reflectance = 0.45,
		fx = "goat",
	},
}
for _, m in MASTERY do
	local camo: any = table.clone(m)
	camo.mastery = m.id
	camo.index = #CamoConfig.CAMOS + 1
	table.insert(CamoConfig.CAMOS, camo)
	CamoConfig[string.upper(m.id)] = camo.index
end
local ELEMENTS: { any } = {
	{
		id = "void",
		name = "Event Horizon",
		material = "Glass",
		material2 = "ForceField",
		color = { 6, 4, 12 },
		color2 = { 90, 40, 200 },
		reflectance = 0.4,
		fx = "void",
	},
	{
		id = "fire",
		name = "Fire Heart",
		material = "CrackedLava",
		material2 = "Basalt",
		color = { 255, 110, 20 },
		color2 = { 40, 12, 6 },
		fx = "fire",
	},
	{
		id = "water",
		name = "Deep Tide",
		material = "Glass",
		material2 = "Foil",
		color = { 30, 140, 220 },
		color2 = { 180, 235, 255 },
		reflectance = 0.45,
		fx = "water",
	},
	{
		id = "light",
		name = "Radiance",
		material = "Foil",
		material2 = "Glass",
		color = { 255, 248, 225 },
		color2 = { 255, 215, 120 },
		reflectance = 0.5,
		fx = "light",
	},
	{
		id = "storm",
		name = "Thunderhead",
		material = "Slate",
		material2 = "Glass",
		color = { 40, 44, 66 },
		color2 = { 150, 170, 255 },
		fx = "storm",
	},
}
for i, e in ELEMENTS do
	local camo: any = table.clone(e)
	camo.mastery = e.id
	camo.element = i
	camo.index = #CamoConfig.CAMOS + 1
	table.insert(CamoConfig.CAMOS, camo)
	table.insert(CamoConfig.ELEMENTS, camo.index)
end
do -- D-140: last on purpose, so "wear the best" always picks it
	local camo: any = {
		name = "Satan's Blood",
		mastery = "satan",
		material = "Glass",
		material2 = "CrackedLava",
		color = { 60, 0, 2 },
		color2 = { 16, 2, 4 },
		reflectance = 0.3,
		fx = "satan",
		index = #CamoConfig.CAMOS + 1,
	}
	table.insert(CamoConfig.CAMOS, camo)
	CamoConfig.SATAN = camo.index
end

local Logic = {}

-- The base weapon id for counting (a forged twin counts for its base gun).
function Logic.baseId(weaponId: string): string
	local s = CamoConfig.FORGED_SUFFIX
	if #weaponId > #s and string.sub(weaponId, -#s) == s then
		return string.sub(weaponId, 1, #weaponId - #s)
	end
	return weaponId
end

local function n(stats: Stats, key: string): number
	return stats[key] or 0
end

-- Is camo `index` unlocked with these stats?
function Logic.unlocked(stats: Stats, index: number): boolean
	local camo = CamoConfig.CAMOS[index]
	if camo == nil then
		return false
	end
	if camo.track then
		return n(stats, camo.track) >= (camo.need :: number)
	end
	if index == CamoConfig.SILVER then
		for i = 1, CamoConfig.BASE_COUNT do
			if not Logic.unlocked(stats, i) then
				return false
			end
		end
		return true
	elseif index == CamoConfig.GOLD then
		return Logic.unlocked(stats, CamoConfig.SILVER) and n(stats, "g") >= CamoConfig.GOLD_NEED
	elseif index == CamoConfig.ULTRA then
		return Logic.unlocked(stats, CamoConfig.GOLD) and n(stats, "u") >= CamoConfig.ULTRA_NEED
	elseif index == CamoConfig.DEVIL then
		return Logic.unlocked(stats, CamoConfig.ULTRA) and n(stats, "d") >= CamoConfig.DEVIL_NEED
	elseif index == CamoConfig.GOAT then
		return n(stats, "G") >= 1
	elseif index == CamoConfig.SATAN then
		return n(stats, "B") >= 1
	elseif camo.element then
		local before = if camo.element == 1 then CamoConfig.DEVIL else CamoConfig.ELEMENTS[camo.element - 1]
		return Logic.unlocked(stats, before) and n(stats, "d") >= CamoConfig.ELEMENT_NEED[camo.element]
	end
	return false
end

-- Progress toward camo `index`: (have, need, text). Mastery counters show 0 until the camo before is unlocked.
function Logic.progress(stats: Stats, index: number): (number, number, string)
	local camo = CamoConfig.CAMOS[index]
	if camo == nil then
		return 0, 1, ""
	end
	if camo.track then
		local track = TRACKS[(camo :: any).trackIndex]
		local need = camo.need :: number
		return math.min(n(stats, camo.track), need), need, string.format("%s: %d", track.text, need)
	end
	if index == CamoConfig.SILVER then
		local have = 0
		for i = 1, CamoConfig.BASE_COUNT do
			if Logic.unlocked(stats, i) then
				have += 1
			end
		end
		return have, CamoConfig.BASE_COUNT, string.format("Unlock all %d base camos", CamoConfig.BASE_COUNT)
	end
	if index == CamoConfig.GOAT then
		return math.min(n(stats, "G"), 1), 1, CamoConfig.GOAT_TEXT
	end
	if index == CamoConfig.SATAN then
		return math.min(n(stats, "B"), 1), 1, CamoConfig.SATAN_TEXT
	end
	if camo.element then
		local e = camo.element :: number
		local need = CamoConfig.ELEMENT_NEED[e]
		local before = if e == 1 then CamoConfig.DEVIL else CamoConfig.ELEMENTS[e - 1]
		local have = if Logic.unlocked(stats, before) then math.min(n(stats, "d"), need) else 0
		local prev = CamoConfig.CAMOS[before].name
		return have, need, string.format("%d kills after Ultra, with %s unlocked", need, prev)
	end
	local key, need, text, before
	if index == CamoConfig.GOLD then
		key, need, before = "g", CamoConfig.GOLD_NEED, CamoConfig.SILVER
		text = string.format("%d headshot kills after Silver", need)
	elseif index == CamoConfig.ULTRA then
		key, need, before = "u", CamoConfig.ULTRA_NEED, CamoConfig.GOLD
		text = string.format("%d multi-kills after Gold", need)
	else
		key, need, before = "d", CamoConfig.DEVIL_NEED, CamoConfig.ULTRA
		text = string.format("%d kills after Ultra", need)
	end
	local have = if Logic.unlocked(stats, before) then math.min(n(stats, key), need) else 0
	return have, need, text
end

-- The best unlocked camo (highest index; 0 = none).
function Logic.best(stats: Stats): number
	for i = #CamoConfig.CAMOS, 1, -1 do
		if Logic.unlocked(stats, i) then
			return i
		end
	end
	return 0
end

-- The camo worn: the player's pick when it is unlocked, else the best one (0 = none). eq = -1 means "no camo".
-- `owner` (D-111): the owner has every camo, so their pick is worn even when the stats have not unlocked it
-- (2026-12-07 fix: the gunsmith showed GOAT, the owner's best, as worn whatever they equipped).
function Logic.worn(stats: Stats, owner: boolean?): number
	local eq = n(stats, "eq")
	if eq == -1 then
		return 0
	end
	if eq > 0 and eq <= #CamoConfig.CAMOS and (owner or Logic.unlocked(stats, eq)) then
		return eq
	end
	return Logic.best(stats)
end

-- The account may wear the GOAT camo: the Soul Seals mission finished and the top rank, or the owner (D-111).
function Logic.goatEarned(soulSeals: any, rank: any, owner: boolean): boolean
	if owner then
		return true
	end
	return type(soulSeals) == "number" and soulSeals >= 1 and type(rank) == "number" and rank >= CamoConfig.GOAT_RANK
end

-- D-140: Satan's Blood is for accounts that finished the last story chapter (Life_Story4), and the owner.
function Logic.satanEarned(story4: any, owner: boolean): boolean
	return owner or (type(story4) == "number" and story4 >= 1)
end

export type Kill = { head: boolean, special: boolean, multi: boolean, distance: number }

-- Counts one kill with the gun. Returns the camo indices this kill unlocked (in order).
function Logic.record(stats: Stats, kill: Kill): { number }
	local before: { [number]: boolean } = {}
	for i = 1, #CamoConfig.CAMOS do
		before[i] = Logic.unlocked(stats, i)
	end
	-- mastery counters run only once the camo before is unlocked (checked before this kill counts)
	local silver = before[CamoConfig.SILVER]
	local gold = before[CamoConfig.GOLD]
	local ultra = before[CamoConfig.ULTRA]
	stats.k = n(stats, "k") + 1
	if kill.head then
		stats.h = n(stats, "h") + 1
	end
	if kill.special then
		stats.s = n(stats, "s") + 1
	end
	if kill.multi then
		stats.m = n(stats, "m") + 1
	end
	if kill.distance <= CamoConfig.CLOSE then
		stats.c = n(stats, "c") + 1
	elseif kill.distance >= CamoConfig.LONG then
		stats.l = n(stats, "l") + 1
	end
	if silver and kill.head then
		stats.g = n(stats, "g") + 1
	end
	if gold and kill.multi then
		stats.u = n(stats, "u") + 1
	end
	if ultra then
		stats.d = n(stats, "d") + 1
	end
	local new = {}
	for i = 1, #CamoConfig.CAMOS do
		if not before[i] and Logic.unlocked(stats, i) then
			table.insert(new, i)
		end
	end
	return new
end

-- Multi-kill chain for one player + gun: state { last, count }. Returns true on the kill that makes it a multi-kill
-- (the MULTI_COUNT-th chained kill; the chain must then break before it can count again).
function Logic.chain(state: { last: number, count: number }, now: number): boolean
	if now - state.last <= CamoConfig.MULTI_GAP then
		state.count += 1
	else
		state.count = 1
	end
	state.last = now
	return state.count == CamoConfig.MULTI_COUNT
end

local function cleanNumber(v: any): number?
	if type(v) == "number" and v == v and v >= -1 and v < 1e9 then
		return math.floor(v)
	end
	return nil
end

-- A saved table -> clean { [weaponId] = Stats }. Reads the old D-100 save (a number per gun = kills).
function Logic.sanitize(raw: any): { [string]: Stats }
	local out = {}
	if type(raw) ~= "table" then
		return out
	end
	for id, v in raw do
		if type(id) == "string" and #id <= 64 then
			local stats: Stats = {}
			if type(v) == "number" then
				local k = cleanNumber(v)
				if k and k >= 0 then
					stats.k = k
					out[id] = stats
				end
			elseif type(v) == "table" then
				for _, key in CamoConfig.STAT_KEYS do
					local c = cleanNumber(v[key])
					if c and c >= 0 then
						stats[key] = c
					end
				end
				local eq = cleanNumber(v.eq)
				if eq and eq <= #CamoConfig.CAMOS then
					stats.eq = eq
				end
				out[id] = stats
			end
		end
	end
	return out
end

CamoConfig.logic = table.freeze(Logic)
return CamoConfig
