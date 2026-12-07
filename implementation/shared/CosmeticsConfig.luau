--!strict
-- CosmeticsConfig (D-118, owner 2026-12-07): the LOCKER items — kill auras, katana blade skins, titles, kill FX and
-- emblems — and the rules to own and wear them. Our own design and names ([HYPOTHESIS] design, [ROBLOX] tech); the
-- looks are inspired by anime "energy / pressure" moods but copy no named weapon or character (IP rule, S99).
-- Cosmetics NEVER change stats. Item ids are saved: never rename or reuse one, only add.
-- How an item is owned (one of):
--   free                      everyone has it
--   need = {fact, atLeast}    earned from saved numbers (facts below; same idea as BannerConfig)
--   sigils = n                bought with Blood Sigils (earned in play, never sold for Robux); COMMON..EPIC only
--   robux = n, pass = key     MYTHIC only: a Roblox pass (PASS_IDS[key]; 0 = not created yet). Ownership is checked
--                             live and never saved (research/roblox/cosmetics-monetization.md, S97)
-- LEGENDARY items are earn-only (owner rule 2026-12-07). Pure data + rules (Lune: Cosmetics.spec).

export type Rarity = "COMMON" | "RARE" | "EPIC" | "LEGENDARY" | "MYTHIC"
export type Kind = "aura" | "blade" | "title" | "killfx" | "emblem"
export type Need = { fact: string, atLeast: number }
export type Item = {
	id: string,
	kind: Kind,
	name: string,
	rarity: Rarity,
	blurb: string,
	theme: string?, -- blade + aura with the same theme = trail takes the aura colour (looks only)
	colors: { { number } }?, -- main / second / glow (RGB) for auras, trails, kill FX
	free: boolean?,
	need: Need?,
	hint: string?,
	sigils: number?,
	robux: number?,
	pass: string?,
	glyph: string?, -- emblems: one character Gotham draws
}

