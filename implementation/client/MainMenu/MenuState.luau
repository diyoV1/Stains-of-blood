--!strict
-- MenuState: the player's settings. Values are validated by the pure MenuSettings module on every write.
-- D-049: SettingsSync loads the saved copy from the server on join (MenuState.load) and saves every change.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MenuSettings = require(Shared:WaitForChild("MenuSettings"))
local KeybindConfig = require(Shared:WaitForChild("KeybindConfig"))
MenuSettings.useKeybinds(KeybindConfig)
local Signal = require(Shared:WaitForChild("Signal"))
local FxSettings = require(Shared:WaitForChild("FxSettings"))

local current: MenuSettings.Settings = MenuSettings.defaults()
local changed = Signal.new()

-- Run item 5/8: every change is mirrored into FxSettings (blood, effect density, hit-stop) for weapons / zombies / HUD.
local function graphicsLevel(): number?
	local level: number? = nil
	pcall(function()
		level = (UserSettings():GetService("UserGameSettings") :: any).SavedQualityLevel.Value
	end)
	return level
end
local function push()
	FxSettings.set(current.blood, MenuSettings.effectDensity(current.effects, graphicsLevel()), current.hitStop == "On")
	FxSettings.setAccess(current.reduceMotion == "On", current.colorBlind == "On")
end
push()
changed.connect(push)

local MenuState = {}
MenuState.changed = changed

function MenuState.get(): MenuSettings.Settings
	return {
		volume = current.volume,
		effects = current.effects,
		uiSize = current.uiSize,
		sprintMode = current.sprintMode,
		sensitivity = current.sensitivity,
		fov = current.fov,
		blood = current.blood,
		hitStop = current.hitStop,
		aimAssist = current.aimAssist,
		peekMode = current.peekMode,
		reduceMotion = current.reduceMotion,
		subtitleSize = current.subtitleSize,
		crosshair = current.crosshair,
		colorBlind = current.colorBlind,
		touchSize = current.touchSize,
		keys = table.clone(current.keys),
	}
end

-- 2026-12-05 keybinds: bind `keyName` (Enum.KeyCode name) to `actionId`; a key already used elsewhere is swapped.
function MenuState.setKey(actionId: string, keyName: string): boolean
	local nextKeys = KeybindConfig.assign(current.keys, actionId, keyName)
	if nextKeys == nil then
		return false
	end
	current.keys = nextKeys
	changed.fire()
	return true
end

function MenuState.resetKeys()
	current.keys = KeybindConfig.defaults()
	changed.fire()
end

-- The Enum.KeyCode bound to an action (default when unknown).
function MenuState.key(actionId: string): Enum.KeyCode
	local name = current.keys[actionId]
	local a = KeybindConfig.get(actionId)
	local code = (Enum.KeyCode :: any)[name or (a and a.default) or "Unknown"]
	return code or Enum.KeyCode.None
end

-- D-049: replaces every value at once (the saved copy from the server). Fires `changed` once.
function MenuState.load(raw: any)
	current = MenuSettings.sanitize(raw)
	changed.fire()
end

function MenuState.setPeekMode(value: any)
	current.peekMode = MenuSettings.normalizePeekMode(value)
	changed.fire()
end

function MenuState.setSensitivity(value: any)
	current.sensitivity = MenuSettings.normalizeSensitivity(value)
	changed.fire()
end

function MenuState.setFov(value: any)
	current.fov = MenuSettings.normalizeFov(value)
	changed.fire()
end

function MenuState.setBlood(value: any)
	current.blood = MenuSettings.normalizeBlood(value)
	changed.fire()
end

function MenuState.setAimAssist(value: any)
	current.aimAssist = MenuSettings.normalizeOnOff(value)
	changed.fire()
end

-- D-132 comfort / accessibility settings
function MenuState.setReduceMotion(value: any)
	current.reduceMotion = MenuSettings.normalizeOffOn(value)
	changed.fire()
end

function MenuState.setSubtitleSize(value: any)
	current.subtitleSize = MenuSettings.normalizeUiSize(value)
	changed.fire()
end

function MenuState.setCrosshair(value: any)
	current.crosshair = MenuSettings.normalizeCrosshair(value)
	changed.fire()
end

function MenuState.setColorBlind(value: any)
	current.colorBlind = MenuSettings.normalizeOffOn(value)
	changed.fire()
end

function MenuState.setTouchSize(value: any)
	current.touchSize = MenuSettings.normalizeUiSize(value)
	changed.fire()
end

function MenuState.setHitStop(value: any)
	current.hitStop = MenuSettings.normalizeOnOff(value)
	changed.fire()
end

function MenuState.setVolume(value: number)
	current.volume = MenuSettings.clampVolume(value)
	changed.fire()
end

function MenuState.setEffects(value: string)
	current.effects = MenuSettings.normalizeEffects(value)
	changed.fire()
end

function MenuState.setUiSize(value: string)
	current.uiSize = MenuSettings.normalizeUiSize(value)
	changed.fire()
end

function MenuState.setSprintMode(value: string)
	current.sprintMode = MenuSettings.normalizeSprintMode(value)
	changed.fire()
end

-- Particle/ember multiplier from the Effects setting and the player's saved graphics quality.
function MenuState.effectDensity(): number
	return MenuSettings.effectDensity(current.effects, graphicsLevel())
end

return MenuState
