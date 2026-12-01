--!strict
-- Bench: entry point of the NPC benchmark spike (architecture/npc-benchmark.md, D-009). Throwaway, never shipped.
-- Flow: read BenchConfig -> build arena -> prepare rig -> spawn NPCs (batched) -> WARMUP -> MEASURE START
--       -> MEASURE END -> wait for client reports -> print one BENCH_RESULT line.
-- A single Heartbeat connection drives everything (D-003 central loop): heartbeat sampling, the bot
-- target, the AI tick at AiTickHz (accumulator), Stats sampling and phase changes.
-- NPCs keep chasing after the result line so the owner can do the manual feel check.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local Shared = ReplicatedStorage.NpcBenchShared
local BenchTunables = require(Shared.BenchTunables)
local BenchStats = require(Shared.BenchStats)
local ArenaLayout = require(Shared.ArenaLayout)
local ArenaBuilder = require(script.Parent.ArenaBuilder)
local NpcFactory = require(script.Parent.NpcFactory)
local BenchAI = require(script.Parent.BenchAI)
local BotTarget = require(script.Parent.BotTarget)
local ClientReportReceiver = require(script.Parent.ClientReportReceiver)

local benchConfig = Shared:WaitForChild("BenchConfig") :: Configuration
local benchState = Shared:WaitForChild("BenchState") :: Folder
local reportRemote = Shared:WaitForChild("BenchClientReport") :: RemoteEvent

local function log(message: string)
	print("[NpcBench] " .. message)
end

-- 1. Configuration ---------------------------------------------------------------------------
local settings, warnings = BenchTunables.parseConfig(benchConfig:GetAttributes())
for _, w in warnings do
	warn("[NpcBench] config: " .. w)
end
local tickDt = 1 / settings.aiTickHz
log(
	string.format(
		"config RunId=%s Rig=%s Count=%d RepathInterval=%.2f AiTickHz=%g TargetMode=%s Warmup=%gs Measure=%gs Churn=%g",
		settings.runId,
		settings.rig,
		settings.count,
		settings.repathInterval,
		settings.aiTickHz,
		settings.targetMode,
		settings.warmupSeconds,
		settings.measureSeconds,
		settings.churnPerSecond
	)
)
benchState:SetAttribute("Phase", "setup")
benchState:SetAttribute("RunId", settings.runId)

