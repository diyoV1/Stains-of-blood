--!strict
-- ReportValidation: pure validation + rate limiting for the bench-only BenchClientReport remote
-- (architecture/npc-benchmark.md §5, D-009). No Roblox APIs (Lune-testable).
--
-- Rules (spec §5):
--   * runId: string, 1..16 chars, equal to the current server RunId
--   * fpsAvg, fpsMin, fpsLow1, recvKbps, physRecvKbps, memMb: numbers, finite (no NaN/inf), 0 <= x <= 100000
--   * the measurement window has ended
--   * 1 accepted report per player per run; plus a 1-per-5-s token bucket on every attempt
--   * the sender comes from OnServerEvent's first argument (handled by the caller, never an argument)

export type Report = {
	fpsAvg: number,
	fpsMin: number,
	fpsLow1: number,
	recvKbps: number,
	physRecvKbps: number,
	memMb: number,
}

export type Limits = {
	runId: string,
	runIdMaxLength: number,
	maxNumber: number,
}

local ReportValidation = {}

local NUMBER_FIELDS = { "fpsAvg", "fpsMin", "fpsLow1", "recvKbps", "physRecvKbps", "memMb" }
ReportValidation.NUMBER_FIELDS = NUMBER_FIELDS

local function validNumber(value: unknown, maxNumber: number): boolean
	if type(value) ~= "number" then
		return false
	end
	if value ~= value or value == math.huge or value == -math.huge then
		return false
	end
	return value >= 0 and value <= maxNumber
end

-- Validates the raw remote arguments (everything after the Player). `count` is the real argument
-- count (table.pack(...).n), so trailing/embedded nils are detected. Returns the report or nil + reason.
function ReportValidation.validate(limits: Limits, args: { unknown }, count: number): (Report?, string?)
	if count ~= 1 + #NUMBER_FIELDS then
		return nil, "argument count"
	end
	local runId = args[1]
	if type(runId) ~= "string" then
		return nil, "runId type"
	end
	if #runId == 0 or #runId > limits.runIdMaxLength then
		return nil, "runId length"
	end
	if runId ~= limits.runId then
		return nil, "runId mismatch"
	end
	local values: { number } = {}
	for i = 1, #NUMBER_FIELDS do
		local value = args[i + 1]
		if not validNumber(value, limits.maxNumber) then
			return nil, NUMBER_FIELDS[i] .. " invalid"
		end
		values[i] = value :: number
	end
	local report: Report = {
		fpsAvg = values[1],
		fpsMin = values[2],
		fpsLow1 = values[3],
		recvKbps = values[4],
		physRecvKbps = values[5],
		memMb = values[6],
	}
	return report, nil
end

-- Token bucket: capacity 1, refills one token every `refillSeconds`.
export type Bucket = { tokens: number, last: number }

function ReportValidation.newBucket(now: number): Bucket
	return { tokens = 1, last = now }
end

-- Returns true and consumes a token if one is available at time `now`.
function ReportValidation.take(bucket: Bucket, now: number, refillSeconds: number): boolean
	local elapsed = math.max(0, now - bucket.last)
	bucket.tokens = math.min(1, bucket.tokens + elapsed / refillSeconds)
	bucket.last = now
	if bucket.tokens >= 1 then
		bucket.tokens -= 1
		return true
	end
	return false
end

return ReportValidation