local ITEMS: { Item } = {
	-- AURAS ------------------------------------------------------------------------------------------------------
	{
		id = "aura_ember",
		kind = "aura",
		name = "Ember Haze",
		rarity = "COMMON",
		blurb = "Soft orange sparks drift up from your feet.",
		theme = "fire",
		colors = { { 255, 140, 40 }, { 120, 30, 10 }, { 255, 170, 80 } },
		free = true,
	},
	{
		id = "aura_voidcoil",
		kind = "aura",
		name = "Void Coil",
		rarity = "RARE",
		blurb = "A black smoke spiral with a violet core.",
		theme = "void",
		colors = { { 20, 8, 30 }, { 140, 60, 255 }, { 170, 90, 255 } },
		need = { fact = "Rank", atLeast = 15 },
		hint = "Reach rank 15",
	},
	{
		id = "aura_crimson",
		kind = "aura",
		name = "Crimson Tide",
		rarity = "EPIC",
		blurb = "Black-red flames and a red ring on the ground.",
		theme = "blood",
		colors = { { 25, 4, 6 }, { 200, 20, 20 }, { 255, 40, 30 } },
		need = { fact = "Kills", atLeast = 1000 },
		hint = "1 000 kills",
	},
	{
		id = "aura_storm",
		kind = "aura",
		name = "Storm Mantle",
		rarity = "EPIC",
		blurb = "White-blue arcs crackle around you.",
		theme = "storm",
		colors = { { 200, 230, 255 }, { 60, 120, 255 }, { 150, 200, 255 } },
		need = { fact = "Story1", atLeast = 1 },
		hint = "Finish Story chapter 1",
	},
	{
		id = "aura_dusk",
		kind = "aura",
		name = "Dusk Veil",
		rarity = "RARE",
		blurb = "Grey ash falls slowly around you.",
		theme = "ash",
		colors = { { 90, 85, 85 }, { 30, 28, 28 }, { 180, 170, 160 } },
		sigils = 600,
	},
	{
		id = "aura_abyss",
		kind = "aura",
		name = "Abyss Halo",
		rarity = "LEGENDARY",
		blurb = "Black flames with a violet core and floating ash. Earned, never bought.",
		theme = "void",
		colors = { { 10, 4, 16 }, { 120, 40, 230 }, { 200, 120, 255 } },
		need = { fact = "Kills", atLeast = 2000 },
		hint = "2 000 kills",
	},
	{
		id = "aura_bloodmoon",
		kind = "aura",
		name = "Bloodmoon Pressure",
		rarity = "MYTHIC",
		blurb = "A dark red pressure wave rolls off you; ash falls like rain.",
		theme = "blood",
		colors = { { 40, 0, 4 }, { 230, 20, 30 }, { 255, 60, 60 } },
		robux = 800,
		pass = "aura_bloodmoon",
	},
	{
		id = "aura_sovereign",
		kind = "aura",
		name = "Hollow Sovereign",
		rarity = "MYTHIC",
		blurb = "A black-white aura with a gold rim. The air bends around you.",
		theme = "sovereign",
		colors = { { 10, 10, 10 }, { 240, 240, 240 }, { 255, 210, 90 } },
		robux = 1000,
		pass = "aura_sovereign",
	},
	-- BLADES (katana skins: model + trail + hit spark + kill burst + idle + sound) -----------------------------------
	{
		id = "blade_gravesteel",
		kind = "blade",
		name = "Grave Steel",
		rarity = "COMMON",
		blurb = "Plain dark steel. A grey trail.",
		theme = "steel",
		colors = { { 120, 120, 125 }, { 60, 60, 65 }, { 200, 200, 210 } },
		free = true,
	},
	{
		id = "blade_ashenfang",
		kind = "blade",
		name = "Ashen Fang",
		rarity = "RARE",
		blurb = "A burned bone-white blade. Ash trail, ember sparks.",
		theme = "ash",
		colors = { { 230, 220, 200 }, { 90, 80, 75 }, { 255, 150, 60 } },
		need = { fact = "KatanaKills", atLeast = 300 },
		hint = "300 kills with the Nightcleaver",
	},
	{
		id = "blade_devilstithe",
		kind = "blade",
		name = "Devil's Tithe",
		rarity = "EPIC",
		blurb = "A red-hot jagged blade. Fire trail, ember blast on every kill.",
		theme = "fire",
		colors = { { 255, 70, 20 }, { 60, 5, 5 }, { 255, 180, 60 } },
		need = { fact = "KatanaDevil", atLeast = 1 },
		hint = "Devil camo on the Nightcleaver",
	},
	{
		id = "blade_triad",
		kind = "blade",
		name = "Triad Oath",
		rarity = "LEGENDARY",
		blurb = "Three blades: two more float behind your back. Purple cuts hang in the air.",
		theme = "void",
		colors = { { 20, 10, 30 }, { 150, 70, 255 }, { 220, 160, 255 } },
		need = { fact = "KatanaKills", atLeast = 1500 },
		hint = "1 500 kills with the Nightcleaver",
	},
	{
		id = "blade_soulreaver",
		kind = "blade",
		name = "Soul Reaver",
		rarity = "MYTHIC",
		blurb = "A white spirit blade. Glowing blue cuts hang in the air; kills burst into wisps.",
		theme = "spirit",
		colors = { { 235, 245, 255 }, { 60, 140, 255 }, { 120, 200, 255 } },
		robux = 400,
		pass = "blade_soulreaver",
	},
	{
		id = "blade_grimcleaver",
		kind = "blade",
		name = "Grim Cleaver",
		rarity = "MYTHIC",
		blurb = "A huge black cleaver-blade with a red edge. Red pressure crackles off it.",
		theme = "blood",
		colors = { { 15, 10, 10 }, { 220, 20, 25 }, { 255, 60, 50 } },
		robux = 600,
		pass = "blade_grimcleaver",
	},
	-- TITLES -----------------------------------------------------------------------------------------------------
	{
		id = "title_survivor",
		kind = "title",
		name = "Survivor",
		rarity = "COMMON",
		blurb = "Everyone starts here.",
		free = true,
	},
	{
		id = "title_gravewalker",
		kind = "title",
		name = "Gravewalker",
		rarity = "RARE",
		blurb = "Walked out of round 20.",
		need = { fact = "HighestRound", atLeast = 20 },
		hint = "Reach round 20",
	},
	{
		id = "title_bellringer",
		kind = "title",
		name = "Bell-Ringer",
		rarity = "EPIC",
		blurb = "Heard the Hollow Bell to the end.",
		need = { fact = "Story1", atLeast = 1 },
		hint = "Finish Story chapter 1",
	},
	{
		id = "title_sealbreaker",
		kind = "title",
		name = "Seal-Breaker",
		rarity = "LEGENDARY",
		blurb = "Broke every Soul Seal.",
		need = { fact = "SoulSeals", atLeast = 1 },
		hint = "Finish the Soul Seals mission",
	},
	{
		id = "title_headsman",
		kind = "title",
		name = "Headsman",
		rarity = "EPIC",
		blurb = "1 000 heads, no more, no less.",
		need = { fact = "Headshots", atLeast = 1000 },
		hint = "1 000 headshots",
	},
	{
		id = "title_medic",
		kind = "title",
		name = "Field Medic",
		rarity = "RARE",
		blurb = "Picked up 50 friends.",
		need = { fact = "Revives", atLeast = 50 },
		hint = "50 revives",
	},
	{
		id = "title_nightowl",
		kind = "title",
		name = "Night Owl",
		rarity = "RARE",
		blurb = "Bought with sigils.",
		sigils = 300,
	},
	-- KILL FX (what a zombie does when you kill it) --------------------------------------------------------------
	{
		id = "kfx_none",
		kind = "killfx",
		name = "Plain",
		rarity = "COMMON",
		blurb = "They just drop.",
		free = true,
	},
	{
		id = "kfx_ash",
		kind = "killfx",
		name = "Ash Crumble",
		rarity = "RARE",
		blurb = "The body crumbles into grey ash.",
		colors = { { 120, 115, 110 }, { 40, 38, 36 }, { 200, 190, 180 } },
		sigils = 400,
	},
	{
		id = "kfx_bloodmist",
		kind = "killfx",
		name = "Blood Mist",
		rarity = "RARE",
		blurb = "A red mist bursts out.",
		colors = { { 170, 10, 10 }, { 60, 0, 0 }, { 255, 40, 40 } },
		need = { fact = "Kills", atLeast = 250 },
		hint = "250 kills",
	},
	{
		id = "kfx_voiddissolve",
		kind = "killfx",
		name = "Void Dissolve",
		rarity = "EPIC",
		blurb = "They fade into purple sparks.",
		colors = { { 120, 40, 230 }, { 20, 6, 40 }, { 200, 130, 255 } },
		sigils = 1200,
	},
	{
		id = "kfx_embers",
		kind = "killfx",
		name = "Ember Burst",
		rarity = "EPIC",
		blurb = "They burst into embers.",
		colors = { { 255, 120, 30 }, { 90, 20, 5 }, { 255, 200, 90 } },
		need = { fact = "DevilGuns", atLeast = 1 },
		hint = "Devil camo on any gun",
	},
	-- EMBLEMS (next to your name) ---------------------------------------------------------------------------------
	{
		id = "emb_skull",
		kind = "emblem",
		name = "Skull",
		rarity = "COMMON",
		blurb = "A plain skull.",
		glyph = "☠",
		free = true,
	},
	{
		id = "emb_star",
		kind = "emblem",
		name = "Star",
		rarity = "RARE",
		blurb = "For the regulars.",
		glyph = "★",
		need = { fact = "Games", atLeast = 25 },
		hint = "Play 25 games",
	},
	{
		id = "emb_cross",
		kind = "emblem",
		name = "Grave Cross",
		rarity = "RARE",
		blurb = "Bought with sigils.",
		glyph = "✝",
		sigils = 250,
	},
	{
		id = "emb_crown",
		kind = "emblem",
		name = "Crown",
		rarity = "LEGENDARY",
		blurb = "Top rank.",
		glyph = "♛",
		need = { fact = "Rank", atLeast = 60 },
		hint = "Reach rank 60",
	},
}

