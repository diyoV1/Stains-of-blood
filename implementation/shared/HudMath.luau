--!strict
-- HudMath: pure helpers for the in-game HUD (no Roblox APIs, runs under Lune).
-- Number formatting, health fraction, damage trail, low-ammo test and the minimap world -> map projection.
-- World convention: +X is east (screen right), -Z is north (screen up). Map coordinates (u, v) are fractions
-- of the minimap square: u to the right, v downward.

local HudMath = {}

export type TrailState = { fill: number, trail: number, hold: number, target: number }
export type TrailConfig = { hold: number, fillSpeed: number, drainSpeed: number }
export type Fit = { scale: number, offU: number, offV: number }

local MAX_DISPLAY = 999999999

local function isFinite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function clamp01(n: number): number
	return math.clamp(n, 0, 1)
end

-- Blood points with thousands separators: 1234567 -> "1,234,567". Non-numbers / NaN / negatives -> "0".
function HudMath.formatPoints(value: any): string
	if not isFinite(value) then
		return "0"
	end
	local n = math.floor(math.clamp(value :: number, 0, MAX_DISPLAY))
	local digits = string.format("%d", n)
	local reversed = string.reverse(digits)
	local spaced = string.gsub(reversed, "(%d%d%d)", "%1,")
	local out = string.reverse(spaced)
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return out
end

-- Health as 0..1. Invalid or non-positive max -> 0.
function HudMath.healthFraction(health: any, maxHealth: any): number
	if not isFinite(health) or not isFinite(maxHealth) or (maxHealth :: number) <= 0 then
		return 0
	end
	return clamp01((health :: number) / (maxHealth :: number))
end

-- Strength of the damage vignette, 0..1. 0 for no damage; otherwise at least minIntensity, reaching 1 when the
-- hit is fullAtFraction of max health or more.
function HudMath.damageIntensity(damage: any, maxHealth: any, minIntensity: number, fullAtFraction: number): number
	if not isFinite(damage) or not isFinite(maxHealth) or (damage :: number) <= 0 or (maxHealth :: number) <= 0 then
		return 0
	end
	local frac = clamp01((damage :: number) / ((maxHealth :: number) * math.max(fullAtFraction, 1e-6)))
	return clamp01(minIntensity + (1 - minIntensity) * frac)
end

-- True when the magazine is at or below `threshold` of its capacity. Unknown capacity -> false.
function HudMath.isLowAmmo(mag: any, magMax: any, threshold: number): boolean
	if not isFinite(mag) or not isFinite(magMax) or (magMax :: number) <= 0 then
		return false
	end
	return (mag :: number) <= (magMax :: number) * threshold
end

-- Moves current toward target by at most maxDelta (never overshoots).
function HudMath.approach(current: number, target: number, maxDelta: number): number
	if current < target then
		return math.min(current + maxDelta, target)
	end
	return math.max(current - maxDelta, target)
end

function HudMath.newTrail(fraction: number): TrailState
	return { fill = fraction, trail = fraction, hold = 0, target = fraction }
end

-- One step of the health bar: the fill chases the target; the white trail stays put for cfg.hold seconds after a
-- new hit, then drains down to the fill. Healing snaps the trail to the fill. Returns a new state.
function HudMath.stepTrail(state: TrailState, target: number, dt: number, cfg: TrailConfig): TrailState
	local hold = state.hold
	if target < state.target then
		hold = cfg.hold
	end
	local fill = HudMath.approach(state.fill, target, cfg.fillSpeed * dt)
	local trail = state.trail
	if fill >= trail then
		trail = fill
	elseif hold > 0 then
		hold = if hold - dt < 1e-9 then 0 else hold - dt
	else
		trail = math.max(HudMath.approach(trail, fill, cfg.drainSpeed * dt), fill)
	end
	return { fill = fill, trail = trail, hold = hold, target = target }
end

-- Fit a world rectangle into the unit map square with `padding` (fraction) on every side, keeping the aspect ratio.
function HudMath.fitBounds(minX: number, minZ: number, maxX: number, maxZ: number, padding: number): Fit
	local w = math.max(maxX - minX, 0)
	local h = math.max(maxZ - minZ, 0)
	local usable = 1 - 2 * padding
	local span = math.max(w, h, 1e-3)
	local scale = usable / span
	return {
		scale = scale,
		offU = padding + (usable - w * scale) / 2,
		offV = padding + (usable - h * scale) / 2,
	}
end

-- World (x, z) -> map (u, v).
function HudMath.project(fit: Fit, minX: number, minZ: number, x: number, z: number): (number, number)
	return fit.offU + (x - minX) * fit.scale, fit.offV + (z - minZ) * fit.scale
end

-- Studs -> map fraction.
function HudMath.studsToMap(fit: Fit, studs: number): number
	return studs * fit.scale
end

function HudMath.insideMap(u: number, v: number): boolean
	return u >= 0 and u <= 1 and v >= 0 and v <= 1
end

-- UI rotation (degrees, clockwise) of an arrow that points up at 0, for a world look direction (lx, lz).
-- North (-Z) = 0, east (+X) = 90. A zero vector gives 0.
function HudMath.headingDegrees(lx: number, lz: number): number
	if math.abs(lx) < 1e-6 and math.abs(lz) < 1e-6 then
		return 0
	end
	return math.deg(math.atan2(lx, -lz))
end

-- UI rotation (degrees, clockwise) of a rectangle whose local +X axis points along world (rx, rz).
function HudMath.rectRotationDegrees(rx: number, rz: number): number
	if math.abs(rx) < 1e-6 and math.abs(rz) < 1e-6 then
		return 0
	end
	return math.deg(math.atan2(rz, rx))
end

return table.freeze(HudMath)
