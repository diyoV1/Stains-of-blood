--!strict
-- CamoConfig (D-100, 20-step list item 9): weapon camos, earned with kills. Every weapon counts its own kills (a forged
-- twin counts for its base gun); each TIERS entry unlocks at its kill count and the best unlocked one is worn on that
-- gun automatically (first-person view and the gun other players see). Cosmetic only. Original camo names and looks.
-- Kill counts are saved (DataStore STORE_NAME, once the place is published). [HYPOTHESIS] thresholds.
-- Pure data + rules (Lune-tested: Camo.spec); painting is CamoPaint (Roblox API).

export type Tier = { name: string, kills: number, color: { number }, material: string, reflectance: number? }

local CamoConfig = {
	STORE_NAME = "SoB_Camo_v1",
	ATTRIBUTE = "Camos", -- Player attribute: JSON { [baseWeaponId] = tier index }
	TIERS = {
		{ name = "Rust", kills = 30, color = { 138, 72, 40 }, material = "CorrodedMetal" },
		{ name = "Bone", kills = 100, color = { 222, 210, 184 }, material = "Limestone" },
		{ name = "Ember", kills = 250, color = { 120, 40, 20 }, material = "CrackedLava" },
		{ name = "Blood", kills = 500, color = { 120, 8, 12 }, material = "Glass", reflectance = 0.15 },
		{ name = "Obsidian", kills = 1000, color = { 16, 14, 20 }, material = "Glass", reflectance = 0.35 },
	} :: { Tier },
	FORGED_SUFFIX = "_forged",
}

local Logic = {}

-- The base weapon id for counting (a forged twin counts for its base gun).
function Logic.baseId(weaponId: string): string
	local s = CamoConfig.FORGED_SUFFIX
	if #weaponId > #s and string.sub(weaponId, -#s) == s then
		return string.sub(weaponId, 1, #weaponId - #s)
	end
	return weaponId
end

-- The best tier unlocked by `kills` (0 = none yet).
function Logic.tier(kills: number): number
	local best = 0
	for i, t in CamoConfig.TIERS do
		if kills >= t.kills then
			best = i
		end
	end
	return best
end

-- A saved kills table -> a clean one (string keys, whole numbers >= 0).
function Logic.sanitize(raw: any): { [string]: number }
	local out = {}
	if type(raw) == "table" then
		for k, v in raw do
			if type(k) == "string" and #k <= 64 and type(v) == "number" and v == v and v >= 0 and v < 1e9 then
				out[k] = math.floor(v)
			end
		end
	end
	return out
end

CamoConfig.logic = table.freeze(Logic)
return CamoConfig
