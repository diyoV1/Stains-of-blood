--!strict
-- ExtractionConfig (D-124, 2026-12-07, owner big-steps list "Escape / extraction ending"): a way to WIN a normal game.
-- From FROM_ROUND on, the Rescue Radio at the players' spawn can be used (hold F, costs CALL_COST Blood). The rescue is
-- INBOUND for CALL_TIME seconds (rounds keep going), then lands at the landing zone (the opened zone farthest from the
-- radio) and waits BOARD_TIME seconds. Everyone alive inside LZ_RADIUS when it leaves is EXTRACTED: bonus XP
-- (xpFor(round)) and the game ends with the EXTRACTED card. Nobody aboard = the rescue leaves empty; the radio works
-- again from the next round. Our own design [HYPOTHESIS] (extraction-shooter pattern, not a BO3 mechanic).
-- Pure data + rules, no Roblox APIs.

local ExtractionConfig = {
	FOLDER = "Extraction", -- ReplicatedStorage folder: State, EndsAt, Point, CallerName
	FROM_ROUND = 15,
	CALL_COST = 2500, -- Blood
	CALL_TIME = 120, -- seconds until the rescue lands
	BOARD_TIME = 20, -- seconds it waits
	LZ_RADIUS = 14, -- studs
	XP_BASE = 1500,
	XP_PER_ROUND = 120,
	XP_ROUND_CAP = 60,
	-- "Locked" (too early) · "Ready" (radio usable) · "Inbound" · "Boarding" · "Cooldown" (left empty, wait for a round)
	STATES = { "Locked", "Ready", "Inbound", "Boarding", "Cooldown" },
}

local Logic = {}

function Logic.unlocked(round: number): boolean
	return round >= ExtractionConfig.FROM_ROUND
end

-- The state the radio should be in between calls (Inbound / Boarding run on their own timers).
function Logic.idleState(round: number, cooldownRound: number?): string
	if not Logic.unlocked(round) then
		return "Locked"
	end
	if cooldownRound ~= nil and round <= cooldownRound then
		return "Cooldown"
	end
	return "Ready"
end

function Logic.canCall(state: string, roundState: string): boolean
	return state == "Ready" and (roundState == "Active" or roundState == "Intermission")
end

-- bonus XP for escaping at `round`
function Logic.xpFor(round: number): number
	local r = math.clamp(round, 0, ExtractionConfig.XP_ROUND_CAP)
	return ExtractionConfig.XP_BASE + ExtractionConfig.XP_PER_ROUND * r
end

-- flat distance (height ignored up to 10 studs) to the landing zone centre
function Logic.inside(dx: number, dy: number, dz: number): boolean
	return math.abs(dy) <= 10 and dx * dx + dz * dz <= ExtractionConfig.LZ_RADIUS * ExtractionConfig.LZ_RADIUS
end

-- "1:42"
function Logic.clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

return {
	config = table.freeze(ExtractionConfig),
	logic = table.freeze(Logic),
}
