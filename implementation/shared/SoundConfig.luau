--!strict
-- SoundConfig (run items 4 + 8): every game sound id in one place, plus the mix (volume, random pitch / volume spread).
-- All ids are EMPTY placeholders: the owner uploads the downloaded files (content/asset-register.md, keys in the "Key"
-- column match the slot names below in lower case) and pastes the rbxassetid:// strings here. An empty id plays nothing,
-- so the game runs silently until then. Pure data + pure helpers (Lune-tested). [ROBLOX] HYPOTHESIS mix values.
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
	FIRE = "",
	FIRE_TAIL = "",
	FIRE_TAIL_INDOOR = "",
	MAG_OUT = "", -- key mag_out
	MAG_IN = "", -- key mag_in
	BOLT = "", -- key bolt
	RAISE = "", -- key weapon_raise
	DRY = "", -- key empty_click
	SHELL = "", -- key shell_brass
	ADS_IN = "",
	ADS_OUT = "",
	HIT = "", -- body hit marker tick
	HEADSHOT = "", -- headshot marker tick
	KILL = "", -- key kill_thump: short soft low thump on any kill
	HEADSHOT_KILL = "", -- key headshot_kill: distinct wet crack on a headshot kill
}

-- Per class (keys pistol_fire_close, pistol_fire_tail, ...). Fill only what differs from SHARED.
SoundConfig.WEAPON_SETS = {
	pistol = { FIRE = "", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "" },
	smg = { FIRE = "", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "" },
	rifle = { FIRE = "", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "" },
	shotgun = { FIRE = "", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "", MAG_IN = "", BOLT = "", SHELL = "" }, -- shell_insert, pump, shell_shotgun
	lmg = { FIRE = "", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "" },
	sniper = { FIRE = "", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "", BOLT = "" },
	heavy = { FIRE = "", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "", RAISE = "" }, -- RAISE = motor spin-up
	-- D-039 asset drop
	suppressed = { FIRE = "", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "" }, -- quiet thump, short tail
	launcher = { FIRE = "", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "", MAG_IN = "" }, -- rocket whoosh; MAG_IN = rocket loaded
	melee = { FIRE = "", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "", RAISE = "", HIT = "" }, -- FIRE = blade swing; RAISE = unsheathe
	energy = { FIRE = "", FIRE_TAIL = "", FIRE_TAIL_INDOOR = "", MAG_IN = "" }, -- laser zap; MAG_IN = cell click
}

-- Bullet impacts by surface (WeaponFxClient picks the surface from the hit material).
SoundConfig.IMPACT = {
	flesh = "", -- impact_flesh
	concrete = "", -- impact_concrete
	metal = "", -- impact_metal
	wood = "", -- impact_wood
	dirt = "", -- falls back to concrete when empty
}

-- Player / zombie / UI one-shots.
SoundConfig.MISC = {
	PLAYER_HURT = "", -- player_hurt
	ZOMBIE_GROAN = "",
	ZOMBIE_ATTACK = "",
	ZOMBIE_HIT = "",
	UI_CLICK = "",
	UI_HOVER = "",
	UI_PURCHASE = "",
	ROUND_START = "",
	GAME_OVER = "",
	-- D-039 asset drop
	EXPLOSION = "", -- explosion_close: rocket blast (3D at the blast)
	EXPLOSION_FAR = "", -- explosion_far: distant boom tail
	BOSS_ROAR = "", -- boss_roar: boss spawn / phase change
	BOSS_SLAM = "", -- boss_slam: ground slam impact
	VICTORY = "", -- victory_sting: boss killed, game won
	BOX_OPEN = "", -- box_open: Reliquary lid + cycling
	BOX_JINGLE = "", -- box_jingle: weapon cycling loop
	BOX_MOVE = "", -- box_move: box leaves
	FORGE_RUN = "", -- forge_run: Blood Forge machine running
}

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
deepFreeze(SLOTS)

return table.freeze(SoundConfig)
