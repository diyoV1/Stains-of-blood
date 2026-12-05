--!strict
-- LootConfig (owner request 2026-12-04: "an inventory system, a kevlar vest and heal items you can find if you kill a
-- zombie, by chance"). Pure data + rules, no Roblox APIs (unit-tested).
--   * A player-kill has a small chance to drop ONE item: Bandage, Medkit or Kevlar Vest.
--   * Bandage / Medkit go in the inventory (stack limits) and are used with keys 3 / 4 (gamepad: DPadLeft / DPadRight).
--   * The vest is worn at once: ARMOR_MAX armor points; while armor > 0 it soaks ARMOR_ABSORB of every zombie hit.
-- All values [ROBLOX] HYPOTHESIS (our own design, not a BO3 mechanic), to tune in playtest.

export type ItemId = "bandage" | "medkit" | "vest"
export type ItemDef = {
	id: ItemId,
	name: string,
	blurb: string,
	color: { number },
	heal: number, -- health restored (math.huge = full)
	useTime: number, -- s holding still-ish before the heal lands
	max: number, -- stack limit in the inventory (0 = worn, not stored)
	chance: number, -- drop chance per player kill
}

local ITEMS: { [string]: ItemDef } = {
	bandage = {
		id = "bandage",
		name = "Bandage",
		blurb = "Heals 40 health.",
		color = { 235, 225, 205 },
		heal = 40,
		useTime = 1.2,
		max = 3,
		chance = 0.05,
	},
	medkit = {
		id = "medkit",
		name = "Medkit",
		blurb = "Heals to full.",
		color = { 210, 40, 40 },
		heal = math.huge,
		useTime = 2.5,
		max = 2,
		chance = 0.018,
	},
	vest = {
		id = "vest",
		name = "Kevlar Vest",
		blurb = "100 armor. Soaks most of every hit until it breaks.",
		color = { 70, 95, 130 },
		heal = 0,
		useTime = 0,
		max = 0,
		chance = 0.012,
	},
}

local LootConfig = {
	ITEMS = ITEMS,
	ORDER = { "bandage", "medkit", "vest" } :: { ItemId },
	USABLE = { "bandage", "medkit" } :: { ItemId },
	ARMOR_MAX = 100,
	ARMOR_ABSORB = 0.6,
	PICKUP_RADIUS = 4.5,
	PICKUP_LIFETIME = 30, -- s before an unclaimed drop vanishes
	MAX_ON_GROUND = 12,
	-- keys
	KEYS = { bandage = "Three", medkit = "Four" } :: { [string]: string },
	-- gap step 25: gamepad only while the inventory pack is open (Select); otherwise the D-pad does adrenaline / hexball
	PAD_KEYS = { bandage = "DPadLeft", medkit = "DPadRight" } :: { [string]: string },
	INVENTORY_KEY = "B", -- B = bag (Tab is the Roblox player list)
	-- remotes / attributes
	REMOTES_FOLDER = "LootRemotes",
	USE_REMOTE = "UseItem", -- C->S (itemId: string)
	ARMOR_ATTRIBUTE = "Armor",
	USING_ATTRIBUTE = "UsingItem", -- "<id>" while a use is in progress, nil otherwise
	-- Player attribute per stored item: "Item_bandage", "Item_medkit"
	ITEM_PREFIX = "Item_",
}

-- Which item (if any) a kill drops. `r` in [0, 1). Rarest first so tuning one chance never shadows another.
function LootConfig.rollDrop(r: number): ItemId?
	local acc = 0
	for _, id in { "vest", "medkit", "bandage" } :: { ItemId } do
		acc += ITEMS[id].chance
		if r < acc then
			return id
		end
	end
	return nil
end

-- Armor soak for one hit. Returns (armor left, damage that reaches health).
function LootConfig.absorb(armor: number, damage: number): (number, number)
	if armor <= 0 or damage <= 0 then
		return math.max(armor, 0), math.max(damage, 0)
	end
	local soaked = math.min(armor, damage * LootConfig.ARMOR_ABSORB)
	return armor - soaked, damage - soaked
end

-- Can this player take the item? count = stored count of that item, armor = current armor.
function LootConfig.canTake(id: string, count: number, armor: number): boolean
	local def = ITEMS[id]
	if def == nil then
		return false
	end
	if id == "vest" then
		return armor < LootConfig.ARMOR_MAX
	end
	return count < def.max
end

-- Health after using an item.
function LootConfig.healed(id: string, health: number, maxHealth: number): number
	local def = ITEMS[id]
	if def == nil then
		return health
	end
	return math.min(maxHealth, health + def.heal)
end

for _, def in ITEMS do
	table.freeze(def.color)
	table.freeze(def)
end
table.freeze(ITEMS)
table.freeze(LootConfig.ORDER)
table.freeze(LootConfig.USABLE)
table.freeze(LootConfig.KEYS)
table.freeze(LootConfig.PAD_KEYS)

return LootConfig
