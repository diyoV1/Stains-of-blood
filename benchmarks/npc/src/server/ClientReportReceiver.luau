--!strict
-- ClientReportReceiver: server side of the bench-only BenchClientReport remote
-- (architecture/npc-benchmark.md §5, D-009). Never shipped; not part of architecture/networking.md.
-- Invalid / early / duplicate / rate-limited reports are dropped silently (no error spam).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BenchTunables = require(ReplicatedStorage.NpcBenchShared.BenchTunables)
local ReportValidation = require(script.Parent.ReportValidation)

export type Report = ReportValidation.Report

export type Receiver = {
	-- Called by Bench when MEASURE END is reached; reports are rejected before this.
	openWindow: () -> (),
	-- Accepted reports, keyed by player name, in arrival order.
	getReports: () -> { { player: string, report: Report } },
	reportCount: () -> number,
	-- Sends dropped so far (rate-limited, before the window, duplicate or invalid); printed in BENCH_RESULT (QA-08).
	droppedCount: () -> number,
	destroy: () -> (),
}

local ClientReportReceiver = {}

function ClientReportReceiver.new(remote: RemoteEvent, runId: string): Receiver
	local windowOpen = false
	local accepted: { [number]: boolean } = {} -- by UserId: one report per player per run, even after a rejoin
	local buckets: { [Player]: ReportValidation.Bucket } = {}
	local reports: { { player: string, report: Report } } = {}
	local dropped = 0
	local limits: ReportValidation.Limits = {
		runId = runId,
		runIdMaxLength = BenchTunables.RUN_ID_MAX_LENGTH,
		maxNumber = BenchTunables.REPORT_MAX_NUMBER,
	}

	local connections: { RBXScriptConnection } = {}

	table.insert(
		connections,
		remote.OnServerEvent:Connect(function(player: Player, ...: unknown)
			-- the sender is the engine-provided first argument; no player argument is accepted
			local now = os.clock()
			local bucket = buckets[player]
			if bucket == nil then
				bucket = ReportValidation.newBucket(now)
				buckets[player] = bucket
			end
			if not ReportValidation.take(bucket, now, BenchTunables.REPORT_BUCKET_SECONDS) then
				dropped += 1
				return
			end
			if not windowOpen or accepted[player.UserId] then
				dropped += 1
				return
			end
			local packed = table.pack(...)
			local report = ReportValidation.validate(limits, packed :: any, packed.n)
			if report == nil then
				dropped += 1
				return
			end
			accepted[player.UserId] = true
			table.insert(reports, { player = player.Name, report = report })
		end)
	)

	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			buckets[player] = nil
		end)
	)

	local function openWindow()
		windowOpen = true
	end

	local function getReports()
		return reports
	end

	local function reportCount(): number
		return #reports
	end

	local function droppedCount(): number
		return dropped
	end

	local function destroy()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if dropped > 0 then
			print(string.format("[NpcBench] BenchClientReport: %d report(s) dropped", dropped))
		end
	end

	return {
		openWindow = openWindow,
		getReports = getReports,
		reportCount = reportCount,
		droppedCount = droppedCount,
		destroy = destroy,
	}
end

return ClientReportReceiver