local KINDS: { Kind } = { "aura", "blade", "title", "killfx", "emblem" }

local CosmeticsConfig = {
	ITEMS = ITEMS,
	KINDS = KINDS,
	RARITIES = { "COMMON", "RARE", "EPIC", "LEGENDARY", "MYTHIC" } :: { Rarity },
	RARITY_COLOR = {
		COMMON = { 170, 165, 160 },
		RARE = { 70, 140, 255 },
		EPIC = { 170, 70, 255 },
		LEGENDARY = { 255, 170, 40 },
		MYTHIC = { 230, 30, 50 },
	} :: { [string]: { number } },
	-- Pass ids for the MYTHIC items (0 = not created yet: the LOCKER shows SOON and no prompt).
	PASS_IDS = { aura_bloodmoon = 0, aura_sovereign = 0, blade_soulreaver = 0, blade_grimcleaver = 0 } :: {
		[string]: number,
	},
	KATANA_ID = "nightcleaver",
	-- D-119: MAIN GUN (show-off on HOME / PROFILE / lineup; Versus primary when DeathmatchConfig allows it)
	MAIN_GUN_ATTRIBUTE = "MainGun",
	MAIN_GUN_DEFAULT = "bastion_ar",
	-- Blood Sigils earned in play (CosmeticsService); never sold for Robux.
	SIGILS = { PER_ROUND = 2, PER_BOSS = 25, PER_RANK_UP = 50, PER_VICTORY = 150, PER_DAILY = 30 },
	ATTRIBUTE_PREFIX = "Cos_", -- equipped item per kind: Player attributes Cos_aura, Cos_blade, ...
	SIGIL_ATTRIBUTE = "Sigils",
	REMOTES_FOLDER = "CosmeticsRemotes",
	logic = {} :: any,
}

