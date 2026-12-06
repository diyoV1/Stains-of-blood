--!strict
-- AttachmentConfig (D-110, owner request 2026-12-06: "a gun attachment system"). Weapon kits: in the menu (CAMOS >
-- ATTACHMENTS) each gun gets up to MAX_PER_GUN attachments, one per slot; the gun has them whenever you get it (wall,
-- box, start). Idea from BO3 Zombies' weapon kits ([STOCK] feature, our own list, names and numbers: [HYPOTHESIS]).
-- Each attachment unlocks from kills with that gun (camo progress "k") and changes the gun's numbers through
-- Logic.apply — the server and the client run the same function, so fire rate, mag size and reload stay in step.
-- Pure data + rules, no Roblox APIs (Lune: Attachment.spec).

export type Mods = { [string]: number } -- WeaponDef field -> multiplier (RECOIL = the whole recoil pattern)
export type Attachment = {
	id: string,
	name: string,
	slot: string,
	blurb: string,
	kills: number, -- kills with this gun to unlock
	mods: Mods,
	classes: { string }?, -- only these gun CLASSes (nil = every class that takes attachments)
	notClasses: { string }?,
}

local SLOTS = { "optic", "muzzle", "barrel", "underbarrel", "magazine", "stock" }
local SLOT_NAMES = {
	optic = "OPTIC",
	muzzle = "MUZZLE",
	barrel = "BARREL",
	underbarrel = "UNDERBARREL",
	magazine = "MAGAZINE",
	stock = "STOCK",
}

