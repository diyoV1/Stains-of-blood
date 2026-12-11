--!strict
-- ZombieLookConfig (owner request 2026-12-04: "style more than 3 or 4 zombies so they don't look the same"): skin tones,
-- outfits and colour palettes for the per-spawn zombie look, plus the pure picker. Server-side NPCService applies the
-- pick (colours + small welded gear parts), so every client sees the same zombie. Original in-house designs, no assets.
-- Every value [ROBLOX] HYPOTHESIS art direction. Pure Luau, no Roblox Instances: unit-tested.

export type RGB = { number }
export type Gear = "hardhat" | "helmet" | "cap" | "hood" | "gasmask" | "bandage" | "vest" | "coat"
export type Outfit = {
	id: string,
	weight: number,
	shirts: { RGB }, -- one is picked
	pants: { RGB },
	sleeves: boolean, -- arms take the shirt colour (long sleeves) instead of skin
	gear: { Gear },
}
export type Look = {
	outfit: string,
	skin: RGB,
	shirt: RGB,
	pants: RGB,
	sleeves: boolean,
	gear: { Gear },
	gearColor: RGB,
}

local ZombieLookConfig = {}

ZombieLookConfig.SKINS = {
	{ 104, 118, 86 }, -- sick green
	{ 128, 124, 96 }, -- jaundiced
	{ 112, 104, 114 }, -- bruised grey-purple
	{ 140, 136, 128 }, -- ashen
	{ 84, 98, 70 }, -- rotten green
	{ 70, 60, 54 }, -- charred
} :: { RGB }

ZombieLookConfig.OUTFITS = {
	{
		id = "civilian",
		weight = 4,
		shirts = { { 70, 60, 55 }, { 52, 62, 82 }, { 96, 40, 38 }, { 60, 70, 52 } },
		pants = { { 45, 45, 60 }, { 58, 50, 42 }, { 34, 34, 36 } },
		sleeves = false,
		gear = {},
	},
	{
		id = "worker",
		weight = 3,
		shirts = { { 170, 92, 30 }, { 60, 80, 110 } },
		pants = { { 50, 58, 72 } },
		sleeves = true,
		gear = { "hardhat", "vest" },
	},
	{
		id = "soldier",
		weight = 2,
		shirts = { { 72, 78, 56 }, { 86, 82, 64 } },
		pants = { { 62, 66, 50 } },
		sleeves = true,
		gear = { "helmet", "vest" },
	},
	{
		id = "scientist",
		weight = 2,
		shirts = { { 200, 198, 190 } },
		pants = { { 40, 40, 46 } },
		sleeves = true,
		gear = { "coat" },
	},
	{
		id = "prisoner",
		weight = 2,
		shirts = { { 190, 92, 36 } },
		pants = { { 190, 92, 36 } },
		sleeves = false,
		gear = {},
	},
	{
		id = "cultist",
		weight = 2,
		shirts = { { 30, 22, 22 }, { 60, 12, 12 } },
		pants = { { 26, 22, 22 } },
		sleeves = true,
		gear = { "hood" },
	},
	{
		id = "masked",
		weight = 2,
		shirts = { { 58, 64, 58 } },
		pants = { { 40, 44, 40 } },
		sleeves = true,
		gear = { "gasmask" },
	},
	{
		id = "bandaged",
		weight = 2,
		shirts = { { 150, 140, 120 }, { 80, 70, 60 } },
		pants = { { 70, 62, 52 } },
		sleeves = false,
		gear = { "bandage" },
	},
	{
		id = "capped",
		weight = 2,
		shirts = { { 40, 60, 90 }, { 110, 30, 30 }, { 50, 50, 50 } },
		pants = { { 42, 46, 62 } },
		sleeves = false,
		gear = { "cap" },
	},
} :: { Outfit }

-- gear colour per gear kind (first gear of the outfit decides)
ZombieLookConfig.GEAR_COLORS = {
	hardhat = { { 210, 170, 30 }, { 220, 220, 215 }, { 200, 90, 30 } },
	helmet = { { 66, 72, 50 } },
	cap = { { 40, 60, 90 }, { 110, 30, 30 }, { 30, 30, 30 } },
	hood = { { 24, 18, 18 }, { 52, 10, 10 } },
	gasmask = { { 32, 34, 32 } },
	bandage = { { 196, 186, 160 } },
	vest = { { 210, 120, 30 } },
	coat = { { 205, 203, 196 } },
} :: { [string]: { RGB } }

