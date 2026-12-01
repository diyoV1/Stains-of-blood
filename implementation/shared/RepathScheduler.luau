--!strict
-- RepathScheduler: pure path-recompute scheduler for ZombieAIService (staggered, budgeted, stale-safe).
-- Spec: architecture/game-systems.md (ZombieAIService), D-005 PROVISIONAL. No Roblox APIs (Lune-testable).
-- Ideas proven by the NPC benchmark (D-009, QA fixes), re-implemented here:
--   * Each zombie has a due time; scheduled starts re-arm on a FIXED grid (due + interval) so tick jitter does not
--     stretch the interval. If the grid slot is already past (budget saturated) the grid restarts at now + interval.
--   * Forced / blocked starts re-arm at now + interval.
--   * Per tick at most maxStartsPerTick new calls and maxInFlight concurrent calls; the rest wait in a FIFO queue.
--   * One call in flight per zombie; every call has a unique request id; a completion is fresh only if the zombie
--     still exists and the id is its latest request.

export type StartKind = "scheduled" | "forced" | "blocked"
export type ForceReason = "forced" | "blocked"
export type Start = { id: number, requestId: number, kind: StartKind }
export type Params = { interval: number, maxStartsPerTick: number, maxInFlight: number }

type Entry = {
	nextAt: number,
	queued: boolean,
	inFlight: number?,
	latest: number,
	force: ForceReason?,
	queuedKind: StartKind,
}

export type Scheduler = {
	add: (id: number, firstDueAt: number) -> (),
	remove: (id: number) -> (),
	requestNow: (id: number, reason: ForceReason?) -> (),
	tick: (now: number) -> { Start },
	complete: (requestId: number) -> boolean,
	has: (id: number) -> boolean,
	queueLength: () -> number,
	inFlightCount: () -> number,
}

local RepathScheduler = {}

-- Stagger offset for item `index` (1-based) of `total`: ((index - 1) / total) * interval.
function RepathScheduler.staggerOffset(index: number, total: number, interval: number): number
	if total <= 0 then
		return 0
	end
	return ((index - 1) / total) * interval
end

function RepathScheduler.new(params: Params): Scheduler
	assert(params.interval > 0, "interval must be > 0")
	assert(params.maxStartsPerTick >= 1, "maxStartsPerTick must be >= 1")
	assert(params.maxInFlight >= 1, "maxInFlight must be >= 1")

	local entries: { [number]: Entry } = {}
	local order: { number } = {}
	local queue: { number } = {}
	local head = 1
	local inFlight: { [number]: number } = {} -- requestId -> id
	local inFlightCount = 0
	local nextRequest = 0

	local function add(id: number, firstDueAt: number)
		assert(entries[id] == nil, "duplicate id")
		entries[id] =
			{ nextAt = firstDueAt, queued = false, inFlight = nil, latest = 0, force = nil, queuedKind = "scheduled" }
		table.insert(order, id)
	end

	local function remove(id: number)
		if entries[id] == nil then
			return
		end
		entries[id] = nil
		local index = table.find(order, id)
		if index then
			order[index] = order[#order]
			order[#order] = nil
		end
		-- queued ids of removed zombies are skipped lazily in tick
	end

	local function requestNow(id: number, reason: ForceReason?)
		local e = entries[id]
		if e == nil or e.queued or e.inFlight ~= nil or e.force ~= nil then
			return
		end
		e.force = if reason == "blocked" then "blocked" else "forced"
	end

	local function queueLength(): number
		local n = 0
		for i = head, #queue do
			local e = entries[queue[i]]
			if e and e.queued then
				n += 1
			end
		end
		return n
	end

	local function tick(now: number): { Start }
		for _, id in order do
			local e = entries[id]
			if e and not e.queued and e.inFlight == nil then
				local due = now >= e.nextAt
				local reason = e.force
				if due or reason ~= nil then
					e.queued = true
					e.queuedKind = if due then "scheduled" elseif reason == "blocked" then "blocked" else "forced"
					e.force = nil
					table.insert(queue, id)
				end
			end
		end

		local starts: { Start } = {}
		while head <= #queue do
			if #starts >= params.maxStartsPerTick or inFlightCount >= params.maxInFlight then
				break
			end
			local id = queue[head]
			head += 1
			local e = entries[id]
			if e and e.queued then
				e.queued = false
				nextRequest += 1
				e.inFlight = nextRequest
				e.latest = nextRequest
				if e.queuedKind == "scheduled" then
					local grid = e.nextAt + params.interval
					e.nextAt = if grid > now then grid else now + params.interval
				else
					e.nextAt = now + params.interval
				end
				inFlight[nextRequest] = id
				inFlightCount += 1
				table.insert(starts, { id = id, requestId = nextRequest, kind = e.queuedKind })
			end
		end

		if head > 64 and head > #queue / 2 then
			local rest: { number } = {}
			for i = head, #queue do
				table.insert(rest, queue[i])
			end
			queue = rest
			head = 1
		end
		return starts
	end

	local function complete(requestId: number): boolean
		local id = inFlight[requestId]
		if id == nil then
			return false
		end
		inFlight[requestId] = nil
		inFlightCount -= 1
		local e = entries[id]
		if e == nil then
			return false
		end
		if e.inFlight == requestId then
			e.inFlight = nil
		end
		return e.latest == requestId
	end

	return {
		add = add,
		remove = remove,
		requestNow = requestNow,
		tick = tick,
		complete = complete,
		has = function(id: number): boolean
			return entries[id] ~= nil
		end,
		queueLength = queueLength,
		inFlightCount = function(): number
			return inFlightCount
		end,
	}
end

return table.freeze(RepathScheduler)
