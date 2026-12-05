--!strict
-- GuideConfig (gap step 21, owner go 2026-12-05): onboarding hints and the "next goal" line. [ROBLOX] design (BO3
-- teaches almost nothing on screen; Roblox players expect a light guide in the first games — game-design audit).
--   * Hints: short lines shown once each per session, only to players with fewer than NEW_PLAYER_GAMES saved games.
--   * Next goal: one line under the round status saying the most useful next step, from what the client can see.
-- Pure rules (Lune-tested: Guide.spec).

export type Situation = {
	guns: number, -- guns carried
	points: number,
	powerKnown: boolean, -- the map has a power switch (GameState PowerOn is set)
	powerOn: boolean,
	perks: number,
	shieldParts: number?, -- nil = map has no shield
	shieldBuilt: boolean,
	hasShield: boolean,
	forged: boolean, -- carries a forged gun
	round: number,
}

export type Hint = { id: string, text: string }

local GuideConfig = {
	NEW_PLAYER_GAMES = 3,
	HINT_TIME = 6, -- s on screen
	HINTS = {
		round1 = "Shoot zombies for points. Hold the prompt at a broken window to board it up.",
		points500 = "Spend points on wall guns and doors. Doors open new areas.",
		round3 = "Find the power switch: it wakes the perk machines and the traps.",
		downed = "Downed! A teammate can revive you. Alone, a Revive perk saves you.",
		box = "The Reliquary gives a random weapon. It can move after a while.",
		shield = "Find the three Coffin Lid parts and build it at the bench.",
	},
}

local Logic = {}

function Logic.nextGoal(s: Situation): string
	if s.round <= 0 then
		return ""
	end
	if s.guns < 2 then
		return if s.points >= 500 then "Next: buy a gun from a wall" else "Next: earn 500 points for a wall gun"
	end
	if s.powerKnown and not s.powerOn then
		return "Next: find the power switch"
	end
	if s.perks == 0 then
		return "Next: drink a perk"
	end
	if s.shieldParts ~= nil and not s.hasShield then
		if not s.shieldBuilt then
			return string.format("Next: find the Coffin Lid parts (%d / 3)", s.shieldParts)
		end
		return "Next: take the Coffin Lid from the bench"
	end
	if not s.forged then
		return "Next: forge your gun at the Blood Forge"
	end
	return "Survive"
end

GuideConfig.logic = table.freeze(Logic)
return GuideConfig