-- Tiny deterministic generator (LCG), so the pick is pure and identical in Roblox and in Lune tests.
type Rng = { next: () -> number }
local function newRng(seed: number): Rng
	local state = math.floor(math.abs(seed)) % 2147483647 + 1
	return {
		next = function(): number
			state = (state * 48271) % 2147483647
			return state / 2147483647
		end,
	}
end

local function pickFrom<T>(rng: Rng, list: { T }): T
	return list[math.min(#list, math.floor(rng.next() * #list) + 1)]
end

-- Deterministic look for a zombie id (same id -> same look on every call).
function ZombieLookConfig.pick(seed: number): Look
	local rng = newRng(seed * 104729 + 17)
	local total = 0
	for _, o in ZombieLookConfig.OUTFITS do
		total += o.weight
	end
	local roll = rng.next() * total
	local outfit = ZombieLookConfig.OUTFITS[#ZombieLookConfig.OUTFITS]
	for _, o in ZombieLookConfig.OUTFITS do
		roll -= o.weight
		if roll <= 0 then
			outfit = o
			break
		end
	end
	local gearColor: RGB = { 40, 40, 40 }
	if #outfit.gear > 0 then
		local colors = ZombieLookConfig.GEAR_COLORS[outfit.gear[1]]
		if colors then
			gearColor = pickFrom(rng, colors)
		end
	end
	return {
		outfit = outfit.id,
		skin = pickFrom(rng, ZombieLookConfig.SKINS),
		shirt = pickFrom(rng, outfit.shirts),
		pants = pickFrom(rng, outfit.pants),
		sleeves = outfit.sleeves,
		gear = outfit.gear,
		gearColor = gearColor,
	}
end

-- D-140: what has been done to the body. Chance per zombie; at most WOUND_MAX of them (cheap: 24 zombies at once).
--   maw a torn open mouth full of teeth · ribs an open chest · deadeye one eye gone · bone a forearm down to the bone
--   gash claw marks · spike something still stuck in it
ZombieLookConfig.WOUNDS = {
	{ id = "maw", chance = 0.45 },
	{ id = "ribs", chance = 0.22 },
	{ id = "deadeye", chance = 0.25 },
	{ id = "bone", chance = 0.3 },
	{ id = "gash", chance = 0.4 },
	{ id = "spike", chance = 0.14 },
} :: { { id: string, chance: number } }
ZombieLookConfig.WOUND_MAX = 3
ZombieLookConfig.RIBS_ASSET = 110871136866169 -- Sketchfab, credited (content/asset-register.md 6k)
-- Grime over the body, our own textures (content/asset-register.md): blood and scab.
ZombieLookConfig.GRIME = { 126946313747896, 140630783824036 }

-- The wounds of a zombie (same id, same wounds). Gear hides some: no open chest under a vest, no mouth behind a mask.
function ZombieLookConfig.wounds(seed: number, gear: { Gear }): { string }
	local rng = newRng(seed * 7919 + 911)
	rng.next()
	local out = {}
	local covered: { [string]: boolean } = {}
	for _, g in gear do
		if g == "vest" then
			covered.ribs, covered.gash = true, true
		elseif g == "gasmask" then
			covered.maw = true
		end
	end
	for _, w in ZombieLookConfig.WOUNDS do
		if rng.next() < w.chance and not covered[w.id] and #out < ZombieLookConfig.WOUND_MAX then
			table.insert(out, w.id)
		end
	end
	return out
end

local function deepFreeze(t: any)
	if type(t) == "table" and not table.isfrozen(t) then
		for _, v in t do
			deepFreeze(v)
		end
		table.freeze(t)
	end
end
deepFreeze(ZombieLookConfig.SKINS)
deepFreeze(ZombieLookConfig.OUTFITS)
deepFreeze(ZombieLookConfig.GEAR_COLORS)
deepFreeze(ZombieLookConfig.WOUNDS)

return ZombieLookConfig
