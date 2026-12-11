--!strict
-- BannerConfig (D-109, owner request 2026-12-06: "a profile with legendary banners and normal banners ... to show the
-- player dominance"). Calling-card style banners, our own design ([HYPOTHESIS] design, [ROBLOX] UI): NORMAL banners
-- are a still gradient + motif; LEGENDARY ones are animated (moving gradient, shine sweep, glowing rim, embers).
-- Motifs use only glyphs the Gotham font draws (checked in Studio 2026-12-06; emoji-style ones showed as tiles,
-- others as empty boxes). Each banner unlocks from the player's saved numbers ("facts": lifetime stats, rank, camo mastery). The equipped
-- banner is saved as Profile.Banner (a banner id) and shown on the PROFILE card, the scoreboards and the PvP
-- "killed by" card. Ids are stable (saved): never renumber, only add. Pure data + rules (Lune: Banner.spec).

export type Need = { fact: string, atLeast: number }
export type Banner = {
	id: number,
	name: string,
	legendary: boolean,
	need: Need?, -- nil = everyone has it
	hint: string, -- how to unlock, shown on locked banners
	colors: { { number } }, -- 2-3 gradient stops (RGB)
	rotation: number, -- gradient angle
	motif: string, -- big faint symbol on the right
	text: { number }, -- name colour (RGB)
	rim: { number }, -- border colour (RGB)
}

-- The numbers a banner can ask for (see Logic.facts).
export type Facts = { [string]: number }

local B: { Banner } = {
	-- NORMAL
	{
		id = 1,
		name = "Ashen",
		legendary = false,
		hint = "Everyone starts with it",
		colors = { { 46, 40, 38 }, { 18, 16, 16 } },
		rotation = 0,
		motif = "†",
		text = { 220, 205, 195 },
		rim = { 90, 80, 76 },
	},
	{
		id = 2,
		name = "Grave Dirt",
		legendary = false,
		need = { fact = "Kills", atLeast = 50 },
		hint = "50 kills",
		colors = { { 74, 52, 34 }, { 28, 20, 14 } },
		rotation = 10,
		motif = "‡",
		text = { 235, 210, 180 },
		rim = { 120, 86, 52 },
	},
	{
		id = 3,
		name = "Bone Field",
		legendary = false,
		need = { fact = "Kills", atLeast = 250 },
		hint = "250 kills",
		colors = { { 200, 190, 170 }, { 70, 64, 56 } },
		rotation = 20,
		motif = "※",
		text = { 30, 26, 22 },
		rim = { 230, 220, 200 },
	},
	{
		id = 4,
		name = "Red Moon",
		legendary = false,
		need = { fact = "Kills", atLeast = 1000 },
		hint = "1,000 kills",
		colors = { { 150, 20, 18 }, { 30, 4, 6 } },
		rotation = 45,
		motif = "●",
		text = { 255, 220, 200 },
		rim = { 200, 40, 30 },
	},
	{
		id = 5,
		name = "Dead Eye",
		legendary = false,
		need = { fact = "Headshots", atLeast = 100 },
		hint = "100 headshots",
		colors = { { 30, 60, 70 }, { 8, 16, 20 } },
		rotation = 0,
		motif = "◎",
		text = { 200, 240, 250 },
		rim = { 60, 140, 160 },
	},
	{
		id = 6,
		name = "Skull Crown",
		legendary = false,
		need = { fact = "Headshots", atLeast = 1000 },
		hint = "1,000 headshots",
		colors = { { 120, 96, 30 }, { 30, 22, 8 } },
		rotation = 30,
		motif = "★",
		text = { 255, 230, 160 },
		rim = { 210, 170, 60 },
	},
	{
		id = 7,
		name = "Lifeline",
		legendary = false,
		need = { fact = "Revives", atLeast = 10 },
		hint = "10 revives",
		colors = { { 30, 90, 50 }, { 8, 26, 14 } },
		rotation = 0,
		motif = "✚",
		text = { 210, 255, 220 },
		rim = { 70, 180, 100 },
	},
	{
		id = 8,
		name = "Still Standing",
		legendary = false,
		need = { fact = "HighestRound", atLeast = 10 },
		hint = "Reach round 10",
		colors = { { 70, 70, 80 }, { 20, 20, 26 } },
		rotation = 90,
		motif = "Ⅹ",
		text = { 230, 230, 240 },
		rim = { 140, 140, 160 },
	},
	{
		id = 9,
		name = "Deep Night",
		legendary = false,
		need = { fact = "HighestRound", atLeast = 20 },
		hint = "Reach round 20",
		colors = { { 20, 24, 70 }, { 4, 4, 16 } },
		rotation = 60,
		motif = "☆",
		text = { 200, 210, 255 },
		rim = { 70, 80, 200 },
	},
	{
		id = 10,
		name = "Regular",
		legendary = false,
		need = { fact = "Games", atLeast = 25 },
		hint = "Play 25 games",
		colors = { { 80, 50, 70 }, { 22, 12, 20 } },
		rotation = 15,
		motif = "♤",
		text = { 240, 210, 230 },
		rim = { 160, 90, 140 },
	},
	{
		id = 11,
		name = "Night Watch",
		legendary = false,
		need = { fact = "Rank", atLeast = 20 },
		hint = "Reach rank 20",
		colors = { { 40, 40, 40 }, { 120, 30, 20 }, { 20, 20, 20 } },
		rotation = 0,
		motif = "×",
		text = { 255, 200, 170 },
		rim = { 180, 60, 40 },
	},
	{
		id = 12,
		name = "Blood Warden",
		legendary = false,
		need = { fact = "Rank", atLeast = 40 },
		hint = "Reach rank 40",
		colors = { { 90, 0, 10 }, { 20, 0, 4 } },
		rotation = 120,
		motif = "♦",
		text = { 255, 190, 190 },
		rim = { 230, 30, 40 },
	},
	{
		id = 13,
		name = "The Hollow Bell",
		legendary = false,
		need = { fact = "Story1", atLeast = 1 },
		hint = "Finish Story chapter 1",
		colors = { { 60, 50, 30 }, { 14, 12, 8 } },
		rotation = 0,
		motif = "Ω",
		text = { 245, 225, 170 },
		rim = { 170, 140, 70 },
	},
	{
		id = 15,
		name = "The Beating Core",
		legendary = false,
		need = { fact = "Story2", atLeast = 1 },
		hint = "Finish Story chapter 2",
		colors = { { 30, 70, 30 }, { 6, 18, 8 } },
		rotation = 90,
		motif = "☢",
		text = { 200, 255, 190 },
		rim = { 110, 255, 90 },
	},
	{
		id = 14,
		name = "Gilded",
		legendary = false,
		need = { fact = "GoldGuns", atLeast = 1 },
		hint = "Gold camo on any gun",
		colors = { { 230, 180, 50 }, { 110, 70, 10 } },
		rotation = 35,
		motif = "◆",
		text = { 50, 30, 0 },
		rim = { 255, 220, 120 },
	},
	-- LEGENDARY (animated)
	{
		id = 101,
		name = "Abbot's Bane",
		legendary = true,
		need = { fact = "Victories", atLeast = 1 },
		hint = "Beat the final boss",
		colors = { { 160, 0, 0 }, { 40, 0, 0 }, { 255, 80, 20 } },
		rotation = 0,
		motif = "⊕",
		text = { 255, 230, 200 },
		rim = { 255, 90, 40 },
	},
	{
		id = 102,
		name = "Galaxy Shard",
		legendary = true,
		need = { fact = "UltraGuns", atLeast = 1 },
		hint = "Ultra camo on any gun",
		colors = { { 40, 12, 90 }, { 110, 60, 255 }, { 10, 4, 30 } },
		rotation = 0,
		motif = "❖",
		text = { 230, 210, 255 },
		rim = { 170, 120, 255 },
	},
	{
		id = 103,
		name = "Devil's Due",
		legendary = true,
		need = { fact = "DevilGuns", atLeast = 1 },
		hint = "Devil camo on any gun",
		colors = { { 70, 0, 0 }, { 255, 40, 20 }, { 14, 4, 6 } },
		rotation = 0,
		motif = "Ψ",
		text = { 255, 200, 180 },
		rim = { 255, 40, 30 },
	},
	{
		id = 104,
		name = "Golden Arsenal",
		legendary = true,
		need = { fact = "GoldGuns", atLeast = 5 },
		hint = "Gold camo on 5 guns",
		colors = { { 255, 210, 90 }, { 150, 100, 10 }, { 255, 240, 180 } },
		rotation = 0,
		motif = "◈",
		text = { 60, 36, 0 },
		rim = { 255, 230, 140 },
	},
	{
		id = 108,
		name = "The Last Heartbeat",
		legendary = true,
		need = { fact = "Story3", atLeast = 1 },
		hint = "Finish story chapter 3",
		colors = { { 255, 120, 40 }, { 140, 10, 14 }, { 20, 4, 4 } },
		rotation = 0,
		motif = "♥",
		text = { 255, 235, 220 },
		rim = { 255, 90, 40 },
	},
	{
		id = 105,
		name = "Ten Thousand Graves",
		legendary = true,
		need = { fact = "Kills", atLeast = 10000 },
		hint = "10,000 kills",
		colors = { { 30, 30, 30 }, { 200, 20, 20 }, { 10, 10, 10 } },
		rotation = 0,
		motif = "⊗",
		text = { 255, 220, 220 },
		rim = { 220, 30, 30 },
	},
	{
		id = 106,
		name = "Endless Night",
		legendary = true,
		need = { fact = "HighestRound", atLeast = 40 },
		hint = "Reach round 40",
		colors = { { 8, 8, 30 }, { 60, 70, 200 }, { 2, 2, 10 } },
		rotation = 0,
		motif = "∞",
		text = { 210, 220, 255 },
		rim = { 120, 140, 255 },
	},
	{
		id = 107,
		name = "Undying",
		legendary = true,
		need = { fact = "Rank", atLeast = 60 },
		hint = "Reach the top rank (60)",
		colors = { { 255, 255, 255 }, { 255, 60, 40 }, { 40, 0, 0 } },
		rotation = 0,
		motif = "☼",
		text = { 255, 245, 235 },
		rim = { 255, 255, 255 },
	},
}

local byId: { [number]: Banner } = {}
for _, b in B do
	assert(byId[b.id] == nil, "duplicate banner id " .. b.id)
	byId[b.id] = b
end

local BannerConfig = {
	DEFAULT = 1,
	ATTRIBUTE = "Banner", -- Player attribute: the equipped banner id (replicated, so everyone sees it)
	REMOTE = "BannerEquip", -- C->S (id: number), ReplicatedStorage
	BANNERS = B,
	-- facts the server / client read from Player attributes: Life_<stat> (ProfileService) and Rank
	STAT_FACTS = {
		"Kills",
		"Headshots",
		"Revives",
		"Games",
		"Victories",
		"HighestRound",
		"Story1",
		"Story2",
		"Story3",
		"Story4",
	},
}

local Logic = {}

function Logic.get(id: number): Banner?
	return byId[id]
end

-- Facts from lifetime stats, rank level and the camo progress table ({ [gun] = camo Stats }). `bestOf` gives the best
-- camo index for one gun's stats (CamoConfig.logic.best); gold/ultra/devil = the mastery indices.
function Logic.facts(
	stats: { [string]: number },
	rank: number,
	camoGuns: { [string]: any },
	bestOf: (any) -> number,
	gold: number,
	ultra: number,
	devil: number
): Facts
	local f: Facts = {}
	for _, k in BannerConfig.STAT_FACTS do
		local v = stats[k]
		f[k] = if type(v) == "number" then v else 0
	end
	f.Rank = rank
	local g, u, d = 0, 0, 0
	for _, s in camoGuns do
		if type(s) == "table" then
			local best = bestOf(s)
			if best >= gold then
				g += 1
			end
			if best >= ultra then
				u += 1
			end
			if best >= devil then
				d += 1
			end
		end
	end
	f.GoldGuns, f.UltraGuns, f.DevilGuns = g, u, d
	return f
end

function Logic.unlocked(banner: Banner, facts: Facts): boolean
	local need = banner.need
	if need == nil then
		return true
	end
	return (facts[need.fact] or 0) >= need.atLeast
end

-- (have, need) toward a banner, capped at need.
function Logic.progress(banner: Banner, facts: Facts): (number, number)
	local need = banner.need
	if need == nil then
		return 1, 1
	end
	return math.min(facts[need.fact] or 0, need.atLeast), need.atLeast
end

-- The banner to show for a saved id: that one when it exists and is unlocked, else the default.
function Logic.shown(id: any, facts: Facts): number
	local b = if type(id) == "number" then byId[id] else nil
	if b and Logic.unlocked(b, facts) then
		return b.id
	end
	return BannerConfig.DEFAULT
end

return {
	config = BannerConfig,
	logic = table.freeze(Logic),
}
