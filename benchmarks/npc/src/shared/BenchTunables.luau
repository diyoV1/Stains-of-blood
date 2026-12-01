--!strict
-- BenchTunables: fixed bench constants + pure parsing of the BenchConfig attributes
-- (architecture/npc-benchmark.md §4 "Run configuration" and §6 "Tunables", D-009).
-- Bench-only values. NOT game Config. No Roblox APIs (Lune-testable).

local BenchTunables = {}

-- §6 Tunables. Format: value — source — confidence.
BenchTunables.MAX_PATHS_IN_FLIGHT = 16 -- 16 — architecture/npc-benchmark.md §6 — HYPOTHESIS
-- 16 studs/s — architecture/npc-benchmark.md §6 — BO3 speed UNKNOWN; placeholder = Roblox default
-- WalkSpeed 16 (StarterPlayer.CharacterWalkSpeed per Humanoid.WalkSpeed API reference, read 2026-12-01)
BenchTunables.BENCH_SPEED = 16
-- 4 studs — BO3 melee 64 units [DECOMP] STRONGLY SUPPORTED (research/ai/zombie-ai.md) x UNITS_TO_STUDS (D-002 unset)
-- — placeholder, flagged — HYPOTHESIS
BenchTunables.MELEE_STOP_STUDS = 4
BenchTunables.WAYPOINT_REACHED_STUDS = 2 -- 2 — npc-benchmark.md §6 (~half WaypointSpacing 4) — HYPOTHESIS
BenchTunables.AGENT_RADIUS = 2 -- 2 — Roblox pathfinding default [ROBLOX] — npc-benchmark.md §6
BenchTunables.AGENT_HEIGHT = 5 -- 5 — Roblox pathfinding default [ROBLOX] — npc-benchmark.md §6
BenchTunables.WAYPOINT_SPACING = 4 -- 4 — Roblox pathfinding default [ROBLOX] — npc-benchmark.md §3
BenchTunables.DOOR_WIDTH = 6 -- 6 studs — npc-benchmark.md §6 — HYPOTHESIS; must be > 2 x AGENT_RADIUS
-- 2 studs / 5 s — npc-benchmark.md §6 — HYPOTHESIS (BO3 failsafe 24 units / 30 s [DECOMP] STRONGLY SUPPORTED,
-- research/zombies/spawning-and-zones.md, shortened for a 2-minute window)
BenchTunables.STUCK_DISTANCE = 2
BenchTunables.STUCK_WINDOW = 5
BenchTunables.STUCK_DESPAWN_SECONDS = 15 -- 15 — npc-benchmark.md §6 — HYPOTHESIS
BenchTunables.KILL_Y = -50 -- -50 — npc-benchmark.md §6 — HYPOTHESIS (BO3 z < -1000 units, arena-specific)
BenchTunables.SPAWN_PER_TICK = 4 -- 4 — npc-benchmark.md §6 — HYPOTHESIS
BenchTunables.OWNERSHIP_CHECK_SECONDS = 5 -- 5 — npc-benchmark.md §3 "Network ownership" — HYPOTHESIS

-- Implementation details not fixed by the spec (bench-only; HYPOTHESIS).
BenchTunables.STATS_SAMPLE_SECONDS = 1 -- sampling period for Stats.* raw values
BenchTunables.REPORT_WAIT_SECONDS = 10 -- how long the server waits for client reports after MEASURE END
BenchTunables.REPORT_BUCKET_SECONDS = 5 -- BenchClientReport token bucket: 1 token per 5 s — npc-benchmark.md §5
BenchTunables.REPORT_MAX_NUMBER = 100000 -- 0 <= x <= 100000 — npc-benchmark.md §5
BenchTunables.RUN_ID_MAX_LENGTH = 16 -- npc-benchmark.md §4/§5
BenchTunables.LITE_MAX_FORCE = 20000 -- LinearVelocity.MaxForce for rig L — HYPOTHESIS (tune if L is sluggish)
BenchTunables.LITE_ALIGN_RESPONSIVENESS = 40 -- AlignOrientation.Responsiveness for rig L — HYPOTHESIS
BenchTunables.AUTOPILOT_REACHED_STUDS = 4 -- client autopilot loop-point reach distance — HYPOTHESIS
BenchTunables.AUTOPILOT_REISSUE_SECONDS = 1 -- re-issue Humanoid:MoveTo (8 s MoveTo timeout per API ref)
BenchTunables.AUTOPILOT_TOGGLE_KEY = "P" -- Enum.KeyCode name; npc-benchmark.md §3 "Targets"

