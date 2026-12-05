--!strict
-- SpecialistConfig (gap step 17, owner go 2026-12-05): the "Wrath" meter and its weapon, the Grave Howler.
-- BO3 rules (S01 `_zm_hero_weapon.gsc`, `_zm_spawner.gsc`, read 2026-12-05 — [DECOMP] STRONGLY SUPPORTED):
--   * the hero weapon power goes 0..100; every zombie kill adds `heroweapon_kill_power` = 2 (dogs too) -> 50 kills;
--   * it does not charge while the hero weapon is out; when the power reaches 0 the weapon is put away.
-- UNKNOWN: drain rate while wielded (`gadget_power_usage_rate`, asset data) -> WIELD_TIME [HYPOTHESIS]. Our design:
-- every player has the same specialist (BO3 gives one per map, picked up in the world).
-- Pure data + rules (Lune-tested: Specialist.spec).

local SpecialistConfig = table.freeze({
	NAME = "Wrath",
	WEAPON_ID = "grave_howler",
	KILL_POWER = 2,
	MAX = 100,
	WIELD_TIME = 20, -- s [HYPOTHESIS]
	ATTRIBUTE = "Wrath", -- Player attribute 0..100
	WIELD_END_ATTRIBUTE = "WrathEnd", -- Player attribute: server time the weapon goes away (nil = not wielding)
	REMOTES_FOLDER = "SpecialistRemotes",
	USE_REMOTE = "Use", -- C->S (no arguments)
	KEY_ACTION = "specialist", -- KeybindConfig, default Y; gamepad D-pad up
	GAMEPAD_KEY = "DPadUp",
})

local Logic = {}

-- Meter after a kill (no charge while wielding).
function Logic.afterKill(power: number, wielding: boolean): number
	if wielding then
		return power
	end
	return math.min(SpecialistConfig.MAX, math.max(0, power) + SpecialistConfig.KILL_POWER)
end

function Logic.ready(power: number): boolean
	return power >= SpecialistConfig.MAX
end

-- Meter shown while wielding: drains from 100 to 0 over WIELD_TIME.
function Logic.draining(secondsLeft: number): number
	return math.clamp(SpecialistConfig.MAX * secondsLeft / SpecialistConfig.WIELD_TIME, 0, SpecialistConfig.MAX)
end

return {
	config = SpecialistConfig,
	logic = table.freeze(Logic),
}
