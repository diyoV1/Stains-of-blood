--!strict
-- GumConfig (owner request 2026-12-04: "the bubble gum machine that has perks on it, and UI at the start of the game to
-- configure the perks yourself"). Our own take on a BO3-style gum machine, with ORIGINAL names ("Hexball" machine,
-- original hexball names and effects; no Treyarch branding). Each player picks a PACK of PACK_SIZE hexballs in the
-- main menu (LOADOUT); the machine gives a random one from your pack. Price per buy within a round: 500, 1000, 2000,
-- at most MAX_PER_ROUND buys, reset every round ([COMMUNITY] memory of the BO3 machine pricing, not researched:
-- HYPOTHESIS, UQ to add). Effects apply at once on purchase. Pure data + rules, no Roblox APIs (unit-tested).

export type Kind = "instant" | "rounds" | "until_used"
export type Gum = {
	id: string,
	name: string,
	blurb: string, -- one line for the loadout screen and the toast
	kind: Kind,
	rounds: number, -- for "rounds": how many round starts it lasts (it ends when this many new rounds have begun)
	color: { number },
}

local GUMS: { Gum } = {
	{
		id = "deep_pockets",
		name = "Deep Pockets",
		blurb = "Refills the ammo of every gun you carry.",
		kind = "instant",
		rounds = 0,
		color = { 70, 160, 220 },
	},
	{
		id = "blood_money",
		name = "Blood Money",
		blurb = "Double points for you for 2 rounds.",
		kind = "rounds",
		rounds = 2,
		color = { 230, 190, 40 },
	},
	{
		id = "thick_skin",
		name = "Thick Skin",
		blurb = "+100 max health for 3 rounds.",
		kind = "rounds",
		rounds = 3,
		color = { 200, 40, 40 },
	},
	{
		id = "nimble_fingers",
		name = "Nimble Fingers",
		blurb = "Reload 40 % faster for 3 rounds.",
		kind = "rounds",
		rounds = 3,
		color = { 90, 200, 110 },
	},
	{
		id = "hair_trigger",
		name = "Hair Trigger",
		blurb = "Fire 25 % faster for 3 rounds.",
		kind = "rounds",
		rounds = 3,
		color = { 240, 120, 30 },
	},
	{
		id = "free_sample",
		name = "Free Sample",
		blurb = "A random perk you do not have, free.",
		kind = "instant",
		rounds = 0,
		color = { 160, 90, 220 },
	},
	{
		id = "last_rites",
		name = "Last Rites",
		blurb = "Every zombie on the map drops dead.",
		kind = "instant",
		rounds = 0,
		color = { 40, 40, 40 },
	},
	{
		id = "second_chance",
		name = "Second Chance",
		blurb = "Next time you go down, you get back up by yourself.",
		kind = "until_used",
		rounds = 0,
		color = { 240, 240, 230 },
	},
}

local byId: { [string]: Gum } = {}
for _, g in GUMS do
	byId[g.id] = g
end

local GumConfig = {
	GUMS = GUMS,
	PACK_SIZE = 5,
	MAX_PER_ROUND = 3,
	PRICE_STEPS = { 1, 2, 4 }, -- x the slot's base cost (Config.GUM_COST = 500): 500, 1000, 2000
	DEFAULT_PACK = { "deep_pockets", "blood_money", "thick_skin", "nimble_fingers", "second_chance" },
	-- effect sizes ([ROBLOX] HYPOTHESIS)
	POINT_MULT = 2,
	HEALTH_BONUS = 100,
	RELOAD_MULT = 0.6,
	FIRE_RATE_MULT = 1.25,
	SELF_REVIVE_TIME = 3, -- s on the ground before Second Chance stands you up
	-- remotes / attributes
	REMOTES_FOLDER = "GumRemotes",
	SET_PACK_REMOTE = "SetPack", -- C->S ({ string })
	PACK_ATTRIBUTE = "GumPack", -- Player attribute, comma list (server-validated)
	LAST_ATTRIBUTE = "LastGum", -- Player attribute "<id>|<n>" (n bumps every buy so the toast always fires)
	ACTIVE_ATTRIBUTE = "ActiveGums", -- Player attribute, comma list of active timed / until-used gums
}

function GumConfig.get(id: string): Gum?
	return byId[id]
end

-- Server check of a pack sent by a client: a table of PACK_SIZE distinct known ids. Returns the cleaned pack or nil.
function GumConfig.sanitizePack(value: any): { string }?
	if type(value) ~= "table" then
		return nil
	end
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	local n = 0
	for _, id in value do
		n += 1
		if n > GumConfig.PACK_SIZE or type(id) ~= "string" or byId[id] == nil or seen[id] then
			return nil
		end
		seen[id] = true
		table.insert(out, id)
	end
	if #out ~= GumConfig.PACK_SIZE then
		return nil
	end
	return out
end

-- Price of the next buy this round (nil = sold out for this round). `bought` = buys this round so far.
function GumConfig.price(baseCost: number, bought: number): number?
	local step = GumConfig.PRICE_STEPS[bought + 1]
	if step == nil or bought >= GumConfig.MAX_PER_ROUND then
		return nil
	end
	return baseCost * step
end

-- Random pick from the pack, never the same as `last` when the pack has another choice. `r` in [0, 1).
function GumConfig.pick(pack: { string }, last: string?, r: number): string
	local choices: { string } = {}
	for _, id in pack do
		if id ~= last then
			table.insert(choices, id)
		end
	end
	if #choices == 0 then
		choices = pack
	end
	return choices[math.min(#choices, math.floor(r * #choices) + 1)]
end

local function deepFreeze(t: any)
	if type(t) == "table" and not table.isfrozen(t) then
		for _, v in t do
			deepFreeze(v)
		end
		table.freeze(t)
	end
end
deepFreeze(GumConfig.GUMS)
deepFreeze(GumConfig.PRICE_STEPS)
deepFreeze(GumConfig.DEFAULT_PACK)
table.freeze(byId)

return GumConfig
