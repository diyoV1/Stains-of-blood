--!strict
-- MarkerSchema: pure validation of map markers (no Roblox APIs, runs under Lune).
-- Spec: architecture/map-markers.md (APPROVED, D-011) sections 3 and 5, incl. the Clarifications (attributes
-- whose name starts with "Rojo_" are ignored).
--
-- Input: a list of plain-table descriptions (RawMarker), one per tagged instance under Workspace.Map, built by
-- MapMarkers. Output: typed records per tag, or a list of human-readable errors (all of them, not just the first).
-- `ref` is opaque to this module (MapMarkers stores the Instance there) and is copied into the records.

export type RawMarker = {
	tag: string,
	name: string,
	className: string,
	ref: any?,
	attributes: { [string]: any },
	-- Zone: true when the part is a Block (the only allowed shape).
	isBlock: boolean?,
	-- Barricade: direct children, name -> className.
	children: { [string]: string }?,
	-- Barricade: children of the PrimaryPart (the frame), name -> className. nil = the model has no PrimaryPart.
	frameChildren: { [string]: string }?,
}

export type ZoneVolume = { ref: any?, name: string, zoneId: string, isStartZone: boolean, enableFlag: string }
export type ZombieSpawn = { ref: any?, spawnId: string, zoneId: string, kind: string, barricadeId: string? }
export type Barricade = {
	ref: any?,
	barricadeId: string,
	zoneId: string,
	boardCount: number, -- boards present in the model (>= Config.BARRICADE_BOARD_COUNT)
	attackSpotCount: number, -- attack spots present (>= Config.BARRICADE_ATTACK_SPOTS)
}
export type Door = {
	ref: any?,
	doorId: string,
	kind: string,
	zoneA: string,
	zoneB: string,
	flag: string,
	oneWay: boolean,
	costKey: string,
	requiresFlag: string, -- D-027: "" or a flag that must be set before the door can be bought (e.g. "power_on")
}
export type ZoneLink = { ref: any?, zoneA: string, zoneB: string, oneWay: boolean, flag: string }
export type PlayerSpawn = { ref: any?, spawnId: string, zoneId: string, order: number }
export type InteractSlot = {
	ref: any?,
	slotId: string,
	zoneId: string,
	kind: string,
	itemId: string?,
	costKey: string,
}

export type Hazard = { ref: any?, hazardId: string, kind: string, zoneId: string }
export type MapData = {
	zones: { ZoneVolume },
	zombieSpawns: { ZombieSpawn },
	barricades: { Barricade },
	doors: { Door },
	zoneLinks: { ZoneLink },
	playerSpawns: { PlayerSpawn },
	interactSlots: { InteractSlot },
	hazards: { Hazard },
	startZoneId: string,
}

export type Result = { ok: boolean, errors: { string }, data: MapData? }

-- The subset of Config this module reads.
export type Tunables = { [string]: any }

local MarkerSchema = {}

MarkerSchema.TAGS = table.freeze({
	"Zone",
	"ZombieSpawn",
	"Barricade",
	"Door",
	"ZoneLink",
	"PlayerSpawn",
	"InteractSlot",
	"Hazard",
})

local SPAWN_KINDS: { [string]: boolean } = { window = true, riser = true, open = true }
local DOOR_KINDS: { [string]: boolean } = { door = true, debris = true }
-- D-027: perk / box / power / upgrade added (architect answers to the Zone-7 plan, section 14 question 3).
-- 2026-12-05 (gap steps 13, 14, 23): trap (volume = the slot part), part (shield part, ItemId = part id), bench (build
-- bench), meleebuy (knife upgrade on a wall).
local SLOT_KINDS: { [string]: boolean } = {
	wallbuy = true,
	perk = true,
	box = true,
	power = true,
	upgrade = true,
	gum = true,
	trap = true,
	part = true,
	bench = true,
	meleebuy = true,
	minebuy = true, -- D-091 Grave Charge wall
}
local HAZARD_KINDS: { [string]: boolean } = { radiation = true, fire = true }
local BASE_PART_CLASSES: { [string]: boolean } = {
	Part = true,
	MeshPart = true,
	UnionOperation = true,
	WedgePart = true,
	TrussPart = true,
}

