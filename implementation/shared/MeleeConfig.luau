--!strict
-- MeleeConfig (owner request 2026-12-05: "a melee: press H, it hits the zombie and goes back hidden, a real 3D model
-- with its animation"). A quick knife: the knife comes up, slashes, and is put away. Keyboard key from SETTINGS >
-- KEY BINDS ("melee", default H); gamepad ButtonR3 (right stick click, the usual melee button).
-- Damage: 150, so a round-1 zombie (150 hp) dies in one cut and round 2 (250) in two — the BO3 knife idea
-- ([COMMUNITY] memory of the stock knife, HYPOTHESIS, not researched). Pure data, no Roblox APIs.

local MeleeConfig = table.freeze({
	MODEL_ID = "slash_knife", -- ReplicatedStorage.SoBWeapons.<id> (WeaponModels.IMPORT_ASSET_IDS)
	REMOTES_FOLDER = "MeleeRemotes",
	STAB_REMOTE = "Stab", -- C->S (origin: Vector3, direction: Vector3)
	GAMEPAD_KEY = "ButtonR3",
	COOLDOWN = 0.75, -- s between swings (server-enforced)
	HIT_AT = 0.11, -- s into the animation when the cut lands (client sends the stab then)
	ANIM_TIME = 0.5, -- s for the whole draw-slash-put-away
	-- a zombie you cut can't attack until the knife is put away (ANIM_TIME - HIT_AT) + network margin, then needs its
	-- full wind-up; it also flinches (slowed) meanwhile (owner 2026-12-05)
	STUN_TIME = 0.55,
	STUN_SPEED_MULT = 0.2,
	MAX_ORIGIN_OFFSET = 6, -- studs between the sent origin and the player's head
	-- damage def handed to DamageService (ATTACK = "melee": cone in front of the eye, line of sight)
	DAMAGE = 150,
	RANGE = 7,
	ARC_DEG = 70,
	MAX_TARGETS = 1,
	KNIFE_LENGTH = 1.05, -- studs, viewmodel size of the knife's longest side
})

return MeleeConfig
