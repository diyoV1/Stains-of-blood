--!strict
-- SoundConfig (run items 4 + 8): every game sound id in one place, plus the mix (volume, random pitch / volume spread).
-- 2026-12-06: ids come from Roblox's free licensed sound library (Creator Store audio by ProSoundEffects, free for any
-- Roblox experience; content/asset-register.md section 8). Each pick was measured in Studio (one clean burst, attack,
-- length). An empty id plays nothing. Pure data + pure helpers (Lune-tested). [ROBLOX] HYPOTHESIS mix values.
--
-- Weapon sound sets: each gun names a SOUND_SET (WeaponConfig). A set only lists what is specific to that class; anything
-- missing falls back to SHARED (e.g. one empty click for every gun).
--   FIRE              close shot (the punchy part), 3D at the muzzle
--   FIRE_TAIL         outdoor tail / echo (long), FIRE_TAIL_INDOOR short slap-back used when a roof is above the shooter
--   MAG_OUT / MAG_IN  reload stages; BOLT = slide / charging handle / pump (empty reloads; pump after every shotgun shot)
--   RAISE             switch / raise; DRY = empty click; SHELL = casing hitting the floor (played with a delay)

export type Mix = { volume: number, pitchVar: number, volumeVar: number, delay: number? }

local SoundConfig = {}

local SLOTS = {
	"FIRE",
	"FIRE_TAIL",
	"FIRE_TAIL_INDOOR",
	"MAG_OUT",
	"MAG_IN",
	"BOLT",
	"RAISE",
	"DRY",
	"SHELL",
	"ADS_IN",
	"ADS_OUT",
	"HIT",
	"HEADSHOT",
	"KILL",
	"HEADSHOT_KILL",
}
SoundConfig.SLOTS = SLOTS

-- Shared fallbacks for every gun.
SoundConfig.SHARED = {
	FIRE = "rbxassetid://9114727268",
	FIRE_TAIL = "rbxassetid://9114698092",
	FIRE_TAIL_INDOOR = "rbxassetid://9114691035",
	MAG_OUT = "rbxassetid://9113104337", -- key mag_out
	MAG_IN = "rbxassetid://9113104208", -- key mag_in
	BOLT = "rbxassetid://9116357621", -- key bolt
	RAISE = "rbxassetid://9114702107", -- key weapon_raise
	DRY = "rbxassetid://9119717523", -- key empty_click
	SHELL = "rbxassetid://9113631209", -- key shell_brass
	ADS_IN = "",
	ADS_OUT = "",
	HIT = "rbxassetid://9119717529", -- body hit marker tick
	HEADSHOT = "rbxassetid://9114788607", -- headshot marker tick
	KILL = "rbxassetid://9118598240", -- key kill_thump: short soft low thump on any kill
	HEADSHOT_KILL = "rbxassetid://9114788747", -- key headshot_kill: distinct wet crack on a headshot kill
}

-- Per class (keys pistol_fire_close, pistol_fire_tail, ...). Fill only what differs from SHARED.
SoundConfig.WEAPON_SETS = {
	pistol = { FIRE = "rbxassetid://9118164105", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "" },
	smg = { FIRE = "rbxassetid://9114729252", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "" },
	rifle = { FIRE = "rbxassetid://9114727268", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "" },
	shotgun = {
		FIRE = "rbxassetid://9112910526",
		FIRE_TAIL = "",
		FIRE_TAIL_INDOOR = "",
		MAG_IN = "rbxassetid://9117396156",
		BOLT = "rbxassetid://9116357355",
		SHELL = "rbxassetid://9113631717",
	}, -- shell_insert, pump, shell_shotgun
	lmg = { FIRE = "rbxassetid://9116335315", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "" },
	sniper = {
		FIRE = "rbxassetid://9113177786",
		FIRE_TAIL = "",
		FIRE_TAIL_INDOOR = "",
		BOLT = "rbxassetid://9116357355",
	},
	heavy = { FIRE = "rbxassetid://9114727096", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "", RAISE = "" }, -- RAISE = motor spin-up
	-- D-039 asset drop
	suppressed = { FIRE = "rbxassetid://9119135796", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "rbxassetid://9117396156" }, -- quiet thump, short tail
	launcher = {
		FIRE = "rbxassetid://9126229255",
		FIRE_TAIL = "",
		FIRE_TAIL_INDOOR = "",
		MAG_IN = "rbxassetid://9113104176",
	}, -- rocket whoosh; MAG_IN = rocket loaded
	melee = {
		FIRE = "rbxassetid://9120742716",
		FIRE_TAIL = "",
		FIRE_TAIL_INDOOR = "",
		RAISE = "rbxassetid://9114701864",
		HIT = "rbxassetid://9118167124",
	}, -- FIRE = blade swing; RAISE = unsheathe
	energy = {
		FIRE = "rbxassetid://9118792325",
		FIRE_TAIL = "",
		FIRE_TAIL_INDOOR = "",
		MAG_IN = "rbxassetid://9119717529",
	}, -- laser zap; MAG_IN = cell click
}