-------------------------------------------------------------------------------------------------- logic
local Logic = {}
CosmeticsConfig.logic = Logic

local byId: { [string]: Item } = {}
for _, it in ITEMS do
	byId[it.id] = it
end

function Logic.get(id: any): Item?
	return if type(id) == "string" then byId[id] else nil
end

function Logic.ofKind(kind: string): { Item }
	local out = {}
	for _, it in ITEMS do
		if it.kind == kind then
			table.insert(out, it)
		end
	end
	return out
end

-- The default (free) item of a kind.
function Logic.default(kind: string): string?
	for _, it in ITEMS do
		if it.kind == kind and it.free then
			return it.id
		end
	end
	return nil
end

-- Extra facts for cosmetics, added to the banner facts: katana kills and katana Devil camo.
-- `katanaStats` = the camo stats table of the katana (k = kills); `katanaBest` = its best camo index.
function Logic.addFacts(
	facts: { [string]: number },
	katanaStats: any,
	katanaBest: number,
	devilIndex: number,
	soulSeals: any
)
	local k = if type(katanaStats) == "table" then katanaStats.k else nil
	facts.KatanaKills = if type(k) == "number" then k else 0
	facts.KatanaDevil = if devilIndex > 0 and katanaBest >= devilIndex then 1 else 0
	facts.SoulSeals = if type(soulSeals) == "number" then soulSeals else 0
	return facts
end

export type Owned = {
	facts: { [string]: number },
	bought: { [string]: boolean }, -- sigil purchases (saved)
	passes: { [string]: boolean }, -- live pass checks (never saved)
	owner: boolean, -- D-111: the owner has everything
}

function Logic.owns(item: Item, o: Owned): boolean
	if o.owner or item.free then
		return true
	end
	if item.need then
		local v = o.facts[item.need.fact] or 0
		return v >= item.need.atLeast
	end
	if item.sigils then
		return o.bought[item.id] == true
	end
	if item.pass then
		return o.passes[item.pass] == true
	end
	return false
end

function Logic.progress(item: Item, facts: { [string]: number }): (number, number)
	if item.need then
		local v = facts[item.need.fact] or 0
		return math.min(v, item.need.atLeast), item.need.atLeast
	end
	return 0, 1
end

-- Sigil purchase check. Returns ok, reason ("item" | "not_for_sigils" | "owned" | "poor").
function Logic.canBuy(item: Item?, sigils: number, o: Owned): (boolean, string?)
	if item == nil then
		return false, "item"
	end
	if item.sigils == nil then
		return false, "not_for_sigils"
	end
	if Logic.owns(item, o) then
		return false, "owned"
	end
	if sigils < item.sigils then
		return false, "poor"
	end
	return true, nil
end

-- What is actually worn for a kind: the saved pick when it is that kind and owned, else the free default.
function Logic.worn(kind: string, picked: any, o: Owned): string?
	local item = Logic.get(picked)
	if item and item.kind == kind and Logic.owns(item, o) then
		return item.id
	end
	return Logic.default(kind)
end

-- Blade + aura of the same theme: the trail uses the aura's glow colour (looks only). Returns that colour or nil.
function Logic.comboColor(bladeId: any, auraId: any): { number }?
	local b, a = Logic.get(bladeId), Logic.get(auraId)
	if b and a and b.theme ~= nil and b.theme == a.theme and a.colors then
		return (a.colors :: { { number } })[3]
	end
	return nil
end

return CosmeticsConfig
