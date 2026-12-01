--!strict
-- ZoneService: zone graph, flags, player occupancy and the active spawn list.
-- Spec: architecture/game-systems.md (ZoneService row, D-003, APPROVED), architecture/map-markers.md sections 2, 5
-- (APPROVED, D-011); go-ahead D-010. Research: research/zombies/spawning-and-zones.md [DECOMP] STRONGLY SUPPORTED
-- (1 s update; active = occupied enabled zones + enabled linked neighbours; fallback to the start zone).
--
-- Pure rules live in shared/ZoneGraph (unit-tested). This module only gathers player positions and wires signals.
-- Occupancy is pure maths (no physics queries): a player's HumanoidRootPart position is tested against every
-- zone part with part.CFrame:PointToObjectSpace and half the Size (markers have CanQuery = false).
--
-- Lifecycle: init() builds the graph from MapMarkers (no yield); start() runs the 1 s update loop.
-- Dead players (Humanoid.Health <= 0) are not counted. [ROBLOX] HYPOTHESIS until PlayerStateService owns states.
-- Flags are set by setFlag(); the future InteractionService calls it after a validated door purchase.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Signal = require(Shared:WaitForChild("Signal"))
local ZoneGraph = require(Shared:WaitForChild("ZoneGraph"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))

local ZoneService = {}

-- Fired as (activeZoneIds: { string }) when the active zone set changes (flag set, player moved between zones).
ZoneService.Changed = Signal.new()

local initialised = false
local started = false
local graph: ZoneGraph.ZoneGraph? = nil
local volumesByZone: { [string]: { BasePart } } = {}
local spawns: { any } = {}
local occupied: { string } = {}
local activeKey = ""
local activeSpawns: { any } = table.freeze({})
local activeList: { string } = table.freeze({})
local loopToken = 0

local function currentGraph(): ZoneGraph.ZoneGraph
	return assert(graph, "[ZoneService] used before init()")
end

-- Zone ids that contain at least one living player's root part.
local function findOccupiedZones(): { string }
	local set: { [string]: boolean } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			local position = root.Position
			for zoneId, parts in volumesByZone do
				if not set[zoneId] then
					for _, part in parts do
						local l = part.CFrame:PointToObjectSpace(position)
						local s = part.Size
						if ZoneGraph.insideBox(l.X, l.Y, l.Z, s.X, s.Y, s.Z) then
							set[zoneId] = true
							break
						end
					end
				end
			end
		end
	end
	local list: { string } = {}
	for zoneId in set do
		table.insert(list, zoneId)
	end
	table.sort(list)
	return list
end

-- Recomputes occupancy, the active zones and the active spawn list; fires Changed when the active zone set differs.
function ZoneService.refresh()
	local g = currentGraph()
	occupied = findOccupiedZones()
	local set = g.computeActive(occupied)
	local list = g.computeActiveList(occupied)
	local key = table.concat(list, ",")
	activeSpawns = table.freeze(ZoneGraph.filterByZone(spawns, set, function(s: any)
		return s.zoneId
	end))
	if key ~= activeKey then
		activeKey = key
		activeList = table.freeze(list)
		ZoneService.Changed.fire(activeList)
	end
end

function ZoneService.init()
	if initialised then
		return
	end
	initialised = true
	assert(MapMarkers.hasMap(), "[ZoneService] init() requires a loaded map")

	local zoneDefs: { ZoneGraph.ZoneDef } = {}
	local seen: { [string]: boolean } = {}
	for _, z in MapMarkers.getZones() do
		local parts = volumesByZone[z.zoneId]
		if parts == nil then
			parts = {}
			volumesByZone[z.zoneId] = parts
		end
		table.insert(parts, z.ref :: BasePart)
		if not seen[z.zoneId] then
			seen[z.zoneId] = true
			table.insert(zoneDefs, { zoneId = z.zoneId, enableFlag = z.enableFlag })
		end
	end
	local links: { ZoneGraph.LinkDef } = {}
	for _, d in MapMarkers.getDoors() do
		table.insert(links, { zoneA = d.zoneA, zoneB = d.zoneB, flag = d.flag, oneWay = d.oneWay })
	end
	for _, l in MapMarkers.getZoneLinks() do
		table.insert(links, { zoneA = l.zoneA, zoneB = l.zoneB, flag = l.flag, oneWay = l.oneWay })
	end
	graph = ZoneGraph.new({ zones = zoneDefs, links = links, startZoneId = MapMarkers.getStartZoneId() })
	spawns = MapMarkers.getZombieSpawns()
	ZoneService.refresh()
end

-- Starts the periodic update (Config.ZONE_UPDATE_INTERVAL, 1 s).
function ZoneService.start()
	assert(initialised, "[ZoneService] start() called before init()")
	if started then
		return
	end
	started = true
	loopToken += 1
	local token = loopToken
	task.spawn(function()
		while loopToken == token do
			task.wait(Config.ZONE_UPDATE_INTERVAL)
			if loopToken ~= token then
				break
			end
			ZoneService.refresh()
		end
	end)
end

-- Sets or clears a flag (e.g. "door_d1_open"). Recomputes immediately. Returns true if the flag value changed.
function ZoneService.setFlag(name: string, value: boolean): boolean
	assert(type(name) == "string" and name ~= "", "[ZoneService] setFlag: name must be a non-empty string")
	local changed = currentGraph().setFlag(name, value)
	if changed then
		ZoneService.refresh()
	end
	return changed
end

function ZoneService.hasFlag(name: string): boolean
	return currentGraph().hasFlag(name)
end

function ZoneService.isZoneEnabled(zoneId: string): boolean
	return currentGraph().isEnabled(zoneId)
end

-- Active ZombieSpawn records (read-only, replaced on each refresh). Empty only if the start zone has no spawns.
function ZoneService.getActiveSpawns(): { any }
	return activeSpawns
end

-- Sorted ids of the active zones (read-only).
function ZoneService.getActiveZones(): { string }
	return activeList
end

-- Sorted ids of zones that currently contain a living player (copy).
function ZoneService.getOccupiedZones(): { string }
	return table.clone(occupied)
end

return ZoneService