type AttrSpec = { name: string, type: string, required: boolean, default: any? }

local ATTRS: { [string]: { AttrSpec } } = {
	Zone = {
		{ name = "ZoneId", type = "string", required = true },
		{ name = "IsStartZone", type = "boolean", required = false, default = false },
		{ name = "EnableFlag", type = "string", required = false, default = "" },
	},
	ZombieSpawn = {
		{ name = "SpawnId", type = "string", required = true },
		{ name = "ZoneId", type = "string", required = true },
		{ name = "Kind", type = "string", required = true },
		{ name = "BarricadeId", type = "string", required = false },
	},
	Barricade = {
		{ name = "BarricadeId", type = "string", required = true },
		{ name = "ZoneId", type = "string", required = true },
	},
	Door = {
		{ name = "DoorId", type = "string", required = true },
		{ name = "Kind", type = "string", required = false, default = "door" },
		{ name = "ZoneA", type = "string", required = true },
		{ name = "ZoneB", type = "string", required = true },
		{ name = "Flag", type = "string", required = true },
		{ name = "OneWay", type = "boolean", required = false, default = false },
		{ name = "CostKey", type = "string", required = true },
		{ name = "RequiresFlag", type = "string", required = false, default = "" },
	},
	ZoneLink = {
		{ name = "ZoneA", type = "string", required = true },
		{ name = "ZoneB", type = "string", required = true },
		{ name = "OneWay", type = "boolean", required = false, default = false },
		{ name = "Flag", type = "string", required = false, default = "" },
	},
	PlayerSpawn = {
		{ name = "SpawnId", type = "string", required = true },
		{ name = "ZoneId", type = "string", required = true },
		{ name = "Order", type = "number", required = true },
	},
	InteractSlot = {
		{ name = "SlotId", type = "string", required = true },
		{ name = "ZoneId", type = "string", required = true },
		{ name = "Kind", type = "string", required = true },
		{ name = "ItemId", type = "string", required = false },
		{ name = "CostKey", type = "string", required = true },
	},
	-- D-027: damage areas (Block parts). Damage rules live in HazardConfig.
	Hazard = {
		{ name = "HazardId", type = "string", required = true },
		{ name = "Kind", type = "string", required = true },
		{ name = "ZoneId", type = "string", required = true },
	},
}

local function label(m: RawMarker): string
	return string.format("%s '%s'", m.tag, m.name)
end

-- Reads and type-checks the attributes of one marker. Returns the values (defaults applied) and whether the
-- marker is usable (all required present with the right type, no unknown attribute).
local function readAttributes(m: RawMarker, errors: { string }): ({ [string]: any }, boolean)
	local specs = ATTRS[m.tag]
	local values: { [string]: any } = {}
	local good = true
	local known: { [string]: boolean } = {}
	for _, spec in specs do
		known[spec.name] = true
		local v = m.attributes[spec.name]
		if v == nil then
			if spec.required then
				table.insert(
					errors,
					string.format("%s: missing required attribute %s (%s)", label(m), spec.name, spec.type)
				)
				good = false
			else
				values[spec.name] = spec.default
			end
		elseif type(v) ~= spec.type then
			table.insert(
				errors,
				string.format("%s: attribute %s must be a %s, got %s", label(m), spec.name, spec.type, type(v))
			)
			good = false
		elseif spec.type == "string" and v == "" and spec.required then
			table.insert(errors, string.format("%s: attribute %s must not be empty", label(m), spec.name))
			good = false
		else
			values[spec.name] = v
		end
	end
	for name in m.attributes do
		if not known[name] and string.sub(name, 1, 5) ~= "Rojo_" then
			table.insert(errors, string.format("%s: unknown attribute %s", label(m), name))
			good = false
		end
	end
	return values, good
end

local function isCount(value: any): boolean
	return type(value) == "number" and value >= 1 and value % 1 == 0 and value < math.huge
