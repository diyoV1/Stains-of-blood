--!strict
-- LoreConfig (D-125, 2026-12-07, owner big-steps list "lore collectibles: notes / tapes / radios per map, a saved list
-- in the phone"). Every map has a few pieces of lore. LoreService places them on the floor of the map's zones (one per
-- zone, in zone order, so they spread through the map); a prompt reads it. The first find of each piece pays FIRST_XP and
-- is saved in the profile (field "Lore", a bit mask: bit = entry.bit). Found pieces go to the tracker phone's MESSAGES
-- page, and the phone lists every piece already found on this map when the game starts.
-- All text is our own writing. Pure data + rules, no Roblox APIs.

export type Entry = { id: string, map: string, bit: number, kind: string, title: string, text: string }

local LoreConfig = {
	REMOTES_FOLDER = "Lore",
	FIRST_XP = 150,
	PROMPT_DISTANCE = 7,
	KIND_ACTION = { note = "Read note", tape = "Play tape", radio = "Listen" } :: { [string]: string },
	KIND_GLYPH = { note = "✎", tape = "▶", radio = "📻" } :: { [string]: string },
}

-- bit numbers are permanent (saved): never reuse or renumber one; add new pieces with new bits (0..35: the profile keeps
-- numbers below 1e12).
local ENTRIES: { Entry } = {
	-- Hollowmere: a drowned village with a bell that rings by itself
	{
		id = "hm_1",
		map = "Hollowmere",
		bit = 0,
		kind = "note",
		title = "Parish notice",
		text = "By order of the warden: no one rings the bell after dark. If it rings anyway, bar your doors and do not answer anyone who knocks, even if you know the voice.",
	},
	{
		id = "hm_2",
		map = "Hollowmere",
		bit = 1,
		kind = "note",
		title = "Torn diary page",
		text = "Third night. The water in the well has turned the colour of rust and tastes of coins. Mother says it is the old pipes. The dog will not go near it.",
	},
	{
		id = "hm_3",
		map = "Hollowmere",
		bit = 2,
		kind = "tape",
		title = "Field recorder, tape 1",
		text = '"...counted forty of them at the church gate. They do not run until the bell stops. When it stops they all turn at once, like they heard their names."',
	},
	{
		id = "hm_4",
		map = "Hollowmere",
		bit = 3,
		kind = "radio",
		title = "Rescue band",
		text = '"Hollowmere, this is relief convoy two. We cannot cross the causeway, repeat, cannot cross. Hold out. If you get to a radio, we will come for you."',
	},
	{
		id = "hm_5",
		map = "Hollowmere",
		bit = 4,
		kind = "note",
		title = "The abbot's ledger",
		text = "Five seals, five rooms, five offerings. The village paid in grain for a hundred years. This year the abbot asked to be paid in blood, and the council said yes.",
	},
	{
		id = "hm_6",
		map = "Hollowmere",
		bit = 5,
		kind = "tape",
		title = "Field recorder, tape 2",
		text = '"If anyone finds this: they are not dead. They are waiting. The bell is not calling them. It is counting us."',
	},
	-- Zone-7: a sealed research zone around a failed reactor
	{
		id = "z7_1",
		map = "Zone7",
		bit = 10,
		kind = "note",
		title = "Shift report",
		text = "Night shift, sector 7. Readings normal until 02:14, then every counter in the building went to zero at once. Not low. Zero. The supervisor told us to keep working.",
	},
	{
		id = "z7_2",
		map = "Zone7",
		bit = 11,
		kind = "radio",
		title = "Evacuation loop",
		text = '"This is an automated message. Zone 7 is closed. Do not return for personal items. Do not open the doors for people who were left behind. They are not who they were."',
	},
	{
		id = "z7_3",
		map = "Zone7",
		bit = 12,
		kind = "tape",
		title = "Lab interview 4",
		text = '"Subject keeps asking what day it is. Heart rate zero for six hours. Still asking. When we told him, he laughed and said: then you are late."',
	},
	{
		id = "z7_4",
		map = "Zone7",
		bit = 13,
		kind = "note",
		title = "Locker door scrawl",
		text = "Don't trust the green light on the lift. It stays green while they are inside. Took me two friends to learn that.",
	},
	{
		id = "z7_5",
		map = "Zone7",
		bit = 14,
		kind = "note",
		title = "Memo from the director",
		text = "The containment failed because it worked. We kept the reaction in. We did not think about what the reaction was keeping out.",
	},
	{
		id = "z7_6",
		map = "Zone7",
		bit = 15,
		kind = "radio",
		title = "Unknown frequency",
		text = '"...seven, seven, seven. Bring the light down. Bring the light down. Bring the light..."',
	},
	-- Ashfall Depot (D-128): the rail depot where the Heart is put back together
	{
		id = "af_1",
		map = "Ashfall",
		bit = 24,
		kind = "note",
		title = "Freight manifest",
		text = "Car 12: one stone box, sealed, from Hollowmere. Car 13: one lead flask, sealed, from Zone 7. Consignee: The Collector. Handle with gloves. Do not listen to the cargo.",
	},
	{
		id = "af_2",
		map = "Ashfall",
		bit = 25,
		kind = "radio",
		title = "Dispatcher's last call",
		text = '"Ashfall dispatch to all trains. Do not stop at the depot. Repeat, do not stop. The furnace has been lit for nine days and nobody has fed it."',
	},
	{
		id = "af_3",
		map = "Ashfall",
		bit = 26,
		kind = "tape",
		title = "The Collector, tape 1",
		text = '"Everyone who found a piece of it tried to keep it. The Abbot. The doctor. They wanted it to beat for them. I only want it whole."',
	},
	{
		id = "af_4",
		map = "Ashfall",
		bit = 27,
		kind = "note",
		title = "Foundry worker's letter",
		text = "Mary, we burn what the towns send us and we don't ask. But tonight the furnace knocked back. Three times, like a heart. I'm coming home.",
	},
	{
		id = "af_5",
		map = "Ashfall",
		bit = 28,
		kind = "note",
		title = "Signal box log",
		text = "18:02 last train in. 18:04 the dead got off. 18:05 they lined up at the foundry door like they had tickets.",
	},
	{
		id = "af_6",
		map = "Ashfall",
		bit = 29,
		kind = "tape",
		title = "The Collector, tape 2",
		text = '"The Heart does not belong to whoever holds it. It belongs to whoever it keeps alive. Remember that when it offers."',
	},
	-- Test Arena: the training yard
	{
		id = "ta_1",
		map = "TestArena",
		bit = 20,
		kind = "note",
		title = "Range rules",
		text = "1. Aim at the head. 2. Board the windows between waves. 3. Never stand in a corner. 4. If rule 3 failed, see rule 1.",
	},
	{
		id = "ta_2",
		map = "TestArena",
		bit = 21,
		kind = "tape",
		title = "Instructor's tape",
		text = '"The ones you train on here are slow. The ones out there are not. Learn to move while you shoot, or learn to be one of them."',
	},
	{
		id = "ta_3",
		map = "TestArena",
		bit = 22,
		kind = "note",
		title = "Supply list",
		text = "Boards: plenty. Ammo: plenty. Recruits: running low. Please send more recruits.",
	},
}

