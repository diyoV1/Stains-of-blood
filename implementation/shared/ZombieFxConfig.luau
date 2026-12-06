--!strict
-- ZombieFxConfig: zombie hit reactions, death ragdolls and headshot feedback (owner request 2026-12-02, decision D-020).
-- Presentation runs on each client (ZombieFxController); the server only decides damage / kills and writes the hit
-- attributes. Pure data, deeply frozen. Every value is [ROBLOX] HYPOTHESIS feel / performance tuning, not BO3 research.
-- Units: studs, seconds, degrees, Hz.

export type ZombieFxConfig = {
	-- server
	CLIENT_RAGDOLL: boolean,
	DEATH_HANDOFF_TIME: number,
	HEADSHOT_STAGGER_TIME: number,
	HEADSHOT_STAGGER_SPEED_MULT: number,
	-- hit reactions (client, joint offsets on a spring)
	FLINCH_TORSO_DEG: number,
	FLINCH_NECK_DEG: number,
	STAGGER_TORSO_DEG: number,
	STAGGER_NECK_DEG: number,
	REACT_FREQ: number,
	REACT_DAMPING: number,
	REACT_MAX_DEG: number,
	REACT_MAX_ACTIVE: number,
	-- death ragdoll (client)
	RAGDOLL_BASE_SPEED: number,
	RAGDOLL_HEADSHOT_MULT: number,
	RAGDOLL_CLOSE_RANGE: number,
	RAGDOLL_CLOSE_MULT: number,
	RAGDOLL_UPWARD: number,
	RAGDOLL_HEAD_SNAP_SPEED: number,
	RAGDOLL_SPIN: number,
	RAGDOLL_MAX: number,
	RAGDOLL_LIFETIME: number,
	RAGDOLL_FADE_TIME: number,
	LOW_GRAPHICS_LEVEL_MAX: number,
	SINK_DEPTH: number,
	-- headshot mist (client)
	MIST_PARTICLES: number,
	MIST_COLOR: { number },
	MIST_SPEED: number,
	MIST_LIFETIME: number,
	MIST_SIZE: number,
	MIST_POOL: number,
	SOUND_HEADSHOT: string,
	SOUND_HEADSHOT_VOLUME: number,
	HEAD_POP: boolean,
	HEAD_POP_BURST_MULT: number,
	DEATH_ANIM: boolean,
	DEATH_ANIM_TIME: number,
	DEATH_ANIM_PUSH_MULT: number,
}

