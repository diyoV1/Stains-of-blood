--!strict
-- MenuState: local-only settings store. NOT saved between sessions (limitation until a data step exists).
-- Values are validated by the pure MenuSettings module on every write.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MenuSettings = require(Shared:WaitForChild("MenuSettings"))
local Signal = require(Shared:WaitForChild("Signal"))

local current: MenuSettings.Settings = MenuSettings.defaults()
local changed = Signal.new()

local MenuState = {}
MenuState.changed = changed

function MenuState.get(): MenuSettings.Settings
	return {
		volume = current.volume,
		effects = current.effects,
		uiSize = current.uiSize,
		sprintMode = current.sprintMode,
	}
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
	local level: number? = nil
	pcall(function()
		level = (UserSettings():GetService("UserGameSettings") :: any).SavedQualityLevel.Value
	end)
	return MenuSettings.effectDensity(current.effects, level)
end

return MenuState
