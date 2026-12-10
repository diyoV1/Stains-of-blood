--!strict
-- MenuSettings: pure value rules for the main-menu settings (no Roblox APIs, runs under Lune).
-- Presentation-only tunables, [ROBLOX] design choices, not BO3 research values.

export type EffectsQuality = "Low" | "Medium" | "High"
export type UiSize = "Small" | "Normal" | "Large"
export type SprintMode = "Hold" | "Toggle" | "Auto"
export type Blood = "Off" | "Reduced" | "Full"
export type OnOff = "On" | "Off"
export type PeekMode = "Hold" | "Toggle"
-- Run item 5: sensitivity (mouse multiplier), fov (degrees, base camera), blood (Blood & effects, item 8), hitStop (kill
-- camera kick / hit-stop, item 8). Graphics quality = `effects` (Low / Medium / High).
export type Settings = {
	volume: number,
	effects: EffectsQuality,
	uiSize: UiSize,
	sprintMode: SprintMode,
	sensitivity: number,
	fov: number,
	blood: Blood,
	hitStop: OnOff,
	aimAssist: OnOff, -- 2026-12-05 controller / touch aim assist (AimAssistConfig)
	peekMode: PeekMode, -- D-049: shoulder peek Q / E held or toggled
	reduceMotion: OnOff, -- D-132: "On" = no camera bob / tilt / shakes
	subtitleSize: UiSize, -- D-132: story lines
	crosshair: string, -- D-132: CROSSHAIR_OPTIONS
	colorBlind: OnOff, -- D-132: blue / orange instead of red / green cues
	touchSize: UiSize, -- D-132: on-screen buttons on phones
	keys: { [string]: string }, -- 2026-12-05 rebindable keys (KeybindConfig: action id -> Enum.KeyCode name)
}

local MenuSettings = {}

-- 2026-12-05: keybind rules (KeybindConfig) are handed in at startup, because shared modules do not require each
-- other (Lune and Roblox resolve paths differently). Client MenuState, server SettingsService and the tests call it.
type Keybinds = { defaults: () -> { [string]: string }, normalize: (raw: any) -> { [string]: string } }
local keybinds: Keybinds? = nil
function MenuSettings.useKeybinds(kc: Keybinds)
	keybinds = kc
end

MenuSettings.DEFAULT_VOLUME = 0.8 -- fraction 0..1 — [ROBLOX] presentation
MenuSettings.VOLUME_STEP = 0.1 -- step of the +/- buttons — [ROBLOX] presentation
MenuSettings.EFFECTS_OPTIONS = { "Low", "Medium", "High" } :: { EffectsQuality }
-- Presets are buttons (gamepad and touch friendly), stored as numbers.
MenuSettings.SENSITIVITY_OPTIONS = { "0.5", "0.75", "1", "1.25", "1.5", "2" }
MenuSettings.FOV_OPTIONS = { "70", "80", "90", "100" }
MenuSettings.BLOOD_OPTIONS = { "Off", "Reduced", "Full" } :: { Blood }
MenuSettings.ON_OFF_OPTIONS = { "On", "Off" } :: { OnOff }
MenuSettings.CROSSHAIR_OPTIONS = { "White", "Green", "Cyan", "Yellow", "Pink" }
MenuSettings.DEFAULT_SENSITIVITY = 1
MenuSettings.DEFAULT_FOV = 70 -- must equal MovementConfig.FOV_BASE (camera base); higher values widen the view
MenuSettings.DEFAULT_BLOOD = "Reduced" :: Blood -- FxSettings.DEFAULT_BLOOD (content-rating choice, run item 8)
MenuSettings.SENSITIVITY_RANGE = { 0.2, 3 }
MenuSettings.FOV_RANGE = { 60, 110 }
MenuSettings.UI_SIZE_OPTIONS = { "Small", "Normal", "Large" } :: { UiSize }
MenuSettings.SPRINT_MODE_OPTIONS = { "Hold", "Toggle", "Auto" } :: { SprintMode }
-- "Toggle" — must equal MovementConfig.SPRINT_MODE (checked by tests/unit/MenuSettings.spec.luau) — [ROBLOX] owner choice
MenuSettings.DEFAULT_SPRINT_MODE = "Toggle" :: SprintMode
-- D-049: "Hold" — must equal PeekConfig.MODE (lower case there) — [ROBLOX] owner choice D-042
MenuSettings.PEEK_MODE_OPTIONS = { "Hold", "Toggle" } :: { PeekMode }
MenuSettings.DEFAULT_PEEK_MODE = "Hold" :: PeekMode
-- D-049: saved settings format version (DataStore value `v`) — [ROBLOX]
MenuSettings.SAVE_VERSION = 1

local UI_SCALES: { [string]: number } = { Small = 0.85, Normal = 1, Large = 1.2 } -- [ROBLOX] presentation
local EFFECT_DENSITY: { [string]: number } = { Low = 0.35, Medium = 0.65, High = 1 } -- particle/ember multiplier — [ROBLOX]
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
	if value == "Low" or value == "Medium" then
		return value
	end
	return "High"
