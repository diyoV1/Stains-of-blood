--!strict
-- MapMarkers: the single reader of map markers (architecture/map-markers.md, APPROVED, D-011; go-ahead D-010).
-- Reads every tagged instance under Workspace.Map once at init(), converts them to plain tables, validates them
-- with the pure MarkerSchema, and errors with ALL messages if the map is invalid (a broken map must fail loudly).
-- Then hides/disables the marker parts (section 2), registers the collision groups (section 9.1) and exposes
-- read-only marker data. Holds no game state. No Workspace.Map -> warning, hasMap() == false, nothing else runs
-- (lets the menu-only default.project.json experience start without a map).
--
-- Lifecycle: init() reads, validates and applies; it does not yield. start() has nothing to do.
-- Records returned by the getters (and their lists) are frozen; `ref` holds the Instance.
--
-- Collision groups (section 9.1, [ROBLOX] HYPOTHESIS): Players, Zombies, PlayerBlocker are registered here;
-- PlayerBlocker and Zombies do not collide. Registration uses PhysicsService (UNVERIFIED in Studio, see hand-off).

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local MarkerSchema = require(Shared:WaitForChild("MarkerSchema"))

local MARKER_TRANSPARENCY_DEBUG = 0.7 -- same as the authored value (map-markers.md section 2)

local MapMarkers = {}

MapMarkers.COLLISION_GROUPS = table.freeze({
	Players = "Players",
	Zombies = "Zombies",
	ZombieHeads = "ZombieHeads", -- run item 2: zombie heads + hitboxes; world yes, players no (ZombieBodyConfig.HEAD_GROUP)
	PlayerBlocker = "PlayerBlocker",
})

local initialised = false
local loaded = false
local data: MarkerSchema.MapData? = nil

local function classMap(parent: Instance): { [string]: string }
	local map: { [string]: string } = {}
	for _, child in parent:GetChildren() do
		map[child.Name] = child.ClassName
	end
	return map
end

local function describe(inst: Instance, tag: string): MarkerSchema.RawMarker
	local raw: MarkerSchema.RawMarker = {
		tag = tag,
		name = inst:GetFullName(),
		className = inst.ClassName,
		ref = inst,
		attributes = inst:GetAttributes(),
	}
	if inst:IsA("Part") then
		raw.isBlock = inst.Shape == Enum.PartType.Block
	end
	if tag == "Barricade" and inst:IsA("Model") then
		raw.children = classMap(inst)
		local frame = inst.PrimaryPart
		if frame ~= nil then
			raw.frameChildren = classMap(frame)
		end
	end
	return raw
end

-- Disables physics/queries on a marker part and hides it (unless DEBUG_SHOW_MARKERS).
local function hideMarker(inst: Instance)
	if not inst:IsA("BasePart") then
		warn("[MapMarkers] marker is not a BasePart, cannot hide: " .. inst:GetFullName())
		return
	end
	inst.Anchored = true
	inst.CanCollide = false
	inst.CanTouch = false
	inst.CanQuery = false
	inst.CastShadow = false
	inst.Transparency = if Config.DEBUG_SHOW_MARKERS then MARKER_TRANSPARENCY_DEBUG else 1
end

local function registerGroup(name: string)
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end

local function applyCollisionGroups(map: MarkerSchema.MapData)
	for _, name in MapMarkers.COLLISION_GROUPS do
		registerGroup(name)
	end
	PhysicsService:CollisionGroupSetCollidable(
		MapMarkers.COLLISION_GROUPS.PlayerBlocker,
		MapMarkers.COLLISION_GROUPS.Zombies,
		false
	)
	-- run item 2: a player can never rest on a zombie's head (the push-off in MovementController handles shoulders)
	local heads = MapMarkers.COLLISION_GROUPS.ZombieHeads
	PhysicsService:CollisionGroupSetCollidable(heads, MapMarkers.COLLISION_GROUPS.Players, false)
	PhysicsService:CollisionGroupSetCollidable(heads, MapMarkers.COLLISION_GROUPS.PlayerBlocker, false)
	-- Re-assign explicitly: the group name saved in the place file may not have been registered at load time.
	for _, barricade in map.barricades do
		local model = barricade.ref :: Model
		local blocker = model:FindFirstChild("PlayerBlocker")
		if blocker and blocker:IsA("BasePart") then
			blocker.CollisionGroup = MapMarkers.COLLISION_GROUPS.PlayerBlocker
		end
	end
end

