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

return ZombiePresentationLogic
