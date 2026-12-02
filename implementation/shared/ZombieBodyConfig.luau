--!strict
-- ZombieBodyConfig: zombie size, hitboxes, "no standing on zombies" push-off and the zombie debug counter (2026-12-02
-- autonomous run, items 1-2; AUTO-DECIDED, owner to review). All values are [ROBLOX] HYPOTHESIS tuning, not BO3 data.
-- Used by NPCService (scale + hitbox build), SpawnService (collision groups), DamageService (hit location),
-- MovementController (push-off) and the client zombie debug overlay.

export type HitboxSpec = {
	name: string, -- part name; WeaponMath.locationOf maps it to a hit location
	attach: string, -- R6 body part it is welded to
	size: { number }, -- { x, y, z } studs at scale 1, plain numbers (Lune); the template is scaled by SCALE after
}

local ZombieBodyConfig = {
	-- 1.18 — whole zombie (body, joints, hitboxes) scaled with Model:ScaleTo. Owner asked for ~15-20 %, tunable.
	SCALE = 1.18,

	-- Separate hit parts (invisible, CanQuery = true, welded, massless, no collision). The visible body parts get
	-- CanQuery = false, so weapon rays only ever hit these. Slightly larger than the visible parts (forgiving but accurate).
	-- R6 classic sizes: Head part 2x1x1 (the visible head mesh is ~1.2 wide), Torso 2x2x1, limbs 1x2x1.
	HITBOXES = {
		{ name = "Hitbox_Head", attach = "Head", size = { 1.45, 1.35, 1.4 } },
		{ name = "Hitbox_Torso", attach = "Torso", size = { 2.2, 2.1, 1.25 } },
		{ name = "Hitbox_ArmL", attach = "Left Arm", size = { 1.15, 2.05, 1.15 } },
		{ name = "Hitbox_ArmR", attach = "Right Arm", size = { 1.15, 2.05, 1.15 } },
		{ name = "Hitbox_LegL", attach = "Left Leg", size = { 1.15, 2.0, 1.15 } },
		{ name = "Hitbox_LegR", attach = "Right Leg", size = { 1.15, 2.0, 1.15 } },
	} :: { HitboxSpec },

	-- Collision group for zombie heads and hitboxes: collides with the world, NOT with players (nothing to perch on).
	HEAD_GROUP = "ZombieHeads",

	-- Push-off (client, MovementController): when the ground under the player is a zombie, slide them off.
	PUSH_RAY_EXTRA = 1.2, -- studs below the feet that still count as "standing on"
	PUSH_SPEED = 26, -- studs/s horizontal, away from the zombie's centre
	PUSH_UP = 6, -- studs/s upward kick so the player clears the shoulders
	PUSH_COOLDOWN = 0.12, -- s between pushes
	PUSH_BLOCK_JUMP = 0.35, -- s after a push during which jump input is ignored (no hopping on heads)

	-- Debug counter: F7 overlay + "/zombies" chat command. Always available in Studio; on live servers only when true.
	DEBUG_COMMANDS_LIVE = false,
}

return table.freeze(ZombieBodyConfig)
