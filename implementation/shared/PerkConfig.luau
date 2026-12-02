--!strict
-- PerkConfig: perks (PerkService, decision D-028). Research: research/zombies/perks.md.
-- Format: -- value — source — [ORIGIN] CONFIDENCE. Pure data, frozen. Names are our own (D-004, roblox-mapping.md).
-- Prices come from the slot's CostKey in Config (PERK_COST_*), set to the researched values.

export type PerkDef = {
	id: string,
	displayName: string,
	short: string, -- 1-2 letters for the HUD
	color: { number }, -- RGB 0-255, machine + HUD (warm / cool tones, never pure red or toxic green: plan §8)
}

local PerkConfig = {}

-- 4 — `level.perk_purchase_limit` (_zm_perks.gsc init) — [DECOMP] STRONGLY SUPPORTED
PerkConfig.LIMIT = 4
-- false — BO3 machines wait for "<perk>_power_on" [DECOMP]; kept off so the slice works without power (D-027 PROVISIONAL)
PerkConfig.REQUIRE_POWER = false
-- true — perks are removed when the player goes down (`perk_think` waits on "player_downed") — [DECOMP] STRONGLY SUPPORTED
PerkConfig.LOSE_ON_DOWN = true

-- Iron Vial (health): +100 max health — `zombie_perk_juggernaut_health` 100, added to maxhealth — [DECOMP] STRONGLY SUPPORTED
PerkConfig.HEALTH_BONUS = 100
-- Second Wind (revive): reviving takes this share of the base time — "halved with quick revive" (last-stand.md) — [DECOMP]
PerkConfig.REVIVE_TIME_MULT = 0.5
-- Second Wind solo: costs 500 instead of the slot price — `revive_cost_override` — [DECOMP] STRONGLY SUPPORTED
PerkConfig.REVIVE_SOLO_COST = 500
-- Second Wind solo: can be bought at most 3 times per game — `level.solo_lives_given >= 3` — [DECOMP] STRONGLY SUPPORTED
PerkConfig.REVIVE_SOLO_MAX = 3
-- 5 s — solo self-revive time after going down with Second Wind — [HYPOTHESIS] (stock duration not researched)
PerkConfig.SELF_REVIVE_TIME = 5
-- Quickhands (reload): reload time x0.5 — engine specialty `specialty_fastreload`, value UNKNOWN — [HYPOTHESIS]
PerkConfig.RELOAD_MULT = 0.5
-- Twin Fang (fire rate): RPM x1.33 — engine specialty `specialty_doubletap2`, value UNKNOWN — [HYPOTHESIS]
PerkConfig.FIRE_RATE_MULT = 1.33

PerkConfig.PERKS = {
	perk_health = { id = "perk_health", displayName = "Iron Vial", short = "IV", color = { 196, 120, 52 } },
	perk_revive = { id = "perk_revive", displayName = "Second Wind", short = "SW", color = { 96, 156, 224 } },
	perk_reload = { id = "perk_reload", displayName = "Quickhands", short = "QH", color = { 150, 96, 204 } },
	perk_firerate = { id = "perk_firerate", displayName = "Twin Fang", short = "TF", color = { 226, 192, 76 } },
} :: { [string]: PerkDef }

-- Display order on the HUD.
PerkConfig.ORDER = { "perk_health", "perk_revive", "perk_reload", "perk_firerate" }

for _, def in PerkConfig.PERKS do
	table.freeze(def.color)
	table.freeze(def)
end
table.freeze(PerkConfig.PERKS)
table.freeze(PerkConfig.ORDER)

return table.freeze(PerkConfig)
