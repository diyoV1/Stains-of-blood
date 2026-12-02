--!strict
-- ArmoryConfig (D-041): the Reliquary (random weapon box) and the Blood Forge (weapon upgrade machine). Original names and
-- looks. The BO3 equivalents are NOT researched yet (research/economy has no box / upgrade doc: UQ to add), so every value
-- here is a [ROBLOX] HYPOTHESIS game-design placeholder, not a BO3 value. Prices stay in Config (BOX_COST_*,
-- UPGRADE_COST_*) because the maps' slots point at them. Pure data, frozen.

local ArmoryConfig = table.freeze({
	-- Reliquary --------------------------------------------------------------------------------------------------
	-- roll weights per rarity tier (WeaponConfig.RARITY): the box leans to good guns; legendary is its exclusive
	BOX_WEIGHTS = table.freeze({ common = 8, uncommon = 20, rare = 30, epic = 28, legendary = 14 }),
	-- seconds the guns spin above the open box before it settles
	BOX_CYCLE_TIME = 4.2,
	-- seconds the buyer has to take the gun before the lid closes (the gun is lost, no refund)
	BOX_TAKE_TIME = 9,
	-- the box can leave only after this many rolls at one spot; after that each roll has BOX_MOVE_CHANCE to leave
	BOX_MIN_ROLLS_BEFORE_MOVE = 4,
	BOX_MOVE_CHANCE = 0.18,
	-- seconds until it reappears at another box spot (the roll that made it leave is refunded)
	BOX_MOVE_TIME = 10,
	-- Blood Forge ------------------------------------------------------------------------------------------------
	-- seconds the forge works before the upgraded gun is handed back
	FORGE_TIME = 4,
	-- the forge needs the power switch on maps that have one (Zone-7 control room); maps without a switch: always on
	FORGE_NEEDS_POWER = true,
	-- ammo refill price at a wall for the forged version of that wall gun = normal ammo price x this
	FORGED_AMMO_MULT = 4,
})

return ArmoryConfig
