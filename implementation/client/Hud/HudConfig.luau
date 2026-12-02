--!strict
-- Client-side tunables for the in-game HUD. All values are [ROBLOX] presentation choices (layout approved by the
-- owner 2026-12-01); none are BO3 research values, so there are no research citations.

local HudConfig = {}

-- Hook with the main menu: MenuController sets this attribute on the LocalPlayer (true while the menu is up).
HudConfig.MENU_ATTRIBUTE = "MenuOpen"

-- Replicated state read by the HUD (architecture/networking.md). Missing values show "—" / 0 as specified.
HudConfig.GAME_STATE_NAME = "GameState" -- instance in ReplicatedStorage
HudConfig.ROUND_ATTRIBUTE = "Round"
HudConfig.POINTS_ATTRIBUTE = "Points"
HudConfig.WEAPON_NAME_ATTRIBUTE = "WeaponName"
HudConfig.AMMO_MAG_ATTRIBUTE = "AmmoMag"
HudConfig.AMMO_RESERVE_ATTRIBUTE = "AmmoReserve"
HudConfig.AMMO_MAG_MAX_ATTRIBUTE = "AmmoMagMax" -- optional; if absent the highest mag seen per weapon is used
HudConfig.MISSING_TEXT = "—"

-- Colours (dark, gritty, fire and blood)
HudConfig.COLOR_BLOOD = Color3.fromRGB(176, 18, 18)
HudConfig.COLOR_BLOOD_BRIGHT = Color3.fromRGB(235, 40, 30)
HudConfig.COLOR_EMBER = Color3.fromRGB(255, 120, 30)
HudConfig.COLOR_BONE = Color3.fromRGB(232, 222, 205)
HudConfig.COLOR_ASH = Color3.fromRGB(150, 138, 128)
HudConfig.COLOR_PANEL = Color3.fromRGB(14, 8, 8)
HudConfig.COLOR_GOLD = Color3.fromRGB(240, 190, 80)
-- Run item 5: radiation accent (cyan-green) for adrenaline, hazards and "power" cues; hot orange for fire
HudConfig.COLOR_RAD = Color3.fromRGB(70, 235, 175)
HudConfig.COLOR_RAD_DIM = Color3.fromRGB(28, 92, 70)
HudConfig.COLOR_FIRE = Color3.fromRGB(255, 96, 24)

-- Safe-area padding (fraction of the screen) and touch scaling
HudConfig.MARGIN = 0.012
HudConfig.TOUCH_SCALE = 0.8 -- panels shrink to this on touch-only devices

-- Minimap
HudConfig.MINIMAP_SIZE_Y = 0.24 -- square, fraction of screen height (PC)
HudConfig.MINIMAP_TOUCH_SIZE_Y = 0.2
HudConfig.MINIMAP_PADDING = 0.08 -- fraction of the square left empty around the map shape
HudConfig.MINIMAP_UPDATE_INTERVAL = 0.1 -- 10 Hz
HudConfig.MINIMAP_MAX_ZOMBIE_DOTS = 40
HudConfig.MINIMAP_DOT_SIZE = 0.045 -- fraction of the square
HudConfig.MINIMAP_ARROW_SIZE = 0.1
HudConfig.MINIMAP_RETRY_INTERVAL = 1 -- seconds between attempts to find the map markers
HudConfig.MINIMAP_MAX_RETRIES = 60
HudConfig.MAP_FOLDER_NAME = "Map"
HudConfig.ZOMBIE_FOLDER_NAME = "Zombies"
HudConfig.TAG_ZONE = "Zone" -- architecture/map-markers.md section 3.1
HudConfig.TAG_DOOR = "Door" -- section 3.4
HudConfig.DEAD_ATTRIBUTE = "Dead"
HudConfig.DOOR_OPEN_ATTRIBUTE = "IsOpen"

-- Round banner
HudConfig.ROUND_BURN_OUT = 0.25
HudConfig.ROUND_BURN_IN = 0.45
HudConfig.SHAKE_TIME = 0.35
HudConfig.SHAKE_PIXELS = 6 -- thin detail, pixels at density 1

-- Crosshair, hit marker, point popups
HudConfig.HITMARKER_TIME = 0.18
HudConfig.POPUP_TIME = 0.9
HudConfig.POPUP_RISE = 0.07 -- fraction of screen height
HudConfig.POPUP_MAX_LIVE = 10
HudConfig.POPUP_HEADSHOT_SCALE = 1.5

-- Health bar (HudMath.stepTrail)
HudConfig.HEALTH_TRAIL = { hold = 0.45, fillSpeed = 3, drainSpeed = 0.4 }
HudConfig.HEALTH_LOW_FRACTION = 0.3

-- Damage vignette (HudMath.damageIntensity)
HudConfig.VIGNETTE_MIN_INTENSITY = 0.3
HudConfig.VIGNETTE_FULL_AT_FRACTION = 0.5 -- a hit this big (of max health) gives full strength
HudConfig.VIGNETTE_MAX_OPACITY = 0.85
HudConfig.VIGNETTE_FADE_TIME = 1.1

-- Gun panel
HudConfig.LOW_AMMO_FRACTION = 0.25
HudConfig.LOW_AMMO_PULSE_TIME = 0.35

return HudConfig