local ZombieFxConfig: ZombieFxConfig = {
	-- true — [ROBLOX] (D-020): each client builds its own ragdoll copy, so it can be capped / skipped on low graphics and the
	-- server never simulates corpses. false = old server ragdoll (fallback if client copies misbehave in Studio).
	CLIENT_RAGDOLL = true,
	-- 0.6 s — [ROBLOX] HYPOTHESIS: the server keeps the frozen body this long (clients copy it) before pooling the model
	DEATH_HANDOFF_TIME = 0.6,
	-- 0.25 s — [ROBLOX] HYPOTHESIS: a non-lethal headshot slows the zombie this long (0 = visual only)
	HEADSHOT_STAGGER_TIME = 0.25,
	-- 0.3 x — [ROBLOX] HYPOTHESIS: speed multiplier during the stagger
	HEADSHOT_STAGGER_SPEED_MULT = 0.3,

	-- 8 deg — [ROBLOX] HYPOTHESIS: torso kick on a body hit
	FLINCH_TORSO_DEG = 8,
	-- 10 deg — [ROBLOX] HYPOTHESIS: head kick on a body hit
	FLINCH_NECK_DEG = 10,
	-- 22 deg — [ROBLOX] HYPOTHESIS: torso kick on a headshot
	STAGGER_TORSO_DEG = 22,
	-- 40 deg — [ROBLOX] HYPOTHESIS: head snap on a headshot
	STAGGER_NECK_DEG = 40,
	-- 4 Hz — [ROBLOX] HYPOTHESIS: reaction spring frequency (lower = slower recovery)
	REACT_FREQ = 4,
	-- 0.5 — [ROBLOX] HYPOTHESIS: reaction spring damping (< 1 wobbles back)
	REACT_DAMPING = 0.5,
	-- 45 deg — [ROBLOX] HYPOTHESIS: clamp on any reaction angle (many hits in a row)
	REACT_MAX_DEG = 45,
	-- 24 — [ROBLOX] HYPOTHESIS: zombies reacting at once (= alive cap D-005); extra hits are ignored
	REACT_MAX_ACTIVE = 24,

	-- 14 studs/s — [ROBLOX] HYPOTHESIS: ragdoll push for a body kill at long range
	RAGDOLL_BASE_SPEED = 14,
	-- 1.6 x — [ROBLOX] HYPOTHESIS: headshot kills push harder
	RAGDOLL_HEADSHOT_MULT = 1.6,
	-- 12 studs — [ROBLOX] HYPOTHESIS: closer than this pushes harder, scaling up to CLOSE_MULT at 0 studs
	RAGDOLL_CLOSE_RANGE = 12,
	-- 1.8 x — [ROBLOX] HYPOTHESIS
	RAGDOLL_CLOSE_MULT = 1.8,
	-- 0.35 — [ROBLOX] HYPOTHESIS: upward share of the push (same meaning as Config.ZOMBIE_RAGDOLL_UPWARD)
	RAGDOLL_UPWARD = 0.35,
	-- 18 studs/s — [ROBLOX] HYPOTHESIS: extra push on the head for headshot kills (head snaps back)
	RAGDOLL_HEAD_SNAP_SPEED = 18,
	-- 4 rad/s — [ROBLOX] HYPOTHESIS: random tumble on the torso
	RAGDOLL_SPIN = 4,
	-- 8 — [ROBLOX] HYPOTHESIS: ragdolls alive at once on one client; the oldest is removed first
	RAGDOLL_MAX = 8,
	-- 3 s — [ROBLOX] HYPOTHESIS: time before a ragdoll starts to fade
	RAGDOLL_LIFETIME = 3,
	-- 1 s — [ROBLOX] HYPOTHESIS: fade-out time, then the copy is destroyed
	RAGDOLL_FADE_TIME = 1,
	-- 3 — [ROBLOX] same rule as MenuSettings: SavedQualityLevel 1..3 = low graphics -> no ragdoll, the body sinks and fades
	LOW_GRAPHICS_LEVEL_MAX = 3,
	-- 2.5 studs — [ROBLOX] HYPOTHESIS: how far a low-graphics corpse sinks while fading
	SINK_DEPTH = 2.5,

	-- 14 particles — [ROBLOX] HYPOTHESIS (scaled by the Effects setting density)
	MIST_PARTICLES = 14,
	-- dark blood red RGB — [ROBLOX] art direction (dark fire-and-blood)
	MIST_COLOR = { 140, 12, 12 },
	-- 6 studs/s — [ROBLOX] HYPOTHESIS
	MIST_SPEED = 6,
	-- 0.45 s — [ROBLOX] HYPOTHESIS
	MIST_LIFETIME = 0.45,
	-- 0.6 studs — [ROBLOX] HYPOTHESIS: particle size at its largest
	MIST_SIZE = 0.6,
	-- 6 — [ROBLOX] HYPOTHESIS: pooled mist emitters
	MIST_POOL = 6,
	-- "" — empty slot until an audio asset is approved (content-pipeline): the 3D headshot sound heard at the zombie
	SOUND_HEADSHOT = "rbxassetid://9114788607", -- ProSoundEffects head impact
	-- 0.8 — [ROBLOX] HYPOTHESIS
	SOUND_HEADSHOT_VOLUME = 0.8,
	-- true — owner request 2026-12-04: a headshot kill removes the head from the corpse (burst of red mist, no stump or
	-- gore model; keeps the Moderate content target of D-038). false = heads stay on.
	HEAD_POP = true,
	-- 2.5 — [ROBLOX] HYPOTHESIS: extra mist on a head pop (x MIST_PARTICLES, scaled by the Blood & FX setting)
	HEAD_POP_BURST_MULT = 2.5,
	-- true — owner request 2026-12-04: body-shot kills play a short procedural death (stagger back or buckle forward:
	-- torso drops, head and arms go limp) before the ragdoll takes over. Headshot kills drop at once.
	DEATH_ANIM = true,
	-- 0.32 s — [ROBLOX] HYPOTHESIS
	DEATH_ANIM_TIME = 0.32,
	-- 0.45 — [ROBLOX] HYPOTHESIS: the ragdoll push after the death animation is weaker (the body is already falling)
	DEATH_ANIM_PUSH_MULT = 0.45,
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

return deepFreeze(ZombieFxConfig)
