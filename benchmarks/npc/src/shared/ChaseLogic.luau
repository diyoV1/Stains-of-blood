--!strict
-- ChaseLogic: pure per-NPC steering classification for the NPC benchmark AI tick
-- (architecture/npc-benchmark.md §3 step 3 and §6 "No-path ticks %", D-009). No Roblox APIs (Lune-testable).
--
-- QA-01 (tests/reports/npc-benchmark-qa.md): an NPC whose path has simply run out (all waypoints
-- reached while the target is still out of melee range) is NOT a "no-path tick". The spec defines a
-- no-path tick as "had no path and steered straight". Both cases steer straight at the target, but they
-- are counted separately:
--   "follow"    -> has a path and an unreached waypoint: steer to waypoints[index]
--   "exhausted" -> had a path but every waypoint is reached: steer straight + force a recompute
--   "noPath"    -> no path yet (no successful ComputeAsync since spawn): steer straight (T4 metric)

export type SteerMode = "follow" | "exhausted" | "noPath"

local ChaseLogic = {}

function ChaseLogic.steerMode(hasPath: boolean, waypointIndex: number, waypointCount: number): SteerMode
	if not hasPath then
		return "noPath"
	end
	if waypointIndex <= waypointCount then
		return "follow"
	end
	return "exhausted"
end

return table.freeze(ChaseLogic)