export type Rig = "H6" | "L" | "H15" | "A"
export type TargetMode = "players" | "bot"

export type Settings = {
	runId: string,
	rig: Rig,
	count: number,
	repathInterval: number,
	aiTickHz: number,
	targetMode: TargetMode,
	warmupSeconds: number,
	measureSeconds: number,
	churnPerSecond: number,
}

-- §4 defaults
BenchTunables.DEFAULTS = table.freeze({
	runId = "M1",
	rig = "H6" :: Rig,
	count = 24,
	repathInterval = 1.0,
	aiTickHz = 10,
	targetMode = "players" :: TargetMode,
	warmupSeconds = 30,
	measureSeconds = 120,
	churnPerSecond = 0,
})

local RIGS: { [string]: Rig } = { H6 = "H6", L = "L", H15 = "H15", A = "A" }
local TARGET_MODES: { [string]: TargetMode } = { players = "players", bot = "bot" }

local function finiteNumber(value: any): number?
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	return value
end

-- Reads a numeric attribute and clamps it to [lo, hi]; records a warning when the value was
-- missing, invalid or out of range.
local function readNumber(
	raw: { [string]: any },
	key: string,
	default: number,
	lo: number,
	hi: number,
	warnings: { string }
): number
	local value = finiteNumber(raw[key])
	if value == nil then
		if raw[key] ~= nil then
			table.insert(
				warnings,
				string.format("%s: invalid value %s, using default %s", key, tostring(raw[key]), tostring(default))
			)
		end
		return default
	end
	local clamped = math.clamp(value, lo, hi)
	if clamped ~= value then
		table.insert(
			warnings,
			string.format(
				"%s: %s out of range [%s, %s], clamped to %s",
				key,
				tostring(value),
				tostring(lo),
				tostring(hi),
				tostring(clamped)
			)
		)
	end
	return clamped
end

-- Parses the BenchConfig attribute table (e.g. from Instance:GetAttributes()).
-- Returns validated settings plus human-readable warnings for anything that was corrected.
function BenchTunables.parseConfig(raw: { [string]: any }): (Settings, { string })
	local d = BenchTunables.DEFAULTS
	local warnings: { string } = {}

	local runId = d.runId
	if type(raw.RunId) == "string" and #raw.RunId > 0 then
		runId = string.sub(raw.RunId, 1, BenchTunables.RUN_ID_MAX_LENGTH)
		if runId ~= raw.RunId then
			table.insert(warnings, "RunId: truncated to " .. tostring(BenchTunables.RUN_ID_MAX_LENGTH) .. " chars")
		end
	elseif raw.RunId ~= nil then
		table.insert(warnings, "RunId: invalid, using default " .. d.runId)
	end
	-- the result line is comma-separated: keep RunId free of separators
	runId = string.gsub(runId, "[,=%s]", "_")

	local rig: Rig = d.rig
	if type(raw.Rig) == "string" and RIGS[raw.Rig] then
		rig = RIGS[raw.Rig]
	elseif raw.Rig ~= nil then
		table.insert(warnings, "Rig: invalid value " .. tostring(raw.Rig) .. ", using default " .. d.rig)
	end

	local targetMode: TargetMode = d.targetMode
	if type(raw.TargetMode) == "string" and TARGET_MODES[raw.TargetMode] then
		targetMode = TARGET_MODES[raw.TargetMode]
	elseif raw.TargetMode ~= nil then
		table.insert(warnings, "TargetMode: invalid value " .. tostring(raw.TargetMode) .. ", using default")
	end

	local settings: Settings = {
		runId = runId,
		rig = rig,
		count = math.floor(readNumber(raw, "Count", d.count, 1, 64, warnings)),
		repathInterval = readNumber(raw, "RepathInterval", d.repathInterval, 0.25, 5, warnings),
		aiTickHz = readNumber(raw, "AiTickHz", d.aiTickHz, 5, 30, warnings),
		targetMode = targetMode,
		warmupSeconds = readNumber(raw, "WarmupSeconds", d.warmupSeconds, 10, 3600, warnings),
		measureSeconds = readNumber(raw, "MeasureSeconds", d.measureSeconds, 60, 3600, warnings),
		churnPerSecond = readNumber(raw, "ChurnPerSecond", d.churnPerSecond, 0, 5, warnings),
	}
	return settings, warnings
end

return BenchTunables
