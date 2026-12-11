--!strict
-- CamoStyle (2026-12-06, owner: kill effects and tracers for the exclusive camos). For a gun wearing a mastery camo
-- (Silver, Gold, Ultra, Devil, GOAT):
--   * its bullets leave a tracer in the camo's colours (WeaponFxClient; GOAT cycles through its palette with sparks);
--   * a zombie it kills freezes for a moment, then bursts in the camo's theme (CamoKillFx, every client):
--     Silver = frost-white shatter, Gold = golden sparks, Ultra = violet energy pop, Devil = hellfire and embers,
--     GOAT = the biggest, mixing all of them; Satan's Blood (D-140) = a pillar of blood and the demon's ghost.
-- The server tags the zombie with the shooter's camo before the damage (DamageService: attribute HitCamo), so the
-- burst needs no extra remote. Every number is our own [HYPOTHESIS], cosmetic only.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CamoConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CamoConfig"))

export type Style = {
	tracer: Color3, -- tracer colour
	tracer2: Color3, -- second colour (sparks; GOAT cycles through `cycle`)
	width: number, -- tracer thickness multiplier
	trail: number, -- tracer streak length multiplier
	cycle: { Color3 }?,
	burst: { Color3 }, -- kill burst colours
	kind: string, -- "frost" | "gold" | "violet" | "hell" | "goat" | "satan"
	freeze: number, -- s the body holds still before it bursts
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local STYLES: { [string]: Style } = {
	silver = {
		tracer = rgb(225, 240, 255),
		tracer2 = rgb(150, 205, 255),
		width = 1.6,
		trail = 1.4,
		burst = { rgb(235, 248, 255), rgb(160, 215, 255) },
		kind = "frost",
		freeze = 0.45,
	},
	gold = {
		tracer = rgb(255, 205, 70),
		tracer2 = rgb(255, 245, 170),
		width = 1.8,
		trail = 1.5,
		burst = { rgb(255, 215, 80), rgb(255, 160, 30) },
		kind = "gold",
		freeze = 0.4,
	},
	ultra = {
		tracer = rgb(175, 90, 255),
		tracer2 = rgb(255, 120, 230),
		width = 2,
		trail = 1.6,
		burst = { rgb(170, 80, 255), rgb(255, 120, 230) },
		kind = "violet",
		freeze = 0.4,
	},
	devil = {
		tracer = rgb(255, 70, 20),
		tracer2 = rgb(150, 0, 0),
		width = 2.2,
		trail = 1.7,
		burst = { rgb(255, 90, 20), rgb(170, 0, 0) },
		kind = "hell",
		freeze = 0.45,
	},
	goat = {
		tracer = rgb(255, 220, 110),
		tracer2 = rgb(170, 90, 255),
		width = 3,
		trail = 2.2,
		cycle = { rgb(255, 190, 40), rgb(170, 80, 255), rgb(235, 25, 45), rgb(255, 245, 210) },
		burst = { rgb(255, 200, 60), rgb(170, 80, 255), rgb(235, 25, 45), rgb(255, 250, 230) },
		kind = "goat",
		freeze = 0.6,
	},
	-- 2026-12-06 elemental camos (kill bursts reuse the existing kinds in the element's colours)
	void = {
		tracer = rgb(120, 60, 255),
		tracer2 = rgb(10, 6, 20),
		width = 2.6,
		trail = 2,
		burst = { rgb(90, 40, 220), rgb(20, 10, 40) },
		kind = "violet",
		freeze = 0.55,
	},
	fire = {
		tracer = rgb(255, 140, 30),
		tracer2 = rgb(255, 60, 10),
		width = 2.6,
		trail = 2,
		burst = { rgb(255, 150, 30), rgb(255, 60, 10) },
		kind = "hell",
		freeze = 0.45,
	},
	water = {
		tracer = rgb(90, 190, 255),
		tracer2 = rgb(210, 245, 255),
		width = 2.4,
		trail = 2,
		burst = { rgb(80, 180, 255), rgb(220, 245, 255) },
		kind = "frost",
		freeze = 0.5,
	},
	light = {
		tracer = rgb(255, 250, 220),
		tracer2 = rgb(255, 215, 110),
		width = 2.8,
		trail = 2.1,
		burst = { rgb(255, 250, 225), rgb(255, 210, 100) },
		kind = "gold",
		freeze = 0.5,
	},
	storm = {
		tracer = rgb(170, 190, 255),
		tracer2 = rgb(255, 255, 255),
		width = 2.4,
		trail = 2.2,
		burst = { rgb(160, 180, 255), rgb(240, 245, 255) },
		kind = "violet",
		freeze = 0.4,
	},
	-- D-140: the story skin
	satan = {
		tracer = rgb(255, 20, 10),
		tracer2 = rgb(90, 0, 0),
		width = 3.4,
		trail = 2.6,
		cycle = { rgb(255, 30, 10), rgb(110, 0, 4), rgb(255, 110, 20), rgb(60, 0, 2) },
		burst = { rgb(255, 20, 10), rgb(120, 0, 4), rgb(255, 120, 30) },
		kind = "satan",
		freeze = 0.7,
	},
}

local CamoStyle = { STYLES = STYLES }

local cacheRaw: { [Player]: string } = {}
local cacheMap: { [Player]: { [string]: number } } = {}

-- The mastery id ("silver" ... "goat") of the camo `player` wears on `weaponId`, or nil.
function CamoStyle.mastery(player: Player, weaponId: any): string?
	if type(weaponId) ~= "string" then
		return nil
	end
	local raw = player:GetAttribute(CamoConfig.ATTRIBUTE)
	if type(raw) ~= "string" then
		return nil
	end
	local map = cacheMap[player]
	if cacheRaw[player] ~= raw or map == nil then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
		map = if ok and type(decoded) == "table" then decoded else {}
		cacheRaw[player], cacheMap[player] = raw, map
	end
	local index = (map :: any)[CamoConfig.logic.baseId(weaponId)]
	local camo = if type(index) == "number" then CamoConfig.CAMOS[index] else nil
	return if camo then camo.mastery else nil
end

-- The style for a player's current gun (Player attribute WeaponId, set by WeaponService), or nil.
function CamoStyle.forPlayer(player: Player, weaponId: any?): Style?
	local m = CamoStyle.mastery(player, weaponId or player:GetAttribute("WeaponId"))
	return if m then STYLES[m] else nil
end

function CamoStyle.forget(player: Player)
	cacheRaw[player], cacheMap[player] = nil, nil
end

return CamoStyle