local byId: { [string]: Entry } = {}
local usedBits: { [number]: boolean } = {}
for _, e in ENTRIES do
	assert(byId[e.id] == nil, "duplicate lore id " .. e.id)
	assert(not usedBits[e.bit] and e.bit >= 0 and e.bit < 36, "bad lore bit " .. e.id)
	byId[e.id] = e
	usedBits[e.bit] = true
end

local Logic = {}

function Logic.get(id: any): Entry?
	return if type(id) == "string" then byId[id] else nil
end

function Logic.ofMap(map: any): { Entry }
	local out = {}
	for _, e in ENTRIES do
		if e.map == map then
			table.insert(out, e)
		end
	end
	return out
end

-- bit masks up to 2^36 stay exact in a double; no bit32 (it is 32-bit only)
function Logic.has(mask: number, bit: number): boolean
	return math.floor(mask / 2 ^ bit) % 2 == 1
end

function Logic.with(mask: number, bit: number): number
	return if Logic.has(mask, bit) then mask else mask + 2 ^ bit
end

-- how many of the map's pieces the mask has
function Logic.count(mask: number, map: string): (number, number)
	local list = Logic.ofMap(map)
	local n = 0
	for _, e in list do
		if Logic.has(mask, e.bit) then
			n += 1
		end
	end
	return n, #list
end

return {
	config = table.freeze(LoreConfig),
	logic = table.freeze(Logic),
	ENTRIES = ENTRIES,
}