local LIST: { Attachment } = {
	-- OPTIC
	{
		id = "pinpoint",
		name = "Pinpoint Sight",
		slot = "optic",
		blurb = "Red dot. Tighter aim when aiming down sights.",
		kills = 25,
		mods = { SPREAD_ADS = 0.75 },
	},
	{
		id = "long_glass",
		name = "Long Glass",
		slot = "optic",
		blurb = "Magnified scope: more zoom and a dead-steady aim, slower to raise.",
		kills = 150,
		mods = { ADS_FOV = 0.65, SPREAD_ADS = 0.5, ADS_TIME = 1.25, RECOIL_ADS_MULT = 0.9 },
		classes = { "rifle", "marksman", "lmg", "smg" },
	},
	-- MUZZLE
	{
		id = "hush_can",
		name = "Hush Can",
		slot = "muzzle",
		blurb = "Suppressor: less kick, a little less reach.",
		kills = 50,
		mods = { RECOIL = 0.9, FALLOFF_START = 0.9, FALLOFF_END = 0.9 },
	},
	{
		id = "flash_cage",
		name = "Flash Cage",
		slot = "muzzle",
		blurb = "Compensator: much less vertical kick.",
		kills = 100,
		mods = { RECOIL = 0.75, SPREAD_BLOOM_PER_SHOT = 0.9 },
		notClasses = { "shotgun" },
	},
	{
		id = "choke",
		name = "Tight Choke",
		slot = "muzzle",
		blurb = "Shotgun choke: a tighter pellet spread.",
		kills = 40,
		mods = { PELLET_SPREAD = 0.7, FALLOFF_START = 1.15 },
		classes = { "shotgun" },
	},
	-- BARREL
	{
		id = "long_barrel",
		name = "Long Barrel",
		slot = "barrel",
		blurb = "Full damage much farther out; slower to aim.",
		kills = 75,
		mods = { FALLOFF_START = 1.35, FALLOFF_END = 1.3, MAX_RANGE = 1.1, ADS_TIME = 1.1 },
	},
	{
		id = "rapid_barrel",
		name = "Rapid Barrel",
		slot = "barrel",
		blurb = "Fires faster, spreads a bit more.",
		kills = 200,
		mods = { RPM = 1.15, SPREAD_BLOOM_PER_SHOT = 1.2 },
		notClasses = { "shotgun", "marksman" },
	},
	-- UNDERBARREL
	{
		id = "fore_grip",
		name = "Fore Grip",
		slot = "underbarrel",
		blurb = "Steadier: less recoil and hip spread.",
		kills = 40,
		mods = { RECOIL = 0.8, SPREAD_HIP = 0.9 },
		notClasses = { "pistol" },
	},
	{
		-- 2026-12-06 from research/weapons/attachments.md (BO3 "Quickdraw" idea, our own name and number)
		id = "snap_grip",
		name = "Snap Grip",
		slot = "underbarrel",
		blurb = "Short grip: aims down sights a quarter faster.",
		kills = 80,
		mods = { ADS_TIME = 0.75 },
	},
	{
		id = "laser_dot",
		name = "Laser Dot",
		slot = "underbarrel",
		blurb = "Much better hip fire, even on the move.",
		kills = 120,
		mods = { SPREAD_HIP = 0.65, SPREAD_MOVE = 0.75 },
	},
	-- MAGAZINE
	{
		id = "long_mag",
		name = "Long Mag",
		slot = "magazine",
		blurb = "Half again as many rounds; slower reload.",
		kills = 60,
		mods = { MAG_SIZE = 1.5, RELOAD_TIME = 1.15, RELOAD_EMPTY_TIME = 1.15 },
	},
	{
		id = "quick_mag",
		name = "Quick Mag",
		slot = "magazine",
		blurb = "Reloads a quarter faster.",
		kills = 90,
		mods = { RELOAD_TIME = 0.75, RELOAD_EMPTY_TIME = 0.75 },
	},
	{
		id = "deep_pockets",
		name = "Deep Pockets",
		slot = "magazine",
		blurb = "Carry 40% more spare ammo.",
		kills = 30,
		mods = { RESERVE_MAX = 1.4 },
	},
	{
		-- 2026-12-06 from research/weapons/attachments.md (BO3 "High Caliber" idea, our own name and number)
		id = "heavy_rounds",
		name = "Heavy Rounds",
		slot = "magazine",
		blurb = "Hotter loads: headshots hit a quarter harder.",
		kills = 150,
		mods = { HEADSHOT_MULT = 1.25 },
		classes = { "rifle", "marksman", "pistol" },
	},
	{
		-- 2026-12-07 from research/weapons/attachments.md row 18 (BO3 "FMJ" idea, our own name and number)
		id = "punch_rounds",
		name = "Punch Rounds",
		slot = "magazine",
		blurb = "Bullets punch through a zombie into the one behind it.",
		kills = 200,
		mods = { PIERCE = 2 },
		notClasses = { "shotgun" },
	},
	-- STOCK
	{
		id = "light_stock",
		name = "Light Stock",
		slot = "stock",
		blurb = "Aims and leaves sprint much faster; a little more sway.",
		kills = 175,
		mods = { ADS_TIME = 0.75, SPRINT_OUT_TIME = 0.75, VM_SWAY_GAIN = 1.15 },
		notClasses = { "pistol" },
	},
	{
		id = "heavy_stock",
		name = "Heavy Stock",
		slot = "stock",
		blurb = "Less recoil and steadier on the move; slower to aim.",
		kills = 250,
		mods = { RECOIL = 0.85, SPREAD_MOVE = 0.8, ADS_TIME = 1.1 },
		notClasses = { "pistol" },
	},
	{
		-- 2026-12-07 from research/weapons/attachments.md row 14 (BO3 "Stock" idea, our own name and number)
		id = "glide_stock",
		name = "Glide Stock",
		slot = "stock",
		blurb = "Walk much faster while aiming down sights.",
		kills = 120,
		mods = { ADS_MOVE_MULT = 1.4 },
		notClasses = { "pistol" },
	},
}

local byId: { [string]: Attachment } = {}
for _, a in LIST do
	assert(byId[a.id] == nil, "duplicate attachment " .. a.id)
	assert(SLOT_NAMES[a.slot] ~= nil, "bad slot " .. a.id)
	byId[a.id] = a
end

