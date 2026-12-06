--!strict
-- Client-side tunables and placeholders for the main menu. All values are [ROBLOX] presentation choices
-- (approved wireframe 2026-12-01); none are BO3 research values, so there are no research citations.

local MenuConfig = {}

-- Placeholder sound ids. Empty = silent. Third-party/licensed ids need owner approval (content-pipeline rule),
-- then are pasted here and nowhere else.
MenuConfig.SOUND_IDS = {
	whoosh = "rbxassetid://9120742716", -- button ignite (hover / gamepad select)
	thud = "rbxassetid://9118598240", -- button press
	sweep = "rbxassetid://9126229255", -- fire-sweep transition
	ambience = "rbxassetid://9114574159", -- looping dark wind under the menu (ProSoundEffects "Ghost Wind")
} :: { [string]: string }
MenuConfig.SOUND_BASE_VOLUME = { whoosh = 0.6, thud = 0.9, sweep = 0.9, ambience = 0.5 } :: { [string]: number }

-- Built-in Roblox client textures only (no uploaded assets).
MenuConfig.TEX_SPARKS = "rbxasset://textures/particles/sparkles_main.dds"
MenuConfig.TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"

MenuConfig.VERSION_TEXT = "v0.1"
MenuConfig.TITLE_TEXT = "STAINS OF BLOOD"

-- 3D backdrop: far from the play area (horizontal offset, above the fall-destroy height).
MenuConfig.SCENE_ORIGIN = Vector3.new(20000, 300, 0)
MenuConfig.CAMERA_FOV = 60
MenuConfig.CAMERA_DRIFT_SPEED = 1 -- multiplier on the slow drift

-- Particle rates at density 1 (scaled by MenuSettings.effectDensity). Hard caps keep the menu cheap.
MenuConfig.BARREL_EMBER_RATE = 16
MenuConfig.BARREL_SMOKE_RATE = 4
MenuConfig.AIR_EMBER_RATE = 14
MenuConfig.FIRE_SIZE = 6
MenuConfig.LIGHT_BASE_BRIGHTNESS = 2.6
MenuConfig.LIGHT_FLICKER = 1.2
MenuConfig.LIGHT_RANGE = 34

-- 2D effects
MenuConfig.TITLE_EMBER_RATE = 9 -- falling sparks per second at density 1
MenuConfig.TITLE_EMBER_MAX_LIVE = 24
MenuConfig.BUTTON_BURST_COUNT = 7 -- sparks per ignite at density 1
MenuConfig.GRAIN_COUNT = 36 -- noise specks at density 1
MenuConfig.GRAIN_INTERVAL = 0.09 -- seconds between grain reshuffles
MenuConfig.SCRATCH_COUNT = 3

-- Layout (scale). Touch devices get bigger targets.
MenuConfig.TOUCH_BUTTON_MULTIPLIER = 1.3
MenuConfig.PLAY_SIZE = Vector2.new(0.24, 0.1)
MenuConfig.SETTINGS_SIZE = Vector2.new(0.19, 0.08)

-- Transition
MenuConfig.SWEEP_TIME = 1.1
MenuConfig.FADE_OUT_TIME = 0.6
MenuConfig.PANEL_SLIDE_TIME = 0.35

-- Palette
MenuConfig.COLOR_CHAR = Color3.fromRGB(24, 19, 19)
MenuConfig.COLOR_ASH = Color3.fromRGB(150, 128, 118) -- idle text
MenuConfig.COLOR_BLOOD = Color3.fromRGB(120, 16, 16)
MenuConfig.COLOR_EMBER = Color3.fromRGB(255, 120, 30)
MenuConfig.COLOR_FLASH = Color3.fromRGB(255, 240, 190)

return MenuConfig