-- 2. Arena -----------------------------------------------------------------------------------
local arena = ArenaBuilder.build()
log(string.format("arena built: %d spawn pads, %d loop points", #arena.spawnPads, #arena.loopPoints))

-- each client starts its autopilot at a different loop point (join order); the client reaches it via
-- ArenaLayout.approachRoute (QA-03)
local joinCounter = 0
local function assignLoopStart(player: Player)
	joinCounter += 1
	player:SetAttribute("BenchLoopStart", ArenaLayout.loopStartFor(joinCounter))
end
Players.PlayerAdded:Connect(assignLoopStart)
for _, player in Players:GetPlayers() do
	assignLoopStart(player)
end

local bot: BotTarget.BotTarget? = nil
if settings.targetMode == "bot" then
	bot = BotTarget.new(arena.loopPoints, BenchTunables.BENCH_SPEED)
end

-- 3. Rig + AI --------------------------------------------------------------------------------
local factory = NpcFactory.prepare(settings.rig, tickDt) -- yields for Humanoid templates
log("rig " .. settings.rig .. " ready (source: " .. factory.source .. ")")

local function getTargets(): { Vector3 }
	local targets: { Vector3 } = {}
	if bot then
		table.insert(targets, bot.getPosition())
		return targets
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			local root = character:FindFirstChild("HumanoidRootPart")
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
				table.insert(targets, root.Position)
			end
		end
	end
	return targets
end

local ai = BenchAI.new({
	settings = settings,
	spawnPads = arena.spawnPads,
	factory = factory,
	getTargets = getTargets,
})
local receiver = ClientReportReceiver.new(reportRemote, settings.runId)

-- 4. Measurement state -----------------------------------------------------------------------
type Phase = "waiting" | "warmup" | "measure" | "reporting" | "finished"
local phase: Phase = "waiting"
local phaseEndsAt = 0
local heartbeatDeltas: { number } = {}
local statsSamples = {
	physicsStep = {} :: { number },
	heartbeatTime = {} :: { number },
	dataSend = {} :: { number },
	physicsSend = {} :: { number },
}
local nextStatsSample = 0
local memStart = 0
local memEnd = 0
local playersAtEnd = 0
local aliveAtEnd = 0
local metricsAtEnd: BenchAI.Metrics? = nil
local aiAccumulator = 0

local function setPhase(newPhase: Phase, publicName: string)
	phase = newPhase
	benchState:SetAttribute("Phase", publicName)
end

local function fmt(value: number, decimals: number): string
	return string.format("%." .. tostring(decimals) .. "f", value)
end

local function buildResultLine(): string
	local m = metricsAtEnd :: BenchAI.Metrics
	local window = settings.measureSeconds
	local hb = BenchStats.summarizeFrames(heartbeatDeltas)
	local aiStats = BenchStats.summarize(m.tickSeconds)
	local hkStats = BenchStats.summarize(m.housekeepingSeconds)
	local latency = BenchStats.summarize(m.pathLatencies)
	local q = m.queueSamples
	local half = math.floor(#q / 2)
	local firstHalf, secondHalf = {}, {}
	for i, v in q do
		table.insert(if i <= half then firstHalf else secondHalf, v)
	end
	local completed = m.pathSuccess + m.pathNoPath + m.pathErrors
	local npcMinutes = m.npcSeconds / 60
	local function pctOfNpcTicks(value: number): string
		return fmt(if m.npcTicks > 0 then value / m.npcTicks * 100 else 0, 2)
	end

	local fields: { string } = {
		"BENCH_RESULT",
		"run=" .. settings.runId,
		"rig=" .. settings.rig,
		"src=" .. factory.source,
		"n=" .. tostring(settings.count),
		"int=" .. fmt(settings.repathInterval, 2),
		"hz=" .. fmt(settings.aiTickHz, 0),
		"mode=" .. settings.targetMode,
		"pl=" .. tostring(playersAtEnd),
		"warm=" .. fmt(settings.warmupSeconds, 0),
		"meas=" .. fmt(window, 0),
		"churn=" .. fmt(settings.churnPerSecond, 2),
		"alive=" .. tostring(aliveAtEnd),
		-- T1 heartbeat
		"hbAvg=" .. fmt(hb.avg, 2),
		"hbMin1s=" .. fmt(hb.minWindow, 2),
		"hbLow1=" .. fmt(hb.low1, 2),
		-- T2 AI tick (ms)
		"aiAvgMs=" .. fmt(aiStats.mean * 1000, 3),
		"aiP95Ms=" .. fmt(aiStats.p95 * 1000, 3),
		"aiMaxMs=" .. fmt(aiStats.max * 1000, 3),
		"aiTicks=" .. tostring(aiStats.count),
		-- T3 paths
		"pathPerSec=" .. fmt(m.pathStarts / window, 2),
		"pathExpected=" .. fmt(settings.count / settings.repathInterval, 2),
		"pathLatAvgMs=" .. fmt(latency.mean * 1000, 2),
		"pathLatP95Ms=" .. fmt(latency.p95 * 1000, 2),
		"queueMax=" .. tostring(BenchStats.max(q)),
		"queueMaxH1=" .. tostring(BenchStats.max(firstHalf)),
		"queueMaxH2=" .. tostring(BenchStats.max(secondHalf)),
		"queueEnd=" .. tostring(m.queueAfterSamples[#m.queueAfterSamples] or 0),
		"startsPerTick=" .. tostring(ai.maxStartsPerTick),
		-- T4 failures
		"pathCalls=" .. tostring(m.pathStarts),
		"pathDone=" .. tostring(completed),
		"noPath=" .. tostring(m.pathNoPath),
		"noPathPct=" .. fmt(if completed > 0 then m.pathNoPath / completed * 100 else 0, 2),
		"errors=" .. tostring(m.pathErrors),
		"stale=" .. tostring(m.staleResults),
		"blocked=" .. tostring(m.blockedEvents),
		-- QA-01: true no-path ticks only (no path yet); path-ran-out ticks are in exhaustedTickPct
		"noPathTickPct=" .. pctOfNpcTicks(m.noPathTicks),
		-- T5 robustness
		"stuck=" .. tostring(m.stuckEvents),
		"stuckPer100NpcMin=" .. fmt(if npcMinutes > 0 then m.stuckEvents / npcMinutes * 100 else 0, 2),
		"respawn=" .. tostring(m.respawnsStuck + m.respawnsFell),
		"respawnStuck=" .. tostring(m.respawnsStuck),
		"respawnFell=" .. tostring(m.respawnsFell),
		"churns=" .. tostring(m.churns),
		"ownViol=" .. tostring(m.ownershipViolations),
		"ownChecks=" .. tostring(m.ownershipChecks),
		-- server raw stats (units per Stats API reference; record raw, compare rigs)
		"memStartMb=" .. fmt(memStart, 1),
		"memEndMb=" .. fmt(memEnd, 1),
		"physStep=" .. fmt(BenchStats.mean(statsSamples.physicsStep), 5),
		"hbTime=" .. fmt(BenchStats.mean(statsSamples.heartbeatTime), 5),
		"srvDataSendKbps=" .. fmt(BenchStats.mean(statsSamples.dataSend), 2),
		"srvPhysSendKbps=" .. fmt(BenchStats.mean(statsSamples.physicsSend), 2),
	}

	-- per-client reports (BenchClientReport)
	local reports = receiver.getReports()
	table.insert(fields, "clients=" .. tostring(#reports))
	for i, entry in reports do
		local r = entry.report
		table.insert(
			fields,
			string.format(
				"cli%d=%s/%s/%s/%s/%s/%s",
				i,
				fmt(r.fpsAvg, 1),
				fmt(r.fpsMin, 1),
				fmt(r.fpsLow1, 1),
				fmt(r.recvKbps, 2),
				fmt(r.physRecvKbps, 2),
				fmt(r.memMb, 1)
			)
		)
	end

	-- Fields added after the QA review (tests/reports/npc-benchmark-qa.md). Appended at the end so
	-- the order of every earlier field is unchanged.
	local scheduledPerSec = m.pathStartsScheduled / window
	local appended: { string } = {
		-- QA-01: path starts by cause (pathCalls = sum of the three); compare pathSchedPerSec with pathExpected
		"pathScheduled=" .. tostring(m.pathStartsScheduled),
		"pathForced=" .. tostring(m.pathStartsForced),
		"pathBlocked=" .. tostring(m.pathStartsBlocked),
		"pathSchedPerSec=" .. fmt(scheduledPerSec, 2),
		"exhaustedTicks=" .. tostring(m.exhaustedTicks),
		"exhaustedTickPct=" .. pctOfNpcTicks(m.exhaustedTicks),
		"noPathTicks=" .. tostring(m.noPathTicks),
		"npcTicks=" .. tostring(m.npcTicks),
		-- QA-06: queueMax* above are now sampled before dispatch; this is the post-dispatch remainder max
		"queueAfterMax=" .. tostring(BenchStats.max(m.queueAfterSamples)),
		-- QA-07: spawn/respawn/churn/ownership-sweep time, measured apart from the AI tick (aiAvgMs/P95/Max)
		"hkAvgMs=" .. fmt(hkStats.mean * 1000, 3),
		"hkP95Ms=" .. fmt(hkStats.p95 * 1000, 3),
		"hkMaxMs=" .. fmt(hkStats.max * 1000, 3),
		-- QA-12: errors caught inside the AI tick (whole session, not just the window); > 0 = invalid run
		"tickErr=" .. tostring(ai.errorCount()),
		"tickErrMeas=" .. tostring(m.tickErrors),
		-- QA-08: BenchClientReport sends dropped (rate limit, early, duplicate or invalid)
		"dropped=" .. tostring(receiver.droppedCount()),
	}
	for _, field in appended do
		table.insert(fields, field)
	end
	return table.concat(fields, ",")
end

local function sampleStats()
	table.insert(statsSamples.physicsStep, Stats.PhysicsStepTime)
	table.insert(statsSamples.heartbeatTime, Stats.HeartbeatTime)
	table.insert(statsSamples.dataSend, Stats.DataSendKbps)
	table.insert(statsSamples.physicsSend, Stats.PhysicsSendKbps)
end

-- 5. Main loop -------------------------------------------------------------------------------
setPhase("waiting", "waiting")
if settings.targetMode == "players" then
	log("waiting for the first player character (TargetMode=players)")
end

RunService.Heartbeat:Connect(function(dt: number)
	local now = os.clock()
	if bot then
		bot.step(dt)
	end
	if phase == "measure" then
		table.insert(heartbeatDeltas, dt)
		if now >= nextStatsSample then
			nextStatsSample = now + BenchTunables.STATS_SAMPLE_SECONDS
			sampleStats()
		end
	end

	-- AI tick at AiTickHz; a backlog larger than one tick is dropped (no catch-up bursts)
	aiAccumulator += dt
	if aiAccumulator >= tickDt then
		aiAccumulator -= tickDt
		if aiAccumulator > tickDt then
			aiAccumulator = 0
		end
		ai.tick(now, tickDt)
	end

	if phase == "waiting" then
		if bot or #getTargets() > 0 then
			setPhase("warmup", "warmup")
			phaseEndsAt = now + settings.warmupSeconds
			log(string.format("WARMUP (%gs)", settings.warmupSeconds))
		end
	elseif phase == "warmup" then
		if now >= phaseEndsAt then
			setPhase("measure", "measure")
			phaseEndsAt = now + settings.measureSeconds
			heartbeatDeltas = {}
			nextStatsSample = now
			memStart = Stats:GetTotalMemoryUsageMb()
			ai.setMeasuring(true)
			log(string.format("MEASURE START (%gs) alive=%d", settings.measureSeconds, ai.aliveCount()))
		end
	elseif phase == "measure" then
		if now >= phaseEndsAt then
			ai.setMeasuring(false)
			metricsAtEnd = ai.getMetrics()
			memEnd = Stats:GetTotalMemoryUsageMb()
			playersAtEnd = #Players:GetPlayers()
			aliveAtEnd = ai.aliveCount()
			receiver.openWindow()
			setPhase("reporting", "done")
			phaseEndsAt = now + BenchTunables.REPORT_WAIT_SECONDS
			log(
				string.format(
					"MEASURE END: waiting up to %gs for %d client report(s)",
					BenchTunables.REPORT_WAIT_SECONDS,
					playersAtEnd
				)
			)
		end
	elseif phase == "reporting" then
		if receiver.reportCount() >= playersAtEnd or now >= phaseEndsAt then
			setPhase("finished", "finished")
			print(buildResultLine())
			log("result printed. NPCs keep chasing for the feel check; press the autopilot key to drive by hand.")
		end
	end
end)
