--!strict
-- PerkConfig: perks (PerkService, decision D-028). Research: research/zombies/perks.md.
-- Format: -- value — source — [ORIGIN] CONFIDENCE. Pure data, frozen. Names are our own (D-004, roblox-mapping.md).
-- Prices come from the slot's CostKey in Config (PERK_COST_*), set to the researched values.

export type PerkDef = {
	id: string,
	displayName: string,
	short: string, -- 1-2 letters for the HUD
	color: { number }, -- RGB 0-255, machine + HUD (warm / cool tones, never pure red or toxic green: plan §8)
	symbol: string?, -- 2026-12-05 glyph on the machine's floating orb (our own symbols)
}

local PerkConfig = {}

-- 4 — `level.perk_purchase_limit` (_zm_perks.gsc init) — [DECOMP] STRONGLY SUPPORTED
PerkConfig.LIMIT = 4
-- true — BO3 machines wait for "<perk>_power_on" [DECOMP] STRONGLY SUPPORTED. On since gap step 10 (2026-12-05); only
-- applies on maps that have a power switch (InteractSlot Kind "power"), so maps without one keep working.
PerkConfig.REQUIRE_POWER = true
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
-- Long Stride (stamina, gap step 9): move speed and stamina multipliers. BO3 `specialty_staminup` values UNKNOWN (UQ-040)
-- — [HYPOTHESIS]. Price 2000 — `_zm_perk_staminup.gsc` — [DECOMP] STRONGLY SUPPORTED
PerkConfig.STAMINA_SPEED_MULT = 1.07
PerkConfig.STAMINA_POOL_MULT = 2
-- Spare Holster (third gun, gap step 9): carry 3 guns instead of 2; losing the perk loses the third gun. Price 4000,
-- weapon limit 3 — `_zm_perk_additionalprimaryweapon.gsc` — [DECOMP] STRONGLY SUPPORTED
PerkConfig.THIRD_GUN_SLOTS = 3
-- Twin Fang (fire rate): RPM x1.33 — engine specialty `specialty_doubletap2`, value UNKNOWN — [HYPOTHESIS]
PerkConfig.FIRE_RATE_MULT = 1.33

-- D-137 [HYPOTHESIS]: Leech Root heals this much per kill; Grave Robber: a kill has this chance to put part of the held
-- gun's spare ammo back; Black Silk: a webbed zombie's chance to drop a Silk Pouch.
PerkConfig.LEECH_HEAL = 6
PerkConfig.SCAVENGE_CHANCE = 0.2
PerkConfig.SCAVENGE_SHARE = 0.06
PerkConfig.SILK_POUCH_CHANCE = 0.08

PerkConfig.PERKS = {
	perk_health = {
		id = "perk_health",
		displayName = "Iron Vial",
		short = "IV",
		color = { 196, 120, 52 },
		symbol = "✚",
	},
	perk_revive = {
		id = "perk_revive",
		displayName = "Second Wind",
		short = "SW",
		color = { 96, 156, 224 },
		symbol = "♥",
	},
	perk_reload = {
		id = "perk_reload",
		displayName = "Quickhands",
		short = "QH",
		color = { 150, 96, 204 },
		symbol = "↻",
	},
	perk_firerate = {
		id = "perk_firerate",
		displayName = "Twin Fang",
		short = "TF",
		color = { 226, 192, 76 },
		symbol = "»",
	},
	perk_stamina = {
		id = "perk_stamina",
		displayName = "Long Stride",
		short = "LS",
		color = { 230, 140, 170 },
		symbol = "➤",
	},
	perk_thirdgun = {
		id = "perk_thirdgun",
		displayName = "Spare Holster",
		short = "SH",
		color = { 150, 112, 76 },
		symbol = "III",
	},
	-- D-087 (perks-extra.md): shock on reload; webs
	perk_shock = {
		id = "perk_shock",
		displayName = "Static Coil",
		short = "SC",
		color = { 120, 200, 230 },
		symbol = "ϟ",
	},
	perk_silk = {
		id = "perk_silk",
		displayName = "Black Silk",
		short = "BS",
		color = { 160, 150, 170 },
		symbol = "✱",
	},
	-- D-137: only from the Bone Dice and the Free Sample hexball
	perk_leech = {
		id = "perk_leech",
		displayName = "Leech Root",
		short = "LR",
		color = { 190, 60, 90 },
		symbol = "❥",
	},
	perk_scavenger = {
		id = "perk_scavenger",
		displayName = "Grave Robber",
		short = "GB",
		color = { 130, 170, 100 },
		symbol = "⚱",
	},
} :: { [string]: PerkDef }

-- Display order on the HUD.
PerkConfig.ORDER = {
	"perk_health",
	"perk_revive",
	"perk_reload",
	"perk_firerate",
	"perk_stamina",
	"perk_thirdgun",
	"perk_shock",
	"perk_silk",
	"perk_leech",
	"perk_scavenger",
}

for _, def in PerkConfig.PERKS do
	table.freeze(def.color)
	table.freeze(def)
end
table.freeze(PerkConfig.PERKS)
table.freeze(PerkConfig.ORDER)

return table.freeze(PerkConfig)
