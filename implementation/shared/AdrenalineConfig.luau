--!strict
-- AdrenalineConfig: Adrenaline Shot tunables (architecture/adrenaline.md, D-021). Original consumable, not BO3 research:
-- every value is [ROBLOX] HYPOTHESIS tuning. Pure data, deeply frozen. Units: seconds, health points, multipliers.

export type AdrenalineConfig = {
	REMOTES_FOLDER: string,
	-- rules (server)
	HEAL: number,
	INJECT_TIME: number,
	BOOST_TIME: number,
	BOOST_SPEED_MULT: number,
	BOOST_STAMINA_MULT: number,
	CRASH_TIME: number,
	CRASH_SPEED_MULT: number,
	COOLDOWN: number,
	MAX_CARRIED: number,
	START_COUNT: number,
	USE_MIN_INTERVAL: number,
	-- input (client)
	KEY: string,
	GAMEPAD_KEY: string,
	-- presentation (client)
	FOV_PUSH: number,
	BOOST_SATURATION: number,
	BOOST_CONTRAST: number,
	CRASH_SATURATION: number,
	PULSE_BPM: number,
	PULSE_BRIGHTNESS: number,
	PULSE_TINT: { number },
	FX_BLEND_TIME: number,
	SOUND_INJECT: string,
	SOUND_HEARTBEAT: string,
}

local AdrenalineConfig: AdrenalineConfig = {
	REMOTES_FOLDER = "AdrenalineRemotes", -- [ROBLOX] naming

	-- 50 health (of 100) — [ROBLOX] HYPOTHESIS: healed instantly on use, capped at MaxHealth
	HEAL = 50,
	-- 0.5 s — [ROBLOX] HYPOTHESIS: inject motion; no shooting meanwhile
	INJECT_TIME = 0.5,
	-- 5 s — [ROBLOX] HYPOTHESIS
	BOOST_TIME = 5,
	-- 1.2 x — [ROBLOX] HYPOTHESIS: walk / sprint / tac sprint all scale (MoveSpeedMult)
	BOOST_SPEED_MULT = 1.2,
	-- 1.5 x — [ROBLOX] HYPOTHESIS: max stamina (MoveStaminaMult); the client also refills stamina when the boost starts
	BOOST_STAMINA_MULT = 1.5,
	-- 2.5 s — [ROBLOX] HYPOTHESIS
	CRASH_TIME = 2.5,
	-- 0.85 x — [ROBLOX] HYPOTHESIS: "slightly slower"
	CRASH_SPEED_MULT = 0.85,
	-- 15 s — [ROBLOX] HYPOTHESIS: from one use to the next (longer than inject + boost + crash = 8 s)
	COOLDOWN = 15,
	-- 2 — [ROBLOX] HYPOTHESIS
	MAX_CARRIED = 2,
	-- 2 — [ROBLOX] HYPOTHESIS: given on every spawn until pickups / a shop exist
	START_COUNT = 2,
	-- 0.2 s — [ROBLOX] HYPOTHESIS: server rate limit on UseAdrenaline
	USE_MIN_INTERVAL = 0.2,

	KEY = "G", -- Enum.KeyCode name — owner request
	GAMEPAD_KEY = "DPadLeft", -- gap step 25: D-pad up is Wrath -- Enum.KeyCode name — [ROBLOX]

	-- 6 deg — [ROBLOX] HYPOTHESIS: extra FOV during the boost
	FOV_PUSH = 6,
	-- +0.35 — [ROBLOX] HYPOTHESIS: ColorCorrection saturation during the boost ("sharper colours")
	BOOST_SATURATION = 0.35,
	-- +0.12 — [ROBLOX] HYPOTHESIS
	BOOST_CONTRAST = 0.12,
	-- -0.25 — [ROBLOX] HYPOTHESIS: washed-out colours during the crash
	CRASH_SATURATION = -0.25,
	-- 110 bpm — [ROBLOX] HYPOTHESIS: heartbeat screen pulse rate
	PULSE_BPM = 110,
	-- 0.08 — [ROBLOX] HYPOTHESIS: brightness added on each beat
	PULSE_BRIGHTNESS = 0.08,
	-- slight red tint at the peak of a beat (RGB) — [ROBLOX] art direction
	PULSE_TINT = { 255, 225, 225 },
	-- 0.3 s — [ROBLOX] HYPOTHESIS: blend in / out of the colour changes
	FX_BLEND_TIME = 0.3,
	-- empty slots until audio is approved (content-pipeline)
	SOUND_INJECT = "rbxassetid://9117895522", -- ProSoundEffects pressure hiss
	SOUND_HEARTBEAT = "rbxassetid://9113042060", -- ProSoundEffects low thump
}

local function deepFreeze<T>(value: T): T
	if type(value) == "table" and not table.isfrozen(value) then
		for _, child in value :: any do
			deepFreeze(child)
		end
		table.freeze(value :: any)
	end
	return value
end

return deepFreeze(AdrenalineConfig)
