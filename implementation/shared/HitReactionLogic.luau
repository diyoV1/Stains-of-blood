--!strict
-- HitReactionLogic (run item 8): which visual reaction a zombie plays for one hit. Pure (Lune-tested); the client
-- (ZombieFxController) applies it to joint C0 offsets. Visual only: the server alone decides damage, slow-downs and kills.
--   body hit      -> small flinch (torso + neck kick)
--   headshot      -> head snaps back hard, torso follows
--   heavy class   -> stagger: bigger torso kick (shotgun, LMG, marksman, heavy)
--   leg hit       -> limp for LIMP_TIME on that leg (hip swing), stacks by refreshing the timer
--   close blast   -> knockback: the body is shoved back along the shot for a moment (shotgun / heavy inside KNOCK_RANGE)
-- All numbers [ROBLOX] HYPOTHESIS presentation tuning.

export type Reaction = {
	torsoDeg: number,
	neckDeg: number,
	limp: number, -- seconds of limp (0 = none)
	knock: number, -- studs of visual knockback (0 = none)
	stagger: boolean,
}

local HitReactionLogic = {}

HitReactionLogic.CONFIG = table.freeze({
	FLINCH_TORSO = 8,
	FLINCH_NECK = 10,
	HEAD_TORSO = 22,
	HEAD_NECK = 40,
	STAGGER_MULT = 1.8, -- torso kick multiplier for heavy classes
	HEAVY = table.freeze({ shotgun = true, lmg = true, marksman = true, heavy = true, explosive = true, melee = true }),
	LIMP_TIME = 2.5,
	LIMP_DEG = 16,
	LIMP_FREQ = 2.2, -- Hz of the hip swing
	KNOCK_CLASSES = table.freeze({ shotgun = true, heavy = true, marksman = true, explosive = true, melee = true }), -- D-039
	KNOCK_RANGE = 8, -- studs
	KNOCK_STUDS = 1.2, -- at 0 studs; fades to 0 at KNOCK_RANGE
})

function HitReactionLogic.reactionFor(location: string?, class: string?, distance: number?): Reaction
	local c = HitReactionLogic.CONFIG
	local head = location == "head"
	local torso = if head then c.HEAD_TORSO else c.FLINCH_TORSO
	local neck = if head then c.HEAD_NECK else c.FLINCH_NECK
	local stagger = class ~= nil and c.HEAVY[class] == true
	if stagger then
		torso *= c.STAGGER_MULT
	end
	local knock = 0
	local d = if type(distance) == "number" and distance == distance then distance else math.huge
	if class ~= nil and c.KNOCK_CLASSES[class] and d < c.KNOCK_RANGE then
		knock = c.KNOCK_STUDS * (1 - d / c.KNOCK_RANGE)
	end
	return {
		torsoDeg = torso,
		neckDeg = neck,
		limp = if location == "legs" then c.LIMP_TIME else 0,
		knock = knock,
		stagger = stagger,
	}
end

-- Hip swing angle (deg) at `age` seconds into a limp of `duration`: a sine that fades out over the last 30 %.
function HitReactionLogic.limpAngle(age: number, duration: number): number
	local c = HitReactionLogic.CONFIG
	if age < 0 or age >= duration or duration <= 0 then
		return 0
	end
	local fadeStart = duration * 0.7
	local fade = if age > fadeStart then 1 - (age - fadeStart) / (duration - fadeStart) else 1
	return math.sin(age * c.LIMP_FREQ * 2 * math.pi) * c.LIMP_DEG * fade
end

return HitReactionLogic