-- Bullet impacts by surface (WeaponFxClient picks the surface from the hit material).
SoundConfig.IMPACT = {
	flesh = "rbxassetid://9118167124", -- impact_flesh
	concrete = "rbxassetid://9113632382", -- impact_concrete
	metal = "rbxassetid://9116684830", -- impact_metal
	wood = "rbxassetid://9120962232", -- impact_wood
	dirt = "rbxassetid://9118598279", -- falls back to concrete when empty
}

-- Player / zombie / UI one-shots.
SoundConfig.MISC = {
	PLAYER_HURT = "rbxassetid://9120417632", -- player_hurt
	ZOMBIE_GROAN = "rbxassetid://9125467848",
	ZOMBIE_ATTACK = "rbxassetid://9125475729",
	UI_CLICK = "rbxassetid://9119717523",
	UI_HOVER = "rbxassetid://9113880475",
	UI_PURCHASE = "rbxassetid://9113728625",
	ROUND_START = "rbxassetid://9113803541",
	GAME_OVER = "rbxassetid://9114630822",
	-- D-039 asset drop
	EXPLOSION = "rbxassetid://9116973611", -- explosion_close: rocket blast (3D at the blast)
	BOSS_ROAR = "rbxassetid://9116302511", -- boss_roar: boss spawn / phase change
	BOSS_SLAM = "rbxassetid://9120900126", -- boss_slam: ground slam impact
	VICTORY = "rbxassetid://9125641284", -- victory_sting: boss killed, game won
	BOX_OPEN = "rbxassetid://9120872602", -- box_open: Reliquary lid + cycling
	BOX_JINGLE = "rbxassetid://9117040377", -- box_jingle: weapon cycling loop
	BOX_MOVE = "rbxassetid://9125805579", -- box_move: box leaves
	FORGE_RUN = "rbxassetid://9125698754", -- forge_run: Blood Forge machine running
	-- D-133 (all ProSoundEffects from the Creator Store, content/asset-register.md section 8)
	HOUND_GROWL = "rbxassetid://9113137533", -- dog-like snarl and panting (a random slice is played)
	POWERUP = "rbxassetid://9114369623", -- fairy dust chime: a power-up picked up
	PERK_DRINK = "rbxassetid://9114172109", -- gulping
	DOOR_OPEN = "rbxassetid://9114496277", -- wood creaks and groans
	POWER_ON = "rbxassetid://9117888279", -- power-up thump, hum and wind-up
	TRAP_ZAP = "rbxassetid://9118792325", -- laser zap, slowed and looped
	DOLL_WAIL = "rbxassetid://9117044359", -- wind-up music box (a public-domain tune), slowed down
	-- D-137 (ProSoundEffects)
	TURRET_SHOT = "rbxassetid://9116335315", -- the LMG shot
	GATE = "rbxassetid://9125989548", -- spirit whoosh, low airy growl
	SPRING = "rbxassetid://9120710896", -- fast airy whomp
	AMBIENCE = "rbxassetid://9114574159", -- "Ghost Wind": quiet loop under every zombie map
}

-- D-133: map sound markers (Workspace.Map.Sounds parts, attribute SoundCue) -> what plays there. `every` = seconds
-- between one-shots (min, max) for the ones that do not loop; `cue` "round" = once at each round start.
SoundConfig.CUES = {
	wind_graveyard_loop = { id = "rbxassetid://9114574159", pitch = 1 },
	iron_gate_creak_random = { id = "rbxassetid://9114496277", pitch = 1.1, every = { 18, 45 } },
	organ_drone_low_loop = { id = "rbxassetid://9119386571", pitch = 0.6 },
	choir_whisper_loop = { id = "rbxassetid://9114170124", pitch = 0.8 },
	deep_breathing_well_loop = { id = "rbxassetid://9120494643", pitch = 0.8 },
	bell_toll_distant_round_start = { id = "rbxassetid://9113804436", pitch = 0.8, cue = "round" },
	engine_idle_after_power_loop = { id = "rbxassetid://9119386548", pitch = 0.9, cue = "power" },
	water_drips_loop = { id = "rbxassetid://9112893185", pitch = 0.9 },
	reversed_choir_pit_loop = { id = "rbxassetid://9114244841", pitch = 0.7 },
} :: { [string]: { id: string, pitch: number, every: { number }?, cue: string? } }

