--!strict
-- RepathScheduler: pure path-recompute scheduler for the NPC benchmark
-- (architecture/npc-benchmark.md §3 "Path recompute (throttled + staggered)", D-009).
-- No Roblox APIs: unit-tested under Lune (benchmarks/npc/tests/RepathScheduler.spec.luau).
--
-- Rules implemented:
--   * Each NPC has `nextRepathAt`. Initial value is staggered: start + ((i - 1) / N) * interval.
--   * A recompute is due when now >= nextRepathAt ("scheduled"), or when `requestNow` was called
--     ("blocked": Path.Blocked ahead of the agent; "forced": waypoints ran out while out of range).
--     If both apply when the NPC is enqueued, the start counts as "scheduled".
--   * Budget per tick: at most `maxStartsPerTick` new calls and `maxInFlight` concurrent calls.
--     Due calls over budget wait in a FIFO queue (queue length is a metric). `queueBeforeDispatch`
--     holds the queue length of the last tick measured after enqueuing and BEFORE dispatching
--     (QA-06: the true per-tick peak; `queueLength()` after `tick` is the post-dispatch remainder).
--   * At most one call in flight per NPC. Re-arming when a call starts (QA-04):
--       - scheduled start: nextRepathAt = nextRepathAt + interval (fixed grid of due times), so
--         heartbeat jitter (AI ticks land late by up to one tick) does not stretch the real interval and
--         the long-run rate stays N / interval. Only if that grid time has already passed (the start was
--         delayed by more than one interval, i.e. the budget is saturated) is the missed slot dropped and
--         the grid restarted at now + interval, so one NPC never gets back-to-back calls to catch up.
--         (Equivalent to the QA-04 suggestion max(nextRepathAt + interval, now) except in that
--         saturated case, where it avoids an immediate re-queue.)
--       - forced / blocked start: nextRepathAt = now + interval. The NPC just got a fresh path, so the
--         next periodic recompute is one full interval away (this deliberately moves it off its grid).
--   * Every started call gets a unique request id. A completion is "fresh" only if the NPC still
--     exists and the id is its latest request; otherwise the result is stale and must be discarded.
--     The in-flight slot is released either way.

-- Why a call was started (QA-01): periodic schedule, Path.Blocked ahead, or path ran out ("forced").
export type StartKind = "scheduled" | "forced" | "blocked"
-- Reason passed to `requestNow`.
export type ForceReason = "forced" | "blocked"

export type Start = { npcId: number, requestId: number, kind: StartKind }

type Entry = {
	nextRepathAt: number,
	queued: boolean,
	inFlightRequest: number?,
	latestRequest: number,
	forceReason: ForceReason?, -- pending requestNow reason (nil = none)
	queuedKind: StartKind, -- kind decided when the entry was enqueued
}

export type Params = {
	interval: number,
	maxStartsPerTick: number,
	maxInFlight: number,
}

local RepathScheduler = {}
RepathScheduler.__index = RepathScheduler

export type RepathScheduler = typeof(setmetatable(
	{} :: {
		_params: Params,
		_entries: { [number]: Entry },
		_order: { number },
		_queue: { number },
		_queueHead: number,
		_inFlight: { [number]: number }, -- requestId -> npcId
		_inFlightCount: number,
		_nextRequestId: number,
		startedTotal: number,
		queueBeforeDispatch: number,
	},
	RepathScheduler
))

-- MAX_PATH_STARTS_PER_TICK = ceil(N / (interval * tickHz)) + 2 — architecture/npc-benchmark.md §6 — HYPOTHESIS
function RepathScheduler.defaultStartsPerTick(count: number, interval: number, tickHz: number): number
	return math.ceil(count / (interval * tickHz)) + 2
end

-- Stagger offset for NPC `index` (1-based) of `total`: ((index - 1) / total) * interval.
function RepathScheduler.staggerOffset(index: number, total: number, interval: number): number
	if total <= 0 then
		return 0
	end
	return ((index - 1) / total) * interval
end

function RepathScheduler.new(params: Params): RepathScheduler
	assert(params.interval > 0, "interval must be > 0")
	assert(params.maxStartsPerTick >= 1, "maxStartsPerTick must be >= 1")
	assert(params.maxInFlight >= 1, "maxInFlight must be >= 1")
	local self = setmetatable({
		_params = params,
		_entries = {},
		_order = {},
		_queue = {},
		_queueHead = 1,
		_inFlight = {},
		_inFlightCount = 0,
		_nextRequestId = 0,
		startedTotal = 0,
		queueBeforeDispatch = 0,
	}, RepathScheduler)
	return self
end

-- Registers an NPC whose first recompute is due at `firstDueAt`. Ids must be unique per spawn.
function RepathScheduler.add(self: RepathScheduler, npcId: number, firstDueAt: number)
	assert(self._entries[npcId] == nil, "duplicate npcId")
	self._entries[npcId] = {
		nextRepathAt = firstDueAt,
		queued = false,
		inFlightRequest = nil,
		latestRequest = 0,
		forceReason = nil,
		queuedKind = "scheduled",
	}
	table.insert(self._order, npcId)