local AttachmentConfig = {
	MAX_PER_GUN = 3,
	SLOTS = SLOTS,
	SLOT_NAMES = SLOT_NAMES,
	LIST = LIST,
	ATTRIBUTE = "Kits", -- Player attribute: JSON { [baseWeaponId] = { attachment ids } } (replicated)
	REMOTE = "KitEquip", -- C->S (gun: string, attachmentId: string, on: boolean), ReplicatedStorage
	STORE_NAME = "SoB_Kits_v1",
	-- whole-number fields: rounded after the multiplier (at least 1)
	INTEGER = { MAG_SIZE = true, RESERVE_MAX = true, PIERCE = true, RPM = false } :: { [string]: boolean },
}

local Logic = {}

function Logic.get(id: string): Attachment?
	return byId[id]
end

-- Can a gun def take attachments at all? Plain bullet guns only (no melee, rockets, beams, wonder weapons).
function Logic.takesKits(def: any): boolean
	return def ~= nil and def.ATTACK == "bullet" and not def.INFINITE_AMMO
end

-- Does attachment `a` fit gun def `def`?
function Logic.fits(a: Attachment, def: any): boolean
	if not Logic.takesKits(def) then
		return false
	end
	local class = def.CLASS
	if a.classes and not table.find(a.classes, class) then
		return false
	end
	if a.notClasses and table.find(a.notClasses, class) then
		return false
	end
	return true
end

-- Cleans a kit list against a gun: known, fitting, unlocked (kills), one per slot, at most MAX_PER_GUN, no repeats.
-- Order kept. Anything that does not pass is dropped.
function Logic.clean(def: any, ids: any, kills: number): { string }
	local out: { string } = {}
	if type(ids) ~= "table" then
		return out
	end
	local usedSlot: { [string]: boolean } = {}
	for _, id in ids do
		local a = if type(id) == "string" then byId[id] else nil
		if
			a
			and #out < AttachmentConfig.MAX_PER_GUN
			and not usedSlot[a.slot]
			and Logic.fits(a, def)
			and kills >= a.kills
		then
			usedSlot[a.slot] = true
			table.insert(out, a.id)
		end
	end
	return out
end

-- Toggles one attachment on a kit (on = add, replacing what is in the same slot; off = remove). Returns the new kit,
-- or nil when the change is not allowed (unknown, does not fit, locked, kit full).
function Logic.toggle(def: any, kit: { string }, id: string, on: boolean, kills: number): { string }?
	local a = byId[id]
	if a == nil then
		return nil
	end
	local out: { string } = {}
	for _, k in kit do
		local b = byId[k]
		if b and k ~= id and (not on or b.slot ~= a.slot) then
			table.insert(out, k)
		end
	end
	if on then
		if not Logic.fits(a, def) or kills < a.kills or #out >= AttachmentConfig.MAX_PER_GUN then
			return nil
		end
		table.insert(out, id)
	end
	return out
end

-- The gun's numbers with a kit on: a new def table (the frozen original is untouched). Multipliers of the same field
-- stack (multiply). RECOIL scales the whole recoil pattern. Empty kit = the def itself.
function Logic.apply(def: any, ids: { string }): any
	if #ids == 0 then
		return def
	end
	local mult: { [string]: number } = {}
	for _, id in ids do
		local a = byId[id]
		if a then
			for field, m in a.mods do
				mult[field] = (mult[field] or 1) * m
			end
		end
	end
	local out = table.clone(def)
	for field, m in mult do
		if field == "RECOIL" then
			local pattern = {}
			for i, p in def.RECOIL_PATTERN do
				pattern[i] = { p[1] * m, p[2] * m }
			end
			out.RECOIL_PATTERN = pattern
		elseif type(def[field]) == "number" then
			local v = def[field] * m
			if AttachmentConfig.INTEGER[field] then
				v = math.max(1, math.floor(v + 0.5))
			end
			out[field] = v
		end
	end
	out.KIT = table.concat(ids, ",")
	return out
end

return {
	config = AttachmentConfig,
	logic = table.freeze(Logic),
}
