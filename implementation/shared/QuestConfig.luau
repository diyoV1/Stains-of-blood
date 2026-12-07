--!strict
-- QuestConfig (D-046): the map side quest "The Conduit" (QuestService). Our own design ([HYPOTHESIS] design,
-- [ROBLOX] HYPOTHESIS values); BO3 main quests are map scripts and are not copied.
--   1. Three Storm Cells appear at the start of every game in three different zones (not the start zone). Anyone can
--      take one (hold the prompt). Progress is shared by the team.
--   2. With all three, the Conduit (next to the first player spawn) can be charged. Charging fills while at least one
--      living player stands within CHARGE_RADIUS; it drains slowly when nobody does. Zombies keep coming.
--   3. Charged: the Conduit drops a free power-up and every player may take the Arc Caster from it once per game.

local QuestConfig = {}

QuestConfig.CELL_COUNT = 3
QuestConfig.CELL_HOLD = 1.2 -- s hold on the Storm Cell prompt
QuestConfig.CELL_REACH = 10 -- studs (prompt distance; the server re-checks with REACH_SLACK)
QuestConfig.REACH_SLACK = 4
QuestConfig.CHARGE_TIME = 40 -- s of standing near the Conduit
QuestConfig.CHARGE_RADIUS = 16 -- studs
QuestConfig.CHARGE_DRAIN = 0.25 -- share of the fill speed lost per second when nobody is near
QuestConfig.CLAIM_HOLD = 1.5
QuestConfig.REWARD_WEAPON = "arc_caster"
QuestConfig.REWARD_POWERUP = true -- the charged Conduit drops one power-up (outside the per-round cap)
QuestConfig.ALTAR_OFFSET = 8 -- studs in front of the first player spawn when the map has no QuestSpot = "altar" part

QuestConfig.CELL_COLOR = table.freeze({ 90, 170, 255 })
QuestConfig.ALTAR_COLOR = table.freeze({ 60, 120, 220 })

-- Maps may mark spots by hand: any BasePart under Workspace.Map with the attribute QuestSpot = "cell" or "altar".
QuestConfig.SPOT_ATTRIBUTE = "QuestSpot"
-- GameState attributes for the HUD: QuestStage ("cells" | "charge" | "charging" | "done"), QuestCells, QuestCharge (0..1)
QuestConfig.STAGE_ATTRIBUTE = "QuestStage"
QuestConfig.CELLS_ATTRIBUTE = "QuestCells"
QuestConfig.CHARGE_ATTRIBUTE = "QuestCharge"

-- D-096: every map has its own quest names, colours and wonder weapon (the steps are the same). Picked by the map id
-- (ReplicatedStorage attribute CurrentMap, or the Workspace.Map attribute MapId in single-map builds); unknown maps use
-- the default (The Conduit / Arc Caster). `altar` is the charge point, `item` the three collectibles.
export type Theme = {
	quest: string,
	item: string,
	items: string,
	altar: string,
	charge: string, -- verb on the altar prompt ("Charge", "Wake")
	weapon: string,
	itemColor: { number },
	altarColor: { number },
}
local DEFAULT_THEME: Theme = {
	quest = "The Conduit",
	item = "Storm Cell",
	items = "Storm Cells",
	altar = "the Conduit",
	charge = "Charge",
	weapon = "arc_caster",
	itemColor = { 90, 170, 255 },
	altarColor = { 60, 120, 220 },
}
QuestConfig.THEMES = {
	Hollowmere = {
		quest = "The Ossuary",
		item = "Saint's Bone",
		items = "Saint's Bones",
		altar = "the Ossuary",
		charge = "Wake",
		weapon = "bone_lance",
		itemColor = { 236, 224, 196 },
		altarColor = { 200, 40, 30 },
	},
	Zone7 = {
		quest = "The Reactor",
		item = "Fuel Rod",
		items = "Fuel Rods",
		altar = "the Core",
		charge = "Charge",
		weapon = "isotope_launcher",
		itemColor = { 120, 255, 90 },
		altarColor = { 70, 200, 60 },
	},
	Ashfall = { -- D-128 Chapter 3 map
		quest = "The Furnace",
		item = "Ember Core",
		items = "Ember Cores",
		altar = "the Furnace",
		charge = "Stoke",
		weapon = "arc_caster",
		itemColor = { 255, 150, 60 },
		altarColor = { 255, 90, 30 },
	},
} :: { [string]: Theme }
QuestConfig.DEFAULT_THEME = DEFAULT_THEME

function QuestConfig.themeFor(mapId: any): Theme
	local t = if type(mapId) == "string" then QuestConfig.THEMES[mapId] else nil
	return t or DEFAULT_THEME
end

return table.freeze(QuestConfig)
