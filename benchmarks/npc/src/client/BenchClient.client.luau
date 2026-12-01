--!strict
-- BenchClient: client side of the NPC benchmark (architecture/npc-benchmark.md §3/§5/§6, D-009). Throwaway.
--   * Autopilot: walks the local character around the loop points (ArenaLayout.loopPoints, the same data
--     the server uses for the BenchLoopPoint markers) so runs are repeatable without a human driving.
--     Each client starts at the loop point given by the server (player attribute BenchLoopStart) and
--     reaches it along ArenaLayout.approachRoute (spawn -> L1 -> along the loop), never straight across
--     the central block (QA-03).
--     Press the toggle key (P) to switch autopilot off/on for the manual feel check.
--   * Sampling during the measurement window: FPS from RenderStepped, Stats.DataReceiveKbps and
--     Stats.PhysicsReceiveKbps once per second, client memory at the end.
--   * Sends ONE BenchClientReport when the server sets Phase = "done". The client sends measurements
--     only; the server validates them and never trusts them for anything but the bench summary.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")

ReplicatedStorage:WaitForChild("NpcBenchShared")
local Shared = ReplicatedStorage.NpcBenchShared
local ArenaLayout = require(Shared.ArenaLayout)
local BenchStats = require(Shared.BenchStats)
local BenchTunables = require(Shared.BenchTunables)

local benchState = Shared:WaitForChild("BenchState") :: Folder
local reportRemote = Shared:WaitForChild("BenchClientReport") :: RemoteEvent

local localPlayer = Players.LocalPlayer

local function log(message: string)
	print("[NpcBenchClient] " .. message)
end

-- Autopilot ------------------------------------------------------------------------------------
local loopPoints: { Vector3 } = {}
for _, point in ArenaLayout.loopPoints do
	table.insert(loopPoints, Vector3.new(point.position.x, point.position.y, point.position.z))
end

local autopilotEnabled = true
local loopIndex = 1
-- loop indices still to visit before the loop proper starts at loopIndex (QA-03)
local approach: { number } = {}
local lastIssue = 0
local currentHumanoid: Humanoid? = nil
local currentRoot: BasePart? = nil

local function flatDistance(a: Vector3, b: Vector3): number
	local dx = a.X - b.X
	local dz = a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if humanoid == nil or root == nil or not humanoid:IsA("Humanoid") or not root:IsA("BasePart") then
		warn("[NpcBenchClient] character has no Humanoid/HumanoidRootPart; autopilot disabled")
		return
	end
	currentHumanoid = humanoid :: Humanoid
	currentRoot = root :: BasePart
	local start = localPlayer:GetAttribute("BenchLoopStart")
	if type(start) == "number" and start >= 1 and start <= #loopPoints then
		loopIndex = math.floor(start)
	else
		loopIndex = 1
	end
	approach = ArenaLayout.approachRoute(loopIndex)
	lastIssue = 0
	local names = {}
	for _, index in approach do
		table.insert(names, ArenaLayout.loopPoints[index].name)
	end
	log(
		string.format(
			"autopilot %s, starting at loop point %d (approach %s)",
			if autopilotEnabled then "ON" else "OFF",
			loopIndex,
			table.concat(names, ">")
		)
	)
end

local toggleKey = (Enum.KeyCode :: any)[BenchTunables.AUTOPILOT_TOGGLE_KEY] :: Enum.KeyCode
UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed or input.KeyCode ~= toggleKey then
		return
	end
	autopilotEnabled = not autopilotEnabled
	local humanoid = currentHumanoid
	local root = currentRoot
	if not autopilotEnabled and humanoid and root then
		humanoid:MoveTo(root.Position) -- stop walking; manual control takes over
	end
	lastIssue = 0
	log("autopilot " .. (if autopilotEnabled then "ON" else "OFF"))
end)

local function stepAutopilot(now: number)
	local humanoid = currentHumanoid
	local root = currentRoot
	if not autopilotEnabled or humanoid == nil or root == nil or humanoid.Health <= 0 then
		return
	end
	local goal: Vector3
	if #approach > 0 then
		-- approach route; its last element is the loop start (loopIndex) itself
		goal = loopPoints[approach[1]]
		if flatDistance(root.Position, goal) <= BenchTunables.AUTOPILOT_REACHED_STUDS then
			table.remove(approach, 1)
			lastIssue = 0
			if #approach > 0 then
				goal = loopPoints[approach[1]]
			else
				loopIndex = (loopIndex % #loopPoints) + 1
				goal = loopPoints[loopIndex]
			end
		end
	else
		goal = loopPoints[loopIndex]
		if flatDistance(root.Position, goal) <= BenchTunables.AUTOPILOT_REACHED_STUDS then
			loopIndex = (loopIndex % #loopPoints) + 1
			goal = loopPoints[loopIndex]
			lastIssue = 0
		end
	end
	-- Humanoid:MoveTo times out after 8 s (API reference); re-issue regularly
	if now - lastIssue >= BenchTunables.AUTOPILOT_REISSUE_SECONDS then
		lastIssue = now
		humanoid:MoveTo(goal)
	end
end

localPlayer.CharacterAdded:Connect(onCharacter)
if localPlayer.Character then
	task.spawn(onCharacter, localPlayer.Character)
end

-- Measurement ----------------------------------------------------------------------------------
local frameDeltas: { number } = {}
local recvSamples: { number } = {}
local physRecvSamples: { number } = {}
local nextSample = 0
local reported = false

local function clampReport(value: number): number
	if value ~= value then
		return 0
	end
	return math.clamp(value, 0, BenchTunables.REPORT_MAX_NUMBER)
end

local function sendReport()
	if reported then
		return
	end
	reported = true
	local runId = benchState:GetAttribute("RunId")
	if type(runId) ~= "string" then
		warn("[NpcBenchClient] no RunId on BenchState; report not sent")
		return
	end
	local frames = BenchStats.summarizeFrames(frameDeltas)
	local recv = BenchStats.mean(recvSamples)
	local physRecv = BenchStats.mean(physRecvSamples)
	local mem = Stats:GetTotalMemoryUsageMb()
	reportRemote:FireServer(
		runId,
		clampReport(frames.avg),
		clampReport(frames.minWindow),
		clampReport(frames.low1),
		clampReport(recv),
		clampReport(physRecv),
		clampReport(mem)
	)
	log(
		string.format(
			"report sent: fps avg %.1f min1s %.1f low1 %.1f, recv %.2f / phys %.2f kbps, mem %.1f MB",
			frames.avg,
			frames.minWindow,
			frames.low1,
			recv,
			physRecv,
			mem
		)
	)
end

RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()
	stepAutopilot(now)
	local phase = benchState:GetAttribute("Phase")
	if phase == "measure" then
		table.insert(frameDeltas, dt)
		if now >= nextSample then
			nextSample = now + BenchTunables.STATS_SAMPLE_SECONDS
			table.insert(recvSamples, Stats.DataReceiveKbps)
			table.insert(physRecvSamples, Stats.PhysicsReceiveKbps)
		end
	elseif phase == "done" and not reported and #frameDeltas > 0 then
		sendReport()
	end
end)

log("ready (autopilot toggle key: " .. BenchTunables.AUTOPILOT_TOGGLE_KEY .. ")")