local function applyHiding(map: MarkerSchema.MapData)
	for _, z in map.zones do
		hideMarker(z.ref :: Instance)
	end
	for _, s in map.zombieSpawns do
		hideMarker(s.ref :: Instance)
	end
	for _, l in map.zoneLinks do
		hideMarker(l.ref :: Instance)
	end
	for _, p in map.playerSpawns do
		hideMarker(p.ref :: Instance)
	end
	for _, s in map.interactSlots do
		hideMarker(s.ref :: Instance)
	end
	for _, h in map.hazards do
		hideMarker(h.ref :: Instance)
	end
	for _, b in map.barricades do
		local model = b.ref :: Model
		hideMarker(model.PrimaryPart :: BasePart)
		-- extra boards beyond Config.BARRICADE_BOARD_COUNT are hidden (section 3.3)
		for i = Config.BARRICADE_BOARD_COUNT + 1, b.boardCount do
			local board = model:FindFirstChild("Board" .. tostring(i))
			if board and board:IsA("BasePart") then
				board.CanCollide = false
				board.CanQuery = false
				board.Transparency = 1
			end
		end
	end
end

local function freezeAll<T>(list: { T }): { T }
	for _, record in list :: { any } do
		table.freeze(record)
	end
	return table.freeze(list)
end

-- Reads, validates and applies the map. Errors (all messages) if invalid. Does not yield.
function MapMarkers.init()
	if initialised then
		return
	end
	initialised = true

	local map = Workspace:FindFirstChild("Map")
	if map == nil then
		warn("[MapMarkers] Workspace.Map not found: no zones, spawns or markers. Zone/spawn services will not run.")
		return
	end

	local raws: { MarkerSchema.RawMarker } = {}
	for _, tag in MarkerSchema.TAGS do
		for _, inst in CollectionService:GetTagged(tag) do
			if inst:IsDescendantOf(map) then
				table.insert(raws, describe(inst, tag))
			else
				warn(
					string.format(
						"[MapMarkers] tag %s on %s is outside Workspace.Map: ignored",
						tag,
						inst:GetFullName()
					)
				)
			end
		end
	end
	-- stable order independent of GetTagged order
	table.sort(raws, function(a, b)
		if a.tag ~= b.tag then
			return a.tag < b.tag
		end
		return a.name < b.name
	end)

	local result = MarkerSchema.validate(raws, Config :: any)
	if not result.ok or result.data == nil then
		error(
			string.format(
				"[MapMarkers] Workspace.Map is invalid (%d error(s)):\n  - %s",
				#result.errors,
				table.concat(result.errors, "\n  - ")
			),
			0
		)
	end

	local mapData = result.data
	applyHiding(mapData)
	applyCollisionGroups(mapData)
	freezeAll(mapData.zones)
	freezeAll(mapData.zombieSpawns)
	freezeAll(mapData.barricades)
	freezeAll(mapData.doors)
	freezeAll(mapData.zoneLinks)
	freezeAll(mapData.playerSpawns)
	freezeAll(mapData.interactSlots)
	freezeAll(mapData.hazards)
	data = table.freeze(mapData)
	loaded = true
	print(
		string.format(
			"[MapMarkers] map ok: %d zone volumes, %d zombie spawns, %d barricades, %d doors, %d player spawns, %d slots",
			#mapData.zones,
			#mapData.zombieSpawns,
			#mapData.barricades,
			#mapData.doors,
			#mapData.playerSpawns,
			#mapData.interactSlots
		)
	)
end

function MapMarkers.start() end

function MapMarkers.hasMap(): boolean
	return loaded
end

local function need(): MarkerSchema.MapData
	return assert(data, "[MapMarkers] no map loaded (check hasMap() first)")
end

function MapMarkers.getStartZoneId(): string
	return need().startZoneId
end

function MapMarkers.getZones(): { MarkerSchema.ZoneVolume }
	return need().zones
end

function MapMarkers.getZombieSpawns(): { MarkerSchema.ZombieSpawn }
	return need().zombieSpawns
end

function MapMarkers.getBarricades(): { MarkerSchema.Barricade }
	return need().barricades
end

function MapMarkers.getDoors(): { MarkerSchema.Door }
	return need().doors
end

function MapMarkers.getZoneLinks(): { MarkerSchema.ZoneLink }
	return need().zoneLinks
end

function MapMarkers.getPlayerSpawns(): { MarkerSchema.PlayerSpawn }
	return need().playerSpawns
end

function MapMarkers.getHazards(): { MarkerSchema.Hazard }
	return need().hazards
end

function MapMarkers.getInteractSlots(): { MarkerSchema.InteractSlot }
	return need().interactSlots
end

return MapMarkers
