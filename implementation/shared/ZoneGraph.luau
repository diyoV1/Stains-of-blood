--!strict
-- ZoneGraph: pure zone graph, flag set and active-zone rule (no Roblox APIs, runs under Lune).
-- Spec: architecture/game-systems.md (ZoneService, D-003) and architecture/map-markers.md sections 3.4/3.5/5.
-- Research: research/zombies/spawning-and-zones.md [DECOMP] STRONGLY SUPPORTED:
--   * a zone is enabled when it has no EnableFlag or that flag is set (a comma list "a,b" = any one, D-027);
--   * active zones = every enabled zone that contains a player + every enabled zone linked to one of them
--     through a link that is currently open (link flag empty or set; one-way links only from A to B);
--   * if no player is in an enabled zone, the start zone is used instead (fallback).
-- Whether the fallback start zone also activates its neighbours is not stated in the research; we treat it exactly
-- like an occupied zone (neighbours included). [HYPOTHESIS]

export type ZoneDef = { zoneId: string, enableFlag: string }
export type LinkDef = { zoneA: string, zoneB: string, flag: string, oneWay: boolean }
export type Spec = { zones: { ZoneDef }, links: { LinkDef }, startZoneId: string }

export type ZoneGraph = {
	setFlag: (name: string, value: boolean) -> boolean,
	hasFlag: (name: string) -> boolean,
	isEnabled: (zoneId: string) -> boolean,
	hasZone: (zoneId: string) -> boolean,
	-- Set (zoneId -> true) of active zones for the given occupied zones (may contain unknown/disabled ids).
	computeActive: (occupied: { string }) -> { [string]: boolean },
	-- Sorted list form of computeActive.
	computeActiveList: (occupied: { string }) -> { string },
}

local ZoneGraph = {}

-- True when a point, given in the box's local space, lies inside a box of the given full size (boundary inclusive).
function ZoneGraph.insideBox(lx: number, ly: number, lz: number, sx: number, sy: number, sz: number): boolean
	return math.abs(lx) <= sx / 2 and math.abs(ly) <= sy / 2 and math.abs(lz) <= sz / 2
end

-- Filters `items` (each with a zoneId field) to those whose zone is in the `active` set. Order is preserved.
function ZoneGraph.filterByZone<T>(items: { T }, active: { [string]: boolean }, getZoneId: (T) -> string): { T }
	local out: { T } = {}
	for _, item in items do
		if active[getZoneId(item)] then
			table.insert(out, item)
		end
	end
	return out
end

function ZoneGraph.new(spec: Spec): ZoneGraph
	local enableFlagOf: { [string]: string } = {}
	for _, z in spec.zones do
		enableFlagOf[z.zoneId] = z.enableFlag
	end
	if enableFlagOf[spec.startZoneId] == nil then
		error("ZoneGraph: start zone '" .. spec.startZoneId .. "' is not a zone", 2)
	end

	-- Directed edges: from -> list of { to, flag }.
	local edges: { [string]: { { to: string, flag: string } } } = {}
	local function addEdge(from: string, to: string, flag: string)
		if enableFlagOf[from] == nil or enableFlagOf[to] == nil then
			error(string.format("ZoneGraph: link refers to unknown zone (%s -> %s)", from, to), 3)
		end
		local list = edges[from]
		if list == nil then
			list = {}
			edges[from] = list
		end
		table.insert(list, { to = to, flag = flag })
	end
	for _, l in spec.links do
		addEdge(l.zoneA, l.zoneB, l.flag)
		if not l.oneWay then
			addEdge(l.zoneB, l.zoneA, l.flag)
		end
	end

	local flags: { [string]: boolean } = {}

	local function hasFlag(name: string): boolean
		return flags[name] == true
	end

	local function isEnabled(zoneId: string): boolean
		local flag = enableFlagOf[zoneId]
		if flag == nil then
			return false
		end
		if flag == "" or flags[flag] == true then
			return true
		end
		-- D-027: "a,b" = enabled by ANY listed flag (zones reachable through two doors)
		for name in string.gmatch(flag, "[^,%s]+") do
			if flags[name] == true then
				return true
			end
		end
		return false
	end

	local function computeActive(occupied: { string }): { [string]: boolean }
		local seeds: { string } = {}
		for _, zoneId in occupied do
			if isEnabled(zoneId) then
				table.insert(seeds, zoneId)
			end
		end
		if #seeds == 0 then
			seeds = { spec.startZoneId }
		end
		local active: { [string]: boolean } = {}
		for _, zoneId in seeds do
			active[zoneId] = true
			for _, edge in edges[zoneId] or {} do
				if (edge.flag == "" or flags[edge.flag] == true) and isEnabled(edge.to) then
					active[edge.to] = true
				end
			end
		end
		return active
	end

	local graph: ZoneGraph = {
		setFlag = function(name: string, value: boolean): boolean
			local before = flags[name] == true
			flags[name] = if value then true else nil
			return before ~= value
		end,
		hasFlag = hasFlag,
		isEnabled = isEnabled,
		hasZone = function(zoneId: string): boolean
			return enableFlagOf[zoneId] ~= nil
		end,
		computeActive = computeActive,
		computeActiveList = function(occupied: { string }): { string }
			local list: { string } = {}
			for zoneId in computeActive(occupied) do
				table.insert(list, zoneId)
			end
			table.sort(list)
			return list
		end,
	}
	return graph
end

return table.freeze(ZoneGraph)
