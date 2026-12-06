--!strict
-- CamoStyle (2026-12-06, owner: kill effects and tracers for the exclusive camos). For a gun wearing a mastery camo
-- (Silver, Gold, Ultra, Devil, GOAT):
--   * its bullets leave a tracer in the camo's colours (WeaponFxClient; GOAT cycles through its palette with sparks);
--   * a zombie it kills freezes for a moment, then bursts in the camo's theme (CamoKillFx, every client):
--     Silver = frost-white shatter, Gold = golden sparks, Ultra = violet energy pop, Devil = hellfire and embers,
--     GOAT = the biggest, mixing all of them.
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
	kind: string, -- "frost" | "gold" | "violet" | "hell" | "goat"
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