end

-- Unregisters an NPC. Any in-flight call keeps its slot until `complete` is called, and is then stale.
function RepathScheduler.remove(self: RepathScheduler, npcId: number)
	if self._entries[npcId] == nil then
		return
	end
	self._entries[npcId] = nil
	local index = table.find(self._order, npcId)
	if index then
		-- order does not matter for correctness; swap-remove keeps this O(1) after the find
		self._order[index] = self._order[#self._order]
		self._order[#self._order] = nil
	end
	-- queued ids for removed NPCs are skipped lazily in `tick`
end

-- Marks a recompute as due immediately. `reason` defaults to "forced" (waypoints ran out); pass
-- "blocked" for Path.Blocked ahead of the agent. Ignored while a call for this NPC is already queued
-- or in flight. If a request is already pending, the first reason is kept.
function RepathScheduler.requestNow(self: RepathScheduler, npcId: number, reason: ForceReason?)
	local entry = self._entries[npcId]
	if entry == nil or entry.queued or entry.inFlightRequest ~= nil or entry.forceReason ~= nil then
		return
	end
	local resolved: ForceReason = if reason == "blocked" then "blocked" else "forced"
	entry.forceReason = resolved
end

function RepathScheduler.has(self: RepathScheduler, npcId: number): boolean
	return self._entries[npcId] ~= nil
end

function RepathScheduler.isBusy(self: RepathScheduler, npcId: number): boolean
	local entry = self._entries[npcId]
	return entry ~= nil and (entry.queued or entry.inFlightRequest ~= nil)
end

function RepathScheduler.queueLength(self: RepathScheduler): number
	local count = 0
	for i = self._queueHead, #self._queue do
		local entry = self._entries[self._queue[i]]
		if entry and entry.queued then
			count += 1
		end
	end
	return count
end

function RepathScheduler.inFlightCount(self: RepathScheduler): number
	return self._inFlightCount
end

local function compactQueue(self: RepathScheduler)
	if self._queueHead > 64 and self._queueHead > #self._queue / 2 then
		local remaining = {}
		for i = self._queueHead, #self._queue do
			table.insert(remaining, self._queue[i])
		end
		self._queue = remaining
		self._queueHead = 1
	end
end

-- Advances the scheduler to time `now`: enqueues every due NPC (in registration order),
-- then starts as many queued calls as the per-tick and in-flight budgets allow (FIFO).
-- Returns the calls the caller must start now.
function RepathScheduler.tick(self: RepathScheduler, now: number): { Start }
	for _, npcId in self._order do
		local entry = self._entries[npcId]
		if entry and not entry.queued and entry.inFlightRequest == nil then
			local reason = entry.forceReason
			local due = now >= entry.nextRepathAt
			if due or reason ~= nil then
				entry.queued = true
				local kind: StartKind = "scheduled"
				if not due and reason == "blocked" then
					kind = "blocked"
				elseif not due then
					kind = "forced"
				end
				entry.queuedKind = kind
				entry.forceReason = nil
				table.insert(self._queue, npcId)
			end
		end
	end
	self.queueBeforeDispatch = self:queueLength()

	local starts: { Start } = {}
	local params = self._params
	while self._queueHead <= #self._queue do
		if #starts >= params.maxStartsPerTick or self._inFlightCount >= params.maxInFlight then
			break
		end
		local npcId = self._queue[self._queueHead]
		self._queueHead += 1
		local entry = self._entries[npcId]
		if entry and entry.queued then
			entry.queued = false
			self._nextRequestId += 1
			local requestId = self._nextRequestId
			entry.inFlightRequest = requestId
			entry.latestRequest = requestId
			local kind = entry.queuedKind
			if kind == "scheduled" then
				local gridNext = entry.nextRepathAt + params.interval
				entry.nextRepathAt = if gridNext > now then gridNext else now + params.interval
			else
				entry.nextRepathAt = now + params.interval
			end
			self._inFlight[requestId] = npcId
			self._inFlightCount += 1
			self.startedTotal += 1
			table.insert(starts, { npcId = npcId, requestId = requestId, kind = kind })
		end
	end
	compactQueue(self)
	return starts
end

-- Reports that call `requestId` finished (success, NoPath or error). Releases its in-flight slot.
-- Returns true if the result is fresh and should be applied, false if it is stale.
function RepathScheduler.complete(self: RepathScheduler, requestId: number): boolean
	local npcId = self._inFlight[requestId]
	if npcId == nil then
		return false
	end
	self._inFlight[requestId] = nil
	self._inFlightCount -= 1
	local entry = self._entries[npcId]
	if entry == nil then
		return false
	end
	if entry.inFlightRequest == requestId then
		entry.inFlightRequest = nil
	end
	return entry.latestRequest == requestId
end

return RepathScheduler
