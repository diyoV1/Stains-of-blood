--!strict
-- GunStats (D-121 gunsmith): a gun's numbers as 8 "higher is better" scores for the GUNSMITH stat bars, and the
-- signed change an attachment makes. Pure, no Roblox APIs (Lune: GunStats.spec). Display only; the guns themselves
-- use WeaponDef numbers through AttachmentConfig.logic.apply.

local GunStats = {}

export type Scores = { [string]: number }

GunStats.ORDER = { "damage", "range", "rate", "accuracy", "control", "handling", "mobility", "ammo" }
GunStats.NAMES = {
	damage = "DAMAGE",
	range = "RANGE",
	rate = "FIRE RATE",
	accuracy = "ACCURACY",
	control = "CONTROL",
	handling = "HANDLING",
	mobility = "MOBILITY",
	ammo = "MAGAZINE",
} :: { [string]: string }

local function num(v: any, default: number): number
	return if type(v) == "number" then v else default
end

-- Raw scores of one def (with or without a kit). Every score grows when the gun gets better at that thing.
function GunStats.of(def: any): Scores
	local kick = 0
	local pattern = if type(def.RECOIL_PATTERN) == "table" then def.RECOIL_PATTERN else {}
	for i = 1, math.min(#pattern, 10) do
		local p = pattern[i]
		kick += math.abs(num(p[1], 0)) + math.abs(num(p[2], 0))
	end
	kick = kick * num(def.RECOIL_ADS_MULT, 1) + num(def.RECOIL_JITTER, 0) * 5
	kick = kick * (1.5 - math.clamp(num(def.RECOIL_RECOVERY_FRACTION, 0.7), 0, 1) * 0.5)
	local spread = num(def.SPREAD_ADS, 1)
		+ 0.25 * num(def.SPREAD_HIP, 1)
		+ 0.1 * num(def.SPREAD_MOVE, 1)
		+ 2 * num(def.SPREAD_BLOOM_PER_SHOT, 0)
	if num(def.PELLETS, 1) > 1 then
		spread += num(def.PELLET_SPREAD, 0) * 0.5
	end
	local zoom = 70 / math.max(num(def.ADS_FOV, 70), 1) -- more zoom reads as more accurate
	return {
		damage = num(def.DAMAGE, 0)
			* num(def.PELLETS, 1)
			* (0.8 + 0.2 * num(def.HEADSHOT_MULT, 1))
			* (0.9 + 0.1 * num(def.LIMB_MULT, 1))
			* (1 + 0.15 * (num(def.PIERCE, 1) - 1)),
		range = num(def.FALLOFF_END, 0) + 0.5 * num(def.FALLOFF_START, 0),
		rate = num(def.RPM, 0),
		accuracy = math.sqrt(zoom) / math.max(spread, 0.05),
		control = 1 / math.max(kick, 0.05),
		handling = 1 / math.max(
			num(def.ADS_TIME, 0.2)
				+ num(def.SPRINT_OUT_TIME, 0.2)
				+ 0.3 * num(def.EQUIP_TIME, 0.4)
				+ 0.15 * num(def.RELOAD_TIME, 2)
				+ 0.05 * num(def.VM_SWAY_GAIN, 1),
			0.05
		),
		mobility = num(def.ADS_MOVE_MULT, 0.6) / math.max(num(def.SPRINT_OUT_TIME, 0.2), 0.05) * 0.2,
		ammo = num(def.MAG_SIZE, 0) + 0.02 * num(def.RESERVE_MAX, 0),
	}
end

-- The best score of each kind over a list of defs (the bar's full length is a bit past the best gun).
function GunStats.maxOf(defs: { any }): Scores
	local out: Scores = {}
	for _, def in defs do
		for k, v in GunStats.of(def) do
			out[k] = math.max(out[k] or 0, v)
		end
	end
	return out
end

-- Bar length 0..1 for a score against the best.
function GunStats.bar(value: number, best: number): number
	if best <= 0 then
		return 0
	end
	return math.clamp(value / (best * 1.15), 0.03, 1)
end

-- Signed whole-percent change from `a` to `b` (positive = better, since every score grows when better).
function GunStats.delta(a: number, b: number): number
	if a <= 0 then
		return 0
	end
	return math.round((b / a - 1) * 100)
end

return table.freeze(GunStats)
