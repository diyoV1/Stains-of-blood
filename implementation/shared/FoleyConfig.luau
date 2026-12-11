--!strict
-- FoleyConfig (D-140): what the story cutscenes sound like. Pure data + rules (no Roblox APIs, Lune-tested).
--   * AMBIENCE: the looping background of each set    * POSE: the sound an actor makes when it takes a pose
--   * FX: sounds on top of the screen effects         * VOICES: who speaks with which text-to-speech voice
-- Every id is Roblox's free licensed library (ProSoundEffects), content/asset-register.md section 8. [ROBLOX] HYPOTHESIS mix.

export type Hit = { ids: { string }, volume: number, low: number, high: number }
export type Loop = { id: string, volume: number, speed: number }
export type Voice = { id: string, pitch: number, speed: number, style: string? } -- style "radio" | "demon" | nil

local FoleyConfig = {}

local function a(n: number): string
	return "rbxassetid://" .. string.format("%d", n)
end

local function hit(volume: number, low: number, high: number, ...: number): Hit
	local ids = {}
	for _, n in { ... } do
		table.insert(ids, a(n))
	end
	return { ids = ids, volume = volume, low = low, high = high }
end

local WIND: Loop = { id = a(9114574159), volume = 0.35, speed = 0.9 }
local FIRE: Loop = { id = a(9112780462), volume = 0.45, speed = 1 }
local CRICKETS: Loop = { id = a(9112764040), volume = 0.22, speed = 1 }
local RUMBLE: Loop = { id = a(9112795583), volume = 0.4, speed = 1 }
local DREAD: Loop = { id = a(9112775901), volume = 0.4, speed = 1 }
local DRIPS: Loop = { id = a(9112893185), volume = 0.3, speed = 1 }
local HUM: Loop = { id = a(9112839511), volume = 0.16, speed = 0.8 }
local WORKS: Loop = { id = a(9112839913), volume = 0.35, speed = 0.9 }
local WAVES: Loop = { id = a(9126201570), volume = 0.5, speed = 1 }

FoleyConfig.AMBIENCE = {
	village = { WIND, CRICKETS },
	ossuary = { DRIPS, RUMBLE },
	road = { WIND, CRICKETS },
	lab = { HUM },
	gate = { WIND, HUM },
	pit = { RUMBLE, DREAD },
	core = { DREAD, HUM },
	depot = { WORKS },
	foundry = { WORKS, FIRE },
	yard = { WIND, WORKS },
	camp = { FIRE, CRICKETS },
	village_dusk = { WIND, FIRE },
	village_red = { DREAD, WIND },
	sea = { WAVES },
	dawn = { WAVES, WIND },
} :: { [string]: { Loop } }

-- Sets with a hard floor: duller steps.
FoleyConfig.INDOOR = { ossuary = true, lab = true, core = true, depot = true, foundry = true } :: { [string]: boolean }
FoleyConfig.STEP_DIRT = hit(0.16, 0.9, 1.15, 9118686201, 9118687051, 9118687058)
FoleyConfig.STEP_FLOOR = hit(0.3, 0.85, 1.05, 9120880067)
FoleyConfig.STEP_FULL = 12 -- studs: full loudness inside this
FoleyConfig.STEP_FAR = 60 -- studs: silent past this

-- Sounds when a pose starts. MONSTER_POSE wins for actors that are not human.
FoleyConfig.POSE = {
	fall = hit(0.7, 0.95, 1.05, 9113480915, 9113481839),
	kneel = hit(0.4, 0.95, 1.1, 9113823745, 9113824230),
	sit = hit(0.25, 0.95, 1.1, 9113822958),
	stagger = hit(0.6, 0.95, 1.05, 9114029789, 9114029889),
	cower = hit(0.5, 0.95, 1.05, 9125572450, 9125572759),
	aim = hit(0.4, 0.95, 1.05, 9114725075),
	zombie = hit(0.7, 0.9, 1, 9125467848),
	lunge = hit(0.8, 0.9, 1.05, 9125475729),
	raise = hit(0.2, 0.95, 1.1, 9113823418),
	point = hit(0.2, 0.95, 1.1, 9113823418),
} :: { [string]: Hit }
FoleyConfig.MONSTER_POSE = {
	fall = hit(0.8, 0.7, 0.8, 9113480915),
	stagger = hit(0.8, 0.8, 0.95, 9113980319),
	raise = hit(0.8, 0.8, 0.9, 9116303194),
} :: { [string]: Hit }

-- Sounds on top of the screen effects (music stings are MusicConfig.SFX).
FoleyConfig.FX = {
	ring = hit(0.7, 1, 1, 9117306635),
	alarm = hit(0.45, 1, 1, 9119661709),
	burst = hit(0.8, 0.9, 1.05, 9119558965, 9119560180),
	impact = hit(0.7, 0.95, 1.05, 9114788747),
	shake = hit(0.5, 0.95, 1.05, 9120018172, 9120018216),
} :: { [string]: Hit }

