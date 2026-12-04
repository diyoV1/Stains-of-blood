--!strict
-- ZombieAILogic: pure decision rules for ZombieAIService (no Roblox APIs, unit-tested under Lune).
-- Spec: architecture/game-systems.md (ZombieAIService row, D-003); research/ai/zombie-ai.md; D-005 PROVISIONAL.
--   * nearestTarget  - BO3 get_closest_valid_player: straight-line nearest ([DECOMP] STRONGLY SUPPORTED)
--   * steerMode / exhaustedNeedsRepath - waypoint following vs straight steering (benchmark QA-01 idea: an exhausted
--     path is not "no path"; benchmark finding: do not force a repath every time the path runs out)
--   * shouldForceSprint / effectiveTier - last-zombie sprint (UQ-027 PROVISIONAL HYPOTHESIS)
--   * meleeStep - windup + cooldown attack timer
--   * Stuck - no-progress detector (repath, then despawn)
--   * advanceEntry - window-spawn scripted entry stages (approach -> tear while boards remain -> through -> done)

export type Candidate = { x: number, y: number, z: number }

export type SteerMode = "follow" | "exhausted" | "noPath"
export type Tier = "walk" | "run" | "sprint"

export type SprintParams = { minRound: number, maxRound: number, remainingMax: number }
export type MeleeParams = { range: number, windup: number, cooldown: number }
export type StuckParams = { distance: number, repathAfter: number, despawnAfter: number }
export type StuckStatus = "ok" | "repath" | "despawn"
export type Stuck = { ax: number, az: number, since: number, repathed: boolean }
export type EntryStage = "approach" | "tear" | "through" | "done"

local ZombieAILogic = {}

-- Index of the nearest candidate to (x, y, z) and its straight-line distance; nil, math.huge for an empty list.
-- Ties go to the earlier candidate.
function ZombieAILogic.nearestTarget(x: number, y: number, z: number, candidates: { Candidate }): (number?, number)
	local bestIndex: number? = nil
	local bestSquared = math.huge
	for i, c in candidates do
		local dx, dy, dz = c.x - x, c.y - y, c.z - z
		local d2 = dx * dx + dy * dy + dz * dz
		if d2 < bestSquared then
			bestSquared = d2
			bestIndex = i
		end
	end
	if bestIndex == nil then
		return nil, math.huge
	end
	return bestIndex, math.sqrt(bestSquared)
end

-- "follow": unreached waypoint exists; "exhausted": had a path, all waypoints reached; "noPath": no path yet.
function ZombieAILogic.steerMode(hasPath: boolean, waypointIndex: number, waypointCount: number): SteerMode
	if not hasPath then
		return "noPath"
	end
	if waypointIndex <= waypointCount then
		return "follow"
	end
	return "exhausted"
end

-- When the waypoints have run out: force an immediate repath unless the target is in line of sight and direct
-- steering is preferred (Config.ZOMBIE_PREFER_DIRECT_WHEN_LOS).
function ZombieAILogic.exhaustedNeedsRepath(hasLineOfSight: boolean, preferDirectWhenLos: boolean): boolean
	return not (hasLineOfSight and preferDirectWhenLos)
end

-- Last-zombie sprint (UQ-027 RESOLVED, research/ai/zombie-ai.md, [DECOMP] STRONGLY SUPPORTED, S01 zombie_speed_up):
-- inside the round window, at most remainingMax zombies still to spawn, and only when exactly ONE zombie is alive (the
-- last one sprints, not the horde). aliveCount nil = old behaviour (no alive check), kept for callers / tests.
function ZombieAILogic.shouldForceSprint(
	round: number,
	remainingToSpawn: number,
	p: SprintParams,
	aliveCount: number?
): boolean
	if aliveCount ~= nil and aliveCount ~= 1 then
		return false
	end
	return round >= p.minRound and round <= p.maxRound and remainingToSpawn <= p.remainingMax
end

function ZombieAILogic.effectiveTier(rolled: Tier, forcedSprint: boolean): Tier
	if forcedSprint then
		return "sprint"
	end
	return rolled
end

-- Attack timer. `readyAt` is nil while out of range. Returns (fire, newReadyAt).
--   * out of range: (false, nil)
--   * entering range: arms the timer at now + windup
--   * in range and now >= readyAt: (true, now + cooldown)
function ZombieAILogic.meleeStep(inRange: boolean, now: number, readyAt: number?, p: MeleeParams): (boolean, number?)
	if not inRange then
		return false, nil
	end
	if readyAt == nil then
		return false, now + p.windup
	end
	if now >= readyAt then
		return true, now + p.cooldown
	end
	return false, readyAt
end

-- Stuck detector over flat (x, z) movement ------------------------------------------------------------------

function ZombieAILogic.newStuck(x: number, z: number, now: number): Stuck
	return { ax = x, az = z, since = now, repathed = false }
end

function ZombieAILogic.resetStuck(s: Stuck, x: number, z: number, now: number)
	s.ax, s.az, s.since, s.repathed = x, z, now, false
end

-- "repath" is returned once per stall; "despawn" once the stall reaches despawnAfter (and on every later call).
function ZombieAILogic.stepStuck(s: Stuck, x: number, z: number, now: number, p: StuckParams): StuckStatus
	local dx, dz = x - s.ax, z - s.az
	if math.sqrt(dx * dx + dz * dz) >= p.distance then
		ZombieAILogic.resetStuck(s, x, z, now)
		return "ok"
	end
	local still = now - s.since
	if still >= p.despawnAfter then
		return "despawn"
	end
	if still >= p.repathAfter and not s.repathed then
		s.repathed = true
		return "repath"
	end
	return "ok"
end

-- Window entry: approach the AttackSpot, then go through to the RepairPoint. `distance` is the flat distance to
-- the current stage's target.
function ZombieAILogic.advanceEntry(
	stage: EntryStage,
	distance: number,
	reached: number,
	boardsLeft: number?
): EntryStage
	local boards = boardsLeft or 0
	-- D-026: at the attack spot a zombie tears while any board is still closed, and climbs through only when none is.
	if stage == "approach" and distance <= reached then
		return if boards > 0 then "tear" else "through"
	end
	if stage == "tear" and boards <= 0 then
		return "through"
	end
	if stage == "through" and distance <= reached then
		return "done"
	end
	return stage
end

return table.freeze(ZombieAILogic)
