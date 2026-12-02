--!strict
-- ZombiePresentationLogic: pure rules for zombie animation selection and ragdoll push direction (no Roblox APIs,
-- unit-tested under Lune). Used by NPCService. Origin: [ROBLOX] presentation only, no BO3 data.
--
-- Animation assets: ONLY Roblox-owned stock R6 animations (the ones the default R6 "Animate" character script uses).
-- Source of the IDs: the classic R6 Animate script that Roblox ships with every R6 character (idle 180435571,
-- walk/run 180426354, tool slash 129967390). Recalled from that script, NOT re-fetched in this session, so
-- UNVERIFIED until compared in Studio (see the hand-off note: Play an R6 character, read StarterCharacterScripts.Animate).
-- Note the stock R6 script uses the SAME asset for walk and run; they differ only by playback speed. They stay
-- separate entries so a different run asset can be dropped in later.

export type Locomotion = "idle" | "walk" | "run"
export type AnimationName = "idle" | "walk" | "run" | "attack"

local ZombiePresentationLogic = {}

ZombiePresentationLogic.ANIMATION_IDS = table.freeze({
	idle = "rbxassetid://180435571", -- stock R6 idle (Animate script "idle" Animation1) — UNVERIFIED this session
	walk = "rbxassetid://180426354", -- stock R6 walk (Animate script "walk") — UNVERIFIED this session
	run = "rbxassetid://180426354", -- stock R6 run (same asset as walk in the stock script) — UNVERIFIED this session
	attack = "rbxassetid://129967390", -- stock R6 tool slash (Animate script "toolslash") — UNVERIFIED this session
})

-- Which locomotion animation to show for a horizontal speed (studs/s): idle below `idleBelow`, run from `runFrom`.
function ZombiePresentationLogic.locomotionState(speed: number, idleBelow: number, runFrom: number): Locomotion
	if speed ~= speed or speed < idleBelow then
		return "idle"
	end
	if speed >= runFrom then
		return "run"
	end
	return "walk"
end

-- Playback speed multiplier for a locomotion track: speed / referenceSpeed, clamped to [minScale, maxScale].
-- The reference is the speed at which the animation plays at 1.0 (feet roughly stop sliding).
function ZombiePresentationLogic.playbackSpeed(
	speed: number,
	referenceSpeed: number,
	minScale: number,
	maxScale: number
): number
	if speed ~= speed or referenceSpeed <= 0 then
		return minScale
	end
	return math.clamp(speed / referenceSpeed, minScale, maxScale)
end

-- Unit push direction for a ragdoll: horizontally away from the source, plus an upward share `upward` (vertical
-- component = upward x horizontal component before normalising). Returns (x, y, z). With no usable horizontal
-- direction (source on top of the zombie) it returns straight up.
function ZombiePresentationLogic.impulseDirection(
	fromX: number,
	fromZ: number,
	toX: number,
	toZ: number,
	upward: number
): (number, number, number)
	local dx, dz = toX - fromX, toZ - fromZ
	local flat = math.sqrt(dx * dx + dz * dz)
	if flat ~= flat or flat < 1e-4 then
		return 0, 1, 0
	end
	local hx, hz = dx / flat, dz / flat
	local length = math.sqrt(1 + upward * upward)
	return hx / length, upward / length, hz / length
end

-- Ragdoll push speed (studs/s) for a kill at `distance` studs (D-020): base x headshot mult x close-range mult. The close-range
-- multiplier falls linearly from cfg.RAGDOLL_CLOSE_MULT at 0 studs to 1 at cfg.RAGDOLL_CLOSE_RANGE. Bad distances count as far.
function ZombiePresentationLogic.deathPushSpeed(cfg: any, distance: number, headshot: boolean): number
	local speed = cfg.RAGDOLL_BASE_SPEED
	if headshot then
		speed *= cfg.RAGDOLL_HEADSHOT_MULT
	end
	if
		distance == distance
		and distance >= 0
		and distance < cfg.RAGDOLL_CLOSE_RANGE
		and cfg.RAGDOLL_CLOSE_RANGE > 0
	then
		local closeness = 1 - distance / cfg.RAGDOLL_CLOSE_RANGE
		speed *= 1 + (cfg.RAGDOLL_CLOSE_MULT - 1) * closeness
	end
	return speed
end

-- Hit reaction kick (degrees) for a hit coming along flat direction (dirX, dirZ) on a zombie facing (lookX, lookZ) (D-020).
-- Returns (pitch, roll): pitch > 0 = bent backward (hit from the front), roll = sideways lean away from the hit. The torso
-- and neck use the same shape with their own size (cfg FLINCH_* for body hits, STAGGER_* for headshots).
function ZombiePresentationLogic.reactionKick(
	dirX: number,
	dirZ: number,
	lookX: number,
	lookZ: number,
	size: number
): (number, number)
	local flat = math.sqrt(dirX * dirX + dirZ * dirZ)
	local lookLen = math.sqrt(lookX * lookX + lookZ * lookZ)
	if flat ~= flat or flat < 1e-4 or lookLen ~= lookLen or lookLen < 1e-4 then
		return size, 0
	end
	local hx, hz = dirX / flat, dirZ / flat
	local lx, lz = lookX / lookLen, lookZ / lookLen
	-- a shot travelling against the zombie's facing (from the front) pushes it backward
	local back = -(hx * lx + hz * lz)
	-- right of the zombie = (-lz, lx) rotated: Roblox look (lx, lz) -> right (-lz, lx)
	local side = hx * -lz + hz * lx
	return size * back, size * side
end

-- True when the saved graphics level counts as low (no ragdolls). 0 / nil = automatic = not low.
function ZombiePresentationLogic.isLowGraphics(level: number?, maxLow: number): boolean
	return level ~= nil and level >= 1 and level <= maxLow
end

return ZombiePresentationLogic
