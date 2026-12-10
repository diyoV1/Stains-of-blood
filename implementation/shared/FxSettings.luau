--!strict
-- FxSettings (run items 5 + 8): the player's "Blood & effects" choice and graphics density, readable by any client module
-- (weapons, zombies, HUD) without depending on the menu. MenuState writes it; everyone else only reads. Pure state +
-- pure helpers (Lune-tested).
--
-- Content rating (AUTO-DECIDED, owner to review; run report has the sources): target Roblox maturity label MODERATE.
-- Roblox Creator Docs (content maturity, 2026-12 check): Moderate allows "light realistic blood"; "heavy realistic blood"
-- (pools of blood, gushing blood, up-close spatter) is Restricted. So:
--   * HEAVY_BLOOD_ALLOWED = false: no corpse blood pools, no big floor/wall splats, even on "Full".
--   * "Full" = more spray particles + small splats; "Reduced" (default) = small, darker, fewer; "Off" = no blood at all.
--   * No dismemberment in any mode.
-- If the owner later chooses the Restricted label, set HEAVY_BLOOD_ALLOWED = true and re-answer the questionnaire.

export type Blood = "Off" | "Reduced" | "Full"

local FxSettings = {}

FxSettings.TARGET_LABEL = "Moderate"
FxSettings.HEAVY_BLOOD_ALLOWED = false
FxSettings.BLOOD_OPTIONS = table.freeze({ "Off", "Reduced", "Full" }) :: { Blood }
FxSettings.DEFAULT_BLOOD = "Reduced" :: Blood

-- Hard caps for phones / weak PCs (whatever the settings say).
FxSettings.MAX_PARTICLES_PER_BURST = 24
FxSettings.MAX_BLOOD_DECALS = 16
FxSettings.MAX_BULLET_HOLES = 40

local BLOOD_SCALE: { [string]: number } = { Off = 0, Reduced = 0.45, Full = 1 }
local BLOOD_DECALS: { [string]: number } = { Off = 0, Reduced = 6, Full = 16 }

local state =
	{ blood = FxSettings.DEFAULT_BLOOD :: Blood, density = 1, hitStop = true, reduceMotion = false, colorBlind = false }

function FxSettings.normalizeBlood(value: any): Blood
	if value == "Off" or value == "Reduced" or value == "Full" then
		return value
	end
	return FxSettings.DEFAULT_BLOOD
end

-- Called by MenuState. density: 0..1 particle multiplier from graphics quality (MenuSettings.effectDensity).
function FxSettings.set(blood: any, density: number, hitStop: boolean?)
	state.blood = FxSettings.normalizeBlood(blood)
	state.density = math.clamp(if density == density then density else 1, 0, 1)
	if hitStop ~= nil then
		state.hitStop = hitStop
	end
end

-- D-132: comfort settings (MenuState writes them).
function FxSettings.setAccess(reduceMotion: boolean, colorBlind: boolean)
	state.reduceMotion = reduceMotion
	state.colorBlind = colorBlind
end

-- Multiplier for every camera shake / bob / screen shake.
function FxSettings.motion(): number
	return if state.reduceMotion then 0.1 else 1
end

function FxSettings.colorBlind(): boolean
	return state.colorBlind
end

function FxSettings.blood(): Blood
	return state.blood
end

-- Particle multiplier for non-blood effects (sparks, dust).
function FxSettings.density(): number
	return state.density
end

-- Blood particle multiplier (0 = no blood).
function FxSettings.bloodScale(): number
	return BLOOD_SCALE[state.blood] * state.density
end

-- Particles for one burst of `base` particles, scaled and hard-capped. Blood bursts pass isBlood = true.
function FxSettings.particles(base: number, isBlood: boolean): number
	local scale = if isBlood then FxSettings.bloodScale() else state.density
	if scale <= 0 then
		return 0
	end
	return math.clamp(math.round(base * scale), 1, FxSettings.MAX_PARTICLES_PER_BURST)
end

-- How many decals of a pool of `poolSize` may be live (bullet holes scale with density).
function FxSettings.decalCap(poolSize: number): number
	local cap = math.min(poolSize, FxSettings.MAX_BULLET_HOLES)
	return math.floor(cap * math.clamp(state.density, 0.25, 1) + 0.5)
end

-- Blood splats allowed at once (0 when Off).
function FxSettings.bloodDecalCap(): number
	local n = BLOOD_DECALS[state.blood]
	if n == 0 then
		return 0
	end
	return math.max(1, math.min(FxSettings.MAX_BLOOD_DECALS, math.floor(n * math.clamp(state.density, 0.35, 1) + 0.5)))
end

-- Corpse blood pools / large splats: only when heavy blood is allowed by the chosen content label AND "Full" is picked.
function FxSettings.bloodPools(): boolean
	return FxSettings.HEAVY_BLOOD_ALLOWED and state.blood == "Full"
end

-- Kill hit-stop / camera kick enabled (settings toggle, item 8).
function FxSettings.hitStop(): boolean
	return state.hitStop
end

return FxSettings
