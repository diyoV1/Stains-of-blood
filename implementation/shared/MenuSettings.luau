--!strict
-- MenuSettings: pure value rules for the main-menu settings (no Roblox APIs, runs under Lune).
-- Presentation-only tunables, [ROBLOX] design choices, not BO3 research values.

export type EffectsQuality = "Low" | "High"
export type UiSize = "Small" | "Normal" | "Large"
export type SprintMode = "Hold" | "Toggle" | "Auto"
export type Settings = { volume: number, effects: EffectsQuality, uiSize: UiSize, sprintMode: SprintMode }

local MenuSettings = {}

MenuSettings.DEFAULT_VOLUME = 0.8 -- fraction 0..1 — [ROBLOX] presentation
MenuSettings.VOLUME_STEP = 0.1 -- step of the +/- buttons — [ROBLOX] presentation
MenuSettings.EFFECTS_OPTIONS = { "Low", "High" } :: { EffectsQuality }
MenuSettings.UI_SIZE_OPTIONS = { "Small", "Normal", "Large" } :: { UiSize }
MenuSettings.SPRINT_MODE_OPTIONS = { "Hold", "Toggle", "Auto" } :: { SprintMode }
-- "Toggle" — must equal MovementConfig.SPRINT_MODE (checked by tests/unit/MenuSettings.spec.luau) — [ROBLOX] owner choice
MenuSettings.DEFAULT_SPRINT_MODE = "Toggle" :: SprintMode

local UI_SCALES: { [string]: number } = { Small = 0.85, Normal = 1, Large = 1.2 } -- [ROBLOX] presentation
local EFFECT_DENSITY: { [string]: number } = { Low = 0.35, High = 1 } -- particle/ember multiplier — [ROBLOX]
local LOW_GRAPHICS_LEVEL_MAX = 3 -- SavedQualityLevel 1..3 counts as low graphics — [ROBLOX]
local LOW_GRAPHICS_MULTIPLIER = 0.5 -- extra multiplier on low graphics — [ROBLOX]

function MenuSettings.clampVolume(value: any): number
	if type(value) ~= "number" or value ~= value then
		return MenuSettings.DEFAULT_VOLUME
	end
	local v = math.clamp(value, 0, 1)
	return math.round(v * 100) / 100
end

function MenuSettings.stepVolume(value: number, direction: number): number
	local step = if direction >= 0 then MenuSettings.VOLUME_STEP else -MenuSettings.VOLUME_STEP
	return MenuSettings.clampVolume(MenuSettings.clampVolume(value) + step)
end

function MenuSettings.volumeFromFraction(fraction: number): number
	return MenuSettings.clampVolume(fraction)
end

function MenuSettings.normalizeEffects(value: any): EffectsQuality
	if value == "Low" then
		return "Low"
	end
	return "High"
end

function MenuSettings.normalizeUiSize(value: any): UiSize
	if value == "Small" or value == "Large" then
		return value
	end
	return "Normal"
end

function MenuSettings.normalizeSprintMode(value: any): SprintMode
	if value == "Hold" or value == "Toggle" or value == "Auto" then
		return value
	end
	return MenuSettings.DEFAULT_SPRINT_MODE
end

function MenuSettings.uiScale(size: any): number
	return UI_SCALES[MenuSettings.normalizeUiSize(size)]
end

-- graphicsLevel: UserGameSettings.SavedQualityLevel.Value (0 = automatic, 1..10); nil/0 = no penalty.
function MenuSettings.effectDensity(effects: any, graphicsLevel: number?): number
	local density = EFFECT_DENSITY[MenuSettings.normalizeEffects(effects)]
	if graphicsLevel ~= nil and graphicsLevel >= 1 and graphicsLevel <= LOW_GRAPHICS_LEVEL_MAX then
		density *= LOW_GRAPHICS_MULTIPLIER
	end
	return density
end

function MenuSettings.defaults(): Settings
	return {
		volume = MenuSettings.DEFAULT_VOLUME,
		effects = "High",
		uiSize = "Normal",
		sprintMode = MenuSettings.DEFAULT_SPRINT_MODE,
	}
end

return MenuSettings