-- Roblox text-to-speech voices (AudioTextToSpeech.VoiceId).
FoleyConfig.VOICES = {
	[""] = { id = "1", pitch = -3, speed = 0.95 },
	["ABBOT VEY"] = { id = "1", pitch = -6, speed = 0.9 },
	["BROTHER TOMAS"] = { id = "7", pitch = -1, speed = 1 },
	CHILD = { id = "4", pitch = 6, speed = 1.05 },
	DIEGO = { id = "5", pitch = 1, speed = 1.1 },
	["DR. VASK"] = { id = "1", pitch = 0, speed = 0.95 },
	ELIAS = { id = "3", pitch = 2, speed = 1 },
	MARTA = { id = "8", pitch = -1, speed = 1 },
	["OLD JONAS"] = { id = "7", pitch = -5, speed = 0.9 },
	["PA SYSTEM"] = { id = "6", pitch = 0, speed = 1, style = "radio" },
	RUTH = { id = "2", pitch = -1, speed = 1 },
	SCIENTIST = { id = "3", pitch = 0, speed = 1.1 },
	SOLDIER = { id = "5", pitch = -2, speed = 1.1 },
	["THE COLLECTOR"] = { id = "1", pitch = -10, speed = 0.8, style = "demon" },
	["THE CONDUCTOR"] = { id = "3", pitch = -9, speed = 0.8, style = "demon" },
	["THE HEART"] = { id = "2", pitch = -10, speed = 0.75, style = "demon" },
	["THE RADIO"] = { id = "6", pitch = -1, speed = 1, style = "radio" },
	["UNKNOWN NUMBER"] = { id = "1", pitch = -8, speed = 0.85, style = "radio" },
	WREN = { id = "4", pitch = 3, speed = 1.05 },
	["{squad1}"] = { id = "3", pitch = -2, speed = 1 },
	["{squad2}"] = { id = "2", pitch = -1, speed = 1 },
	["{squad3}"] = { id = "5", pitch = 1, speed = 1.05 },
	["{squad4}"] = { id = "4", pitch = 2, speed = 1 },
} :: { [string]: Voice }

FoleyConfig.VOICE_VOLUME = 1.6
FoleyConfig.VOICE_MAX = 300 -- characters the engine speaks at once
-- The engine allows 1 + 6 x players requests a minute for the whole server: each client keeps to its own share.
FoleyConfig.VOICE_BUDGET = 6
FoleyConfig.VOICE_REFILL = 0.1 -- requests a second
FoleyConfig.VOICE_SAVE = 2 -- with this few left, only the longer lines speak
FoleyConfig.VOICE_LONG = 2 -- seconds: a "longer" line

-- pure rules -----------------------------------------------------------------------------------------------------

local Logic = {}
FoleyConfig.Logic = Logic

function Logic.ambience(set: string): { Loop }
	return FoleyConfig.AMBIENCE[set] or {}
end

function Logic.step(set: string): Hit
	return if FoleyConfig.INDOOR[set] then FoleyConfig.STEP_FLOOR else FoleyConfig.STEP_DIRT
end

function Logic.pose(pose: string, monster: boolean): Hit?
	return (if monster then FoleyConfig.MONSTER_POSE[pose] else nil) or FoleyConfig.POSE[pose]
end

-- Which footfall of a walk we are on (the legs swing as sin(9 * time): one footfall every half turn).
function Logic.footfall(elapsed: number): number
	return math.floor(elapsed * 9 / math.pi)
end

-- How loud something is at a distance (1 near, 0 far).
function Logic.near(dist: number): number
	local k = (FoleyConfig.STEP_FAR - dist) / (FoleyConfig.STEP_FAR - FoleyConfig.STEP_FULL)
	return math.clamp(k, 0, 1)
end

function Logic.voice(who: string): Voice
	return FoleyConfig.VOICES[who] or FoleyConfig.VOICES[""]
end

-- What the voice reads: no dots to spell out, no shouted capitals (read as letters), never past the engine's limit.
function Logic.spoken(text: string): string
	local s = string.gsub(text, "%.%.%.+", ", ")
	s = string.gsub(s, "%u%u+", function(w: string): string
		return string.sub(w, 1, 1) .. string.lower(string.sub(w, 2))
	end)
	s = string.gsub(s, "^[%s,]+", "")
	return string.sub(s, 1, FoleyConfig.VOICE_MAX)
end

-- May this line spend a voice request now? tokens: requests left, seconds: how long the line stays up.
function Logic.maySpeak(tokens: number, seconds: number): boolean
	if tokens < 1 then
		return false
	end
	return tokens > FoleyConfig.VOICE_SAVE or seconds >= FoleyConfig.VOICE_LONG
end

-- How fast to play a recording so it ends with its subtitle.
function Logic.fit(length: number, seconds: number): number
	if length <= 0 or seconds <= 0 then
		return 1
	end
	return math.clamp(length / (seconds + 0.4), 1, 1.3)
end

return FoleyConfig