-- Mix per slot. pitchVar / volumeVar are +- fractions picked at random every play so no two shots sound the same.
SoundConfig.MIX = {
	FIRE = { volume = 0.9, pitchVar = 0.05, volumeVar = 0.08 },
	FIRE_TAIL = { volume = 0.55, pitchVar = 0.04, volumeVar = 0.1, delay = 0.02 },
	FIRE_TAIL_INDOOR = { volume = 0.5, pitchVar = 0.04, volumeVar = 0.1, delay = 0.01 },
	MAG_OUT = { volume = 0.6, pitchVar = 0.03, volumeVar = 0.05 },
	MAG_IN = { volume = 0.65, pitchVar = 0.03, volumeVar = 0.05 },
	BOLT = { volume = 0.65, pitchVar = 0.03, volumeVar = 0.05 },
	RAISE = { volume = 0.5, pitchVar = 0.04, volumeVar = 0.05 },
	DRY = { volume = 0.6, pitchVar = 0.05, volumeVar = 0.05 },
	SHELL = { volume = 0.35, pitchVar = 0.12, volumeVar = 0.25, delay = 0.35 },
	ADS_IN = { volume = 0.35, pitchVar = 0.03, volumeVar = 0.05 },
	ADS_OUT = { volume = 0.3, pitchVar = 0.03, volumeVar = 0.05 },
	HIT = { volume = 0.45, pitchVar = 0.04, volumeVar = 0.05 },
	HEADSHOT = { volume = 0.55, pitchVar = 0.03, volumeVar = 0.05 },
	KILL = { volume = 0.6, pitchVar = 0.04, volumeVar = 0.05 },
	HEADSHOT_KILL = { volume = 0.75, pitchVar = 0.03, volumeVar = 0.05 },
	IMPACT = { volume = 0.55, pitchVar = 0.1, volumeVar = 0.15 },
	DEFAULT = { volume = 0.5, pitchVar = 0.03, volumeVar = 0.05 },
} :: { [string]: Mix }

-- Seconds of silence to skip at the start of a recording (measured in Studio): keyed by the full id.
SoundConfig.START = {
	["rbxassetid://9112910526"] = 0.22, -- shotgun blast starts late
	["rbxassetid://9114788747"] = 0.42, -- headshot kill crack
	["rbxassetid://9118167124"] = 0.3, -- body hit (melee, flesh impact)
	["rbxassetid://9118167969"] = 0.3, -- zombie hit
	["rbxassetid://9120900126"] = 0.33, -- boss slam
	["rbxassetid://9119135796"] = 0.08, -- suppressed shot
} :: { [string]: number }

-- Where to start playing `id` (0 = the start).
function SoundConfig.startOf(id: string): number
	return SoundConfig.START[id] or 0
end

-- Max 3D distance for others' gunshots (studs) and how far up a "roof" counts as indoors.
SoundConfig.FIRE_MAX_DISTANCE = 400
SoundConfig.INDOOR_ROOF_CHECK = 40

-- Flat slot -> id map for a weapon's SOUND_SET (set over SHARED). Unknown sets get SHARED only.
function SoundConfig.weaponSounds(set: string?): { [string]: string }
	local out: { [string]: string } = {}
	for _, slot in SLOTS do
		out[slot] = SoundConfig.SHARED[slot] or ""
	end
	local specific = if set then (SoundConfig.WEAPON_SETS :: any)[set] else nil
	if specific then
		for slot, id in specific do
			if id ~= "" then
				out[slot] = id
			end
		end
	end
	return out
end

-- Random (pitch, volume) for one play. rand01 returns 0..1 (Random:NextNumber in Roblox, a stub in tests).
function SoundConfig.vary(mix: Mix, rand01: () -> number): (number, number)
	local pitch = 1 + (rand01() * 2 - 1) * mix.pitchVar
	local volume = mix.volume * (1 + (rand01() * 2 - 1) * mix.volumeVar)
	return pitch, math.max(0, volume)
end

function SoundConfig.mixFor(slot: string): Mix
	return SoundConfig.MIX[slot] or SoundConfig.MIX.DEFAULT
end

-- Impact sound id for a surface, falling back to concrete.
function SoundConfig.impactFor(surface: string): string
	local id = (SoundConfig.IMPACT :: any)[surface]
	if id == nil or id == "" then
		return SoundConfig.IMPACT.concrete
	end
	return id
end

-- Surface family of a hit material name (Enum.Material.Name): drives impact sound, particles and decals (run item 8).
local SURFACES: { [string]: string } = {
	Metal = "metal",
	CorrodedMetal = "metal",
	DiamondPlate = "metal",
	Foil = "metal",
	Wood = "wood",
	WoodPlanks = "wood",
	Grass = "dirt",
	Ground = "dirt",
	Mud = "dirt",
	Sand = "dirt",
	LeafyGrass = "dirt",
}
function SoundConfig.surfaceOf(materialName: string): string
	return SURFACES[materialName] or "concrete"
end

local function deepFreeze(t: any)
	if type(t) == "table" and not table.isfrozen(t) then
		for _, v in t do
			deepFreeze(v)
		end
		table.freeze(t)
	end
end
deepFreeze(SoundConfig.SHARED)
deepFreeze(SoundConfig.WEAPON_SETS)
deepFreeze(SoundConfig.IMPACT)
deepFreeze(SoundConfig.MISC)
deepFreeze(SoundConfig.MIX)
deepFreeze(SoundConfig.START)
deepFreeze(SLOTS)

return table.freeze(SoundConfig)
