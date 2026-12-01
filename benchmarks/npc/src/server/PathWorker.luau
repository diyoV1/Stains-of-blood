--!strict
-- PathWorker: runs Path:ComputeAsync for the NPC benchmark (architecture/npc-benchmark.md §3, D-009).
-- Throttling/staggering is decided by RepathScheduler; this module only performs one call:
--   task.spawn -> pcall(ComputeAsync) -> os.clock latency -> callback with status + waypoints.
-- ComputeAsync yields and the pathfinding work runs on worker threads (MicroProfiler guide), so the
-- os.clock() delta is LATENCY, not CPU cost.
-- PathStatus: only Success and NoPath are treated as meaningful (others are deprecated per the
-- PathStatus enum docs); any other status is counted as NoPath.

local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BenchTunables = require(ReplicatedStorage.NpcBenchShared.BenchTunables)

export type Status = "Success" | "NoPath" | "Error"

export type PathResult = {
	npcId: number,
	requestId: number,
	status: Status,
	waypoints: { Vector3 },
	latency: number, -- seconds
	errorMessage: string?,
}

local PathWorker = {}

-- One Path object per NPC, reused for every recompute (spec §3).
function PathWorker.createPath(): Path
	return PathfindingService:CreatePath({
		AgentRadius = BenchTunables.AGENT_RADIUS,
		AgentHeight = BenchTunables.AGENT_HEIGHT,
		AgentCanJump = false,
		WaypointSpacing = BenchTunables.WAYPOINT_SPACING,
	})
end

function PathWorker.start(
	path: Path,
	from: Vector3,
	to: Vector3,
	npcId: number,
	requestId: number,
	onDone: (PathResult) -> ()
)
	task.spawn(function()
		local t0 = os.clock()
		local ok, err = pcall(function()
			path:ComputeAsync(from, to)
		end)
		local latency = os.clock() - t0
		local result: PathResult
		if not ok then
			result = {
				npcId = npcId,
				requestId = requestId,
				status = "Error",
				waypoints = {},
				latency = latency,
				errorMessage = tostring(err),
			}
		elseif path.Status == Enum.PathStatus.Success then
			local waypoints = path:GetWaypoints()
			local points = table.create(#waypoints)
			for _, waypoint in waypoints do
				table.insert(points, waypoint.Position)
			end
			result = { npcId = npcId, requestId = requestId, status = "Success", waypoints = points, latency = latency }
		else
			result = { npcId = npcId, requestId = requestId, status = "NoPath", waypoints = {}, latency = latency }
		end
		onDone(result)
	end)
end

return PathWorker