end

local function clampNumber(value: any, range: { number }, default: number): number
	local n = if type(value) == "string" then tonumber(value) else value
	if type(n) ~= "number" or n ~= n then
		return default
	end
	return math.clamp(n, range[1], range[2])
end

function MenuSettings.normalizeSensitivity(value: any): number
	return clampNumber(value, MenuSettings.SENSITIVITY_RANGE, MenuSettings.DEFAULT_SENSITIVITY)
end

function MenuSettings.normalizeFov(value: any): number
	return math.round(clampNumber(value, MenuSettings.FOV_RANGE, MenuSettings.DEFAULT_FOV))
end

function MenuSettings.normalizeBlood(value: any): Blood
	if value == "Off" or value == "Reduced" or value == "Full" then
		return value
	end
	return MenuSettings.DEFAULT_BLOOD
end

function MenuSettings.normalizeOnOff(value: any): OnOff
	return if value == "Off" then "Off" else "On"
end

-- D-132: an On / Off setting whose default is Off.
function MenuSettings.normalizeOffOn(value: any): OnOff
	return if value == "On" then "On" else "Off"
end

function MenuSettings.normalizeCrosshair(value: any): string
	return if table.find(MenuSettings.CROSSHAIR_OPTIONS, value) then value else MenuSettings.CROSSHAIR_OPTIONS[1]
end

-- Option label for a stored number (matches the preset strings: 1 -> "1", 0.75 -> "0.75").
function MenuSettings.numberLabel(n: number): string
	if n == math.floor(n) then
		return tostring(math.floor(n))
	end
	return tostring(n)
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

function MenuSettings.normalizePeekMode(value: any): PeekMode
	if value == "Hold" or value == "Toggle" then
		return value
	end
	return MenuSettings.DEFAULT_PEEK_MODE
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
		sensitivity = MenuSettings.DEFAULT_SENSITIVITY,
		fov = MenuSettings.DEFAULT_FOV,
		blood = MenuSettings.DEFAULT_BLOOD,
		hitStop = "On",
		aimAssist = "On",
		peekMode = MenuSettings.DEFAULT_PEEK_MODE,
		reduceMotion = "Off",
		subtitleSize = "Normal",
		crosshair = MenuSettings.CROSSHAIR_OPTIONS[1],
		colorBlind = "Off",
		touchSize = "Normal",
		keys = if keybinds then keybinds.defaults() else {},
	}
end

-- D-049: any value (a client message or a DataStore record) -> a complete, valid Settings table. Only known keys are
-- read; anything wrong falls back to the default. The server runs this on every save, the client on every load.
function MenuSettings.sanitize(raw: any): Settings
	if type(raw) ~= "table" then
		return MenuSettings.defaults()
	end
	local function field(key: string): any
		local ok, v = pcall(function()
			return raw[key]
		end)
		return if ok then v else nil
	end
	return {
		volume = MenuSettings.clampVolume(field("volume")),
		effects = MenuSettings.normalizeEffects(field("effects")),
		uiSize = MenuSettings.normalizeUiSize(field("uiSize")),
		sprintMode = MenuSettings.normalizeSprintMode(field("sprintMode")),
		sensitivity = MenuSettings.normalizeSensitivity(field("sensitivity")),
		fov = MenuSettings.normalizeFov(field("fov")),
		blood = MenuSettings.normalizeBlood(field("blood")),
		hitStop = MenuSettings.normalizeOnOff(field("hitStop")),
		aimAssist = MenuSettings.normalizeOnOff(field("aimAssist")),
		peekMode = MenuSettings.normalizePeekMode(field("peekMode")),
		reduceMotion = MenuSettings.normalizeOffOn(field("reduceMotion")),
		subtitleSize = MenuSettings.normalizeUiSize(field("subtitleSize")),
		crosshair = MenuSettings.normalizeCrosshair(field("crosshair")),
		colorBlind = MenuSettings.normalizeOffOn(field("colorBlind")),
		touchSize = MenuSettings.normalizeUiSize(field("touchSize")),
		keys = if keybinds then keybinds.normalize(field("keys")) else {},
	}
end

-- D-049: true when two settings tables hold the same values (the server skips a DataStore write when nothing changed).
function MenuSettings.equal(a: Settings, b: Settings): boolean
	for key, value in a :: any do
		local other = (b :: any)[key]
		if type(value) == "table" and type(other) == "table" then
			for k, v in value do
				if other[k] ~= v then
					return false
				end
			end
			for k in other do
				if value[k] == nil then
					return false
				end
			end
		elseif other ~= value then
			return false
		end
	end
	for key in b :: any do
		if (a :: any)[key] == nil then
			return false
		end
	end
	return true
end

return MenuSettings