end

-- Counts names "<prefix>1" .. "<prefix>N" that exist (contiguous from 1) with an accepted class.
local function countNumbered(children: { [string]: string }, prefix: string, accept: { [string]: boolean }): number
	local n = 0
	while true do
		local className = children[prefix .. tostring(n + 1)]
		if className == nil or not accept[className] then
			return n
		end
		n += 1
	end
end

function MarkerSchema.validate(markers: { RawMarker }, config: Tunables): Result
	local errors: { string } = {}
	local function fail(message: string)
		table.insert(errors, message)
	end

	local boardNeed = config.BARRICADE_BOARD_COUNT
	local spotNeed = config.BARRICADE_ATTACK_SPOTS
	local maxPlayers = config.MAX_PLAYERS
	if not isCount(boardNeed) or not isCount(spotNeed) or not isCount(maxPlayers) then
		fail("Config: BARRICADE_BOARD_COUNT, BARRICADE_ATTACK_SPOTS and MAX_PLAYERS must be positive integers")
		return { ok = false, errors = errors, data = nil }
	end

	local data: MapData = {
		zones = {},
		zombieSpawns = {},
		barricades = {},
		doors = {},
		zoneLinks = {},
		playerSpawns = {},
		interactSlots = {},
		hazards = {},
		startZoneId = "",
	}

	-- Pass 1: attributes + per-marker rules ------------------------------------------------------------------
	for _, m in markers do
		if ATTRS[m.tag] == nil then
			fail(string.format("%s: unknown tag", label(m)))
			continue
		end
		local a, good = readAttributes(m, errors)
		if not good then
			continue
		end
		if m.tag == "Zone" then
			if m.isBlock ~= true then
				fail(label(m) .. ": zone volumes must be Block-shaped Parts")
			else
				table.insert(data.zones, {
					ref = m.ref,
					name = m.name,
					zoneId = a.ZoneId,
					isStartZone = a.IsStartZone,
					enableFlag = a.EnableFlag,
				})
			end
		elseif m.tag == "ZombieSpawn" then
			if not SPAWN_KINDS[a.Kind] then
				fail(string.format("%s: Kind must be window, riser or open, got '%s'", label(m), a.Kind))
			elseif a.Kind == "window" and a.BarricadeId == nil then
				fail(label(m) .. ": Kind window requires BarricadeId")
			elseif a.Kind ~= "window" and a.BarricadeId ~= nil then
				fail(label(m) .. ": BarricadeId is only allowed when Kind is window")
			else
				table.insert(data.zombieSpawns, {
					ref = m.ref,
					spawnId = a.SpawnId,
					zoneId = a.ZoneId,
					kind = a.Kind,
					barricadeId = a.BarricadeId,
				})
			end
		elseif m.tag == "Barricade" then
			local children = m.children or {}
			local frame = m.frameChildren
			local ok = true
			if frame == nil then
				fail(label(m) .. ": model has no PrimaryPart (the window frame)")
				ok = false
			end
			local boards = countNumbered(children, "Board", BASE_PART_CLASSES)
			if boards < boardNeed then
				fail(
					string.format(
						"%s: needs Board1..Board%d as parts, found %d contiguous",
						label(m),
						boardNeed,
						boards
					)
				)
				ok = false
			end
			if not (children.PlayerBlocker ~= nil and BASE_PART_CLASSES[children.PlayerBlocker]) then
				fail(label(m) .. ": missing child part PlayerBlocker")
				ok = false
			end
			local spots = 0
			if frame ~= nil then
				if frame.RepairPoint ~= "Attachment" then
					fail(label(m) .. ": the frame part needs an Attachment named RepairPoint")
					ok = false
				end
				spots = countNumbered(frame, "AttackSpot", { Attachment = true })
				if spots < spotNeed then
					fail(
						string.format(
							"%s: the frame part needs Attachments AttackSpot1..AttackSpot%d, found %d contiguous",
							label(m),
							spotNeed,
							spots
						)
					)
					ok = false
				end
			end
			if ok then
				table.insert(data.barricades, {
					ref = m.ref,
					barricadeId = a.BarricadeId,
					zoneId = a.ZoneId,
					boardCount = boards,
					attackSpotCount = spots,
				})
			end
		elseif m.tag == "Door" then
			if not DOOR_KINDS[a.Kind] then
				fail(string.format("%s: Kind must be door or debris, got '%s'", label(m), a.Kind))
			elseif a.ZoneA == a.ZoneB then
				fail(label(m) .. ": ZoneA and ZoneB must differ")
			elseif type(config[a.CostKey]) ~= "number" then
				fail(string.format("%s: CostKey '%s' is not a numeric Config entry", label(m), a.CostKey))
			else
				table.insert(data.doors, {
					ref = m.ref,
					doorId = a.DoorId,
					kind = a.Kind,
					zoneA = a.ZoneA,
					zoneB = a.ZoneB,
					flag = a.Flag,
					oneWay = a.OneWay,
					costKey = a.CostKey,
					requiresFlag = a.RequiresFlag,
				})
			end
		elseif m.tag == "ZoneLink" then
			if a.ZoneA == a.ZoneB then
				fail(label(m) .. ": ZoneA and ZoneB must differ")
			else
				table.insert(
					data.zoneLinks,
					{ ref = m.ref, zoneA = a.ZoneA, zoneB = a.ZoneB, oneWay = a.OneWay, flag = a.Flag }
				)
			end
		elseif m.tag == "PlayerSpawn" then
			if not isCount(a.Order) then
				fail(label(m) .. ": Order must be an integer >= 1")
			else
				table.insert(
					data.playerSpawns,
					{ ref = m.ref, spawnId = a.SpawnId, zoneId = a.ZoneId, order = a.Order }
				)
			end
		elseif m.tag == "InteractSlot" then
			if not SLOT_KINDS[a.Kind] then
				fail(
					string.format(
						"%s: Kind must be wallbuy, perk, box, power, upgrade, gum, trap, part, bench, meleebuy or minebuy, got '%s'",
						label(m),
						a.Kind
					)
				)
			elseif (a.Kind == "wallbuy" or a.Kind == "perk") and a.ItemId == nil then
				fail(string.format("%s: Kind %s requires ItemId", label(m), a.Kind))
			elseif type(config[a.CostKey]) ~= "number" then
				fail(string.format("%s: CostKey '%s' is not a numeric Config entry", label(m), a.CostKey))
			else
				table.insert(data.interactSlots, {
					ref = m.ref,
					slotId = a.SlotId,
					zoneId = a.ZoneId,
					kind = a.Kind,
					itemId = a.ItemId,
					costKey = a.CostKey,
				})
			end
		elseif m.tag == "Hazard" then
			if not HAZARD_KINDS[a.Kind] then
				fail(string.format("%s: Kind must be radiation or fire, got '%s'", label(m), a.Kind))
			elseif m.isBlock ~= true then
				fail(label(m) .. ": a Hazard must be a Block Part")
			else
				table.insert(data.hazards, { ref = m.ref, hazardId = a.HazardId, kind = a.Kind, zoneId = a.ZoneId })
			end
		end
	end

	-- Pass 2: uniqueness ---------------------------------------------------------------------------------------
	local function unique<T>(records: { T }, tag: string, idName: string, getId: (T) -> string)
		local seen: { [string]: boolean } = {}
		for _, r in records do
			local id = getId(r)
			if seen[id] then
				fail(string.format("%s: duplicate %s '%s'", tag, idName, id))
			end
			seen[id] = true
		end
	end
	unique(data.zombieSpawns, "ZombieSpawn", "SpawnId", function(r)
		return r.spawnId
	end)
	unique(data.barricades, "Barricade", "BarricadeId", function(r)
		return r.barricadeId
	end)
	unique(data.doors, "Door", "DoorId", function(r)
		return r.doorId
	end)
	unique(data.playerSpawns, "PlayerSpawn", "SpawnId", function(r)
		return r.spawnId
	end)
	unique(data.interactSlots, "InteractSlot", "SlotId", function(r)
		return r.slotId
	end)
	unique(data.hazards, "Hazard", "HazardId", function(r)
		return r.hazardId
	end)
	local orders: { [number]: boolean } = {}
	for _, r in data.playerSpawns do
		if orders[r.order] then
			fail(string.format("PlayerSpawn: duplicate Order %d", r.order))
		end
		orders[r.order] = true
	end

	-- Pass 3: zones ---------------------------------------------------------------------------------------------
	local zoneInfo: { [string]: { isStartZone: boolean, enableFlag: string } } = {}
	for _, z in data.zones do
		local info = zoneInfo[z.zoneId]
		if info == nil then
			zoneInfo[z.zoneId] = { isStartZone = z.isStartZone, enableFlag = z.enableFlag }
		elseif info.isStartZone ~= z.isStartZone or info.enableFlag ~= z.enableFlag then
			fail(string.format("Zone '%s': volumes of zone '%s' disagree on IsStartZone/EnableFlag", z.name, z.zoneId))
		end
	end
	local startZones: { string } = {}
	for zoneId, info in zoneInfo do
		if info.isStartZone then
			table.insert(startZones, zoneId)
		end
	end
	table.sort(startZones)
	if #startZones ~= 1 then
		fail(
			string.format(
				"exactly one start zone is required (IsStartZone), found %d%s",
				#startZones,
				if #startZones > 0 then ": " .. table.concat(startZones, ", ") else ""
			)
		)
	else
		data.startZoneId = startZones[1]
		if zoneInfo[startZones[1]].enableFlag ~= "" then
			fail(string.format("start zone '%s' must not have an EnableFlag", startZones[1]))
		end
	end

	local function requireZone(owner: string, zoneId: string)
		if zoneInfo[zoneId] == nil then
			fail(string.format("%s refers to unknown ZoneId '%s'", owner, zoneId))
		end
	end
	local barricadeIds: { [string]: boolean } = {}
	for _, b in data.barricades do
		barricadeIds[b.barricadeId] = true
		requireZone("Barricade '" .. b.barricadeId .. "'", b.zoneId)
	end
	for _, s in data.zombieSpawns do
		requireZone("ZombieSpawn '" .. s.spawnId .. "'", s.zoneId)
		if s.barricadeId ~= nil and not barricadeIds[s.barricadeId] then
			fail(string.format("ZombieSpawn '%s' refers to unknown BarricadeId '%s'", s.spawnId, s.barricadeId))
		end
	end
	for _, d in data.doors do
		requireZone("Door '" .. d.doorId .. "'", d.zoneA)
		requireZone("Door '" .. d.doorId .. "'", d.zoneB)
	end
	for i, l in data.zoneLinks do
		requireZone("ZoneLink #" .. tostring(i), l.zoneA)
		requireZone("ZoneLink #" .. tostring(i), l.zoneB)
	end
	for _, p in data.playerSpawns do
		requireZone("PlayerSpawn '" .. p.spawnId .. "'", p.zoneId)
		if zoneInfo[p.zoneId] ~= nil and data.startZoneId ~= "" and p.zoneId ~= data.startZoneId then
			fail(string.format("PlayerSpawn '%s' must be in the start zone '%s'", p.spawnId, data.startZoneId))
		end
	end
	for _, s in data.interactSlots do
		requireZone("InteractSlot '" .. s.slotId .. "'", s.zoneId)
	end
	for _, h in data.hazards do
		requireZone("Hazard '" .. h.hazardId .. "'", h.zoneId)
	end

	-- Pass 4: counts --------------------------------------------------------------------------------------------
	for i = 1, maxPlayers do
		if not orders[i] then
			fail(string.format("PlayerSpawn: no spawn with Order %d (Config.MAX_PLAYERS = %d)", i, maxPlayers))
		end
	end

	if #errors > 0 then
		return { ok = false, errors = errors, data = nil }
	end
	return { ok = true, errors = errors, data = data }
end

return table.freeze(MarkerSchema)
