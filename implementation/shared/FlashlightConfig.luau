--!strict
-- FlashlightConfig (D-112, owner request 2026-12-06: "the map is too dark... when you keep holding V you can upgrade
-- your flashlight to make it brighter"). Tap the flashlight key = on / off (as before). HOLD it HOLD_TIME s = buy the
-- next tier with points (server checks and spends). Tiers last for the game (a new game starts at tier 0).
-- Every number is our own [HYPOTHESIS], to tune by playtest.

export type Tier = {
	cost: number, -- points to reach this tier (tier 0 is free)
	name: string,
	range: number, -- SpotLight Range (studs)
	brightness: number,
	angle: number, -- SpotLight Angle (degrees)
	aura: number, -- PointLight range around the player (0 = none): lights the dark next to you
	auraBrightness: number,
}

local FlashlightConfig = {
	HOLD_TIME = 1.2, -- s holding the key to upgrade
	ATTRIBUTE = "FlashTier", -- Player attribute (number 0..#TIERS-1), server-set
	REMOTE = "Upgrade", -- in ReplicatedStorage.FlashlightRemotes: C->S () "buy the next tier"
	TIERS = {
		{ cost = 0, name = "PEN LIGHT", range = 50, brightness = 3.2, angle = 48, aura = 0, auraBrightness = 0 },
		{ cost = 1000, name = "WORK LIGHT", range = 70, brightness = 4.5, angle = 56, aura = 9, auraBrightness = 0.5 },
		{ cost = 2500, name = "FLOOD LIGHT", range = 95, brightness = 6, angle = 64, aura = 15, auraBrightness = 0.8 },
		{ cost = 5000, name = "SUN LAMP", range = 130, brightness = 8, angle = 72, aura = 22, auraBrightness = 1.2 },
	} :: { Tier },
}

-- Tier table for a tier number (clamped), and the next tier (nil at the top).
function FlashlightConfig.tier(n: any): Tier
	local i = if type(n) == "number" then math.clamp(math.floor(n), 0, #FlashlightConfig.TIERS - 1) else 0
	return FlashlightConfig.TIERS[i + 1]
end

function FlashlightConfig.next(n: any): Tier?
	local i = if type(n) == "number" then math.floor(n) else 0
	return FlashlightConfig.TIERS[i + 2]
end

return FlashlightConfig
