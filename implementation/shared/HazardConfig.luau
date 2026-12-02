--!strict
-- HazardConfig: radiation / fire areas (HazardService, D-027/D-029). Values are the Zone-7 plan §7.2 proposals, accepted
-- by the architect answers (D-027). Our own design, not BO3 facts: every value [HYPOTHESIS] / [ROBLOX].

local HazardConfig = table.freeze({
	TICK = 0.5, -- s between damage ticks while inside
	ENTRY_GRACE = 0.5, -- s inside before the first tick (brushing the edge is free)
	MIN_HEALTH_FRACTION = 0.1, -- hazards never push health below 10% of max (they cannot down: HAZARD_CAN_DOWN false)
	AFFECTS_ZOMBIES = false, -- zombies walk through unharmed (no free-kill farming)
	KINDS = table.freeze({
		radiation = table.freeze({ damageFraction = 0.04, linger = 1.5 }), -- 8% max health/s, keeps ticking 1.5 s after
		fire = table.freeze({ damageFraction = 0.08, linger = 0 }), -- 16% max health/s, stops on leaving
	}),
})

return HazardConfig
