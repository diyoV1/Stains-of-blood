--!strict
-- Unit tests for implementation/shared/MarkerSchema.luau (map-markers.md section 3/5, D-011).
-- The fixture mirrors maps/test-arena/ (zones, 3 window spawns + 1 open, 1 barricade, 1 door, 4 player spawns, 1 slot).

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../TestHarness")
local Config = require("../../implementation/shared/Config")
local MarkerSchema = require("../../implementation/shared/MarkerSchema")

type Raw = MarkerSchema.RawMarker

local function zone(name: string, zoneId: string, isStart: boolean, flag: string): Raw
	return {
		tag = "Zone",
		name = name,
		className = "Part",
		isBlock = true,
		attributes = { ZoneId = zoneId, IsStartZone = isStart, EnableFlag = flag },
	}
end

local function windowSpawn(id: string): Raw
	return {
		tag = "ZombieSpawn",
		name = id,
		className = "Part",
		attributes = { SpawnId = id, ZoneId = "zone_start", Kind = "window", BarricadeId = "BAR-1" },
	}
end

local function playerSpawn(order: number): Raw
	return {
		tag = "PlayerSpawn",
		name = "PS-" .. tostring(order),
		className = "Part",
		attributes = { SpawnId = "PS-" .. tostring(order), ZoneId = "zone_start", Order = order },
	}
end

local function barricade(): Raw
	local children: { [string]: string } = { PlayerBlocker = "Part", Frame = "Part" }
	for i = 1, 6 do
		children["Board" .. tostring(i)] = "Part"
	end
	return {
		tag = "Barricade",
		name = "BAR-1",
		className = "Model",
		attributes = { BarricadeId = "BAR-1", ZoneId = "zone_start", Rojo_Target_PrimaryPart = "bar1_frame" },
		children = children,
		frameChildren = {
			RepairPoint = "Attachment",
			AttackSpot1 = "Attachment",
			AttackSpot2 = "Attachment",
			AttackSpot3 = "Attachment",
		},
	}
end

local function validMap(): { Raw }
	return {
		zone("zone_start_V1", "zone_start", true, ""),
		zone("zone_yard_V1", "zone_yard", false, "door_d1_open"),
		zone("zone_yard_V2", "zone_yard", false, "door_d1_open"),
		windowSpawn("ZS-A1"),
		windowSpawn("ZS-A2"),
		{
			tag = "ZombieSpawn",
			name = "ZS-B1",
			className = "Part",
			attributes = { SpawnId = "ZS-B1", ZoneId = "zone_yard", Kind = "open" },
		},
		barricade(),
		{
			tag = "Door",
			name = "DOOR-1",
			className = "Part",
			attributes = {
				DoorId = "DOOR-1",
				Kind = "door",
				ZoneA = "zone_start",
				ZoneB = "zone_yard",
				Flag = "door_d1_open",
				OneWay = false,
				CostKey = "DOOR_COST_TEST_D1",
			},
		},
		playerSpawn(1),
		playerSpawn(2),
		playerSpawn(3),
		playerSpawn(4),
		{
			tag = "InteractSlot",
			name = "WB-1",
			className = "Part",
			attributes = {
				SlotId = "WB-1",
				ZoneId = "zone_start",
				Kind = "wallbuy",
				ItemId = "weapon_hitscan_test",
				CostKey = "WALLBUY_COST_TEST_WB1",
			},
		},
	}
end

local function find(list: { Raw }, name: string): Raw
	for _, m in list do
		if m.name == name then
			return m
		end
	end
	error("fixture marker not found: " .. name)
end

local function childrenOf(m: Raw): { [string]: string }
	return m.children :: { [string]: string }
end

local function frameOf(m: Raw): { [string]: string }
	return m.frameChildren :: { [string]: string }
end

local function anyError(errors: { string }, needle: string): boolean
	for _, e in errors do
		if string.find(e, needle, 1, true) then
			return true
		end
	end
	return false
end

local function check(map: { Raw }): MarkerSchema.Result
	return MarkerSchema.validate(map, Config :: any)
end

return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("MarkerSchema", function()
		it("accepts the test-arena shaped map and returns typed records", function()
			local r = check(validMap())
			expect(r.errors).toEqual({})
			expect(r.ok).toBeTruthy()
			local data = r.data :: MarkerSchema.MapData
			expect(#data.zones).toBe(3)
			expect(#data.zombieSpawns).toBe(3)
			expect(#data.playerSpawns).toBe(4)
			expect(data.startZoneId).toBe("zone_start")
			expect(data.doors[1].costKey).toBe("DOOR_COST_TEST_D1")
			expect(data.barricades[1].attackSpotCount).toBe(3)
		end)

		it("ignores Rojo_ attributes but reports other unknown attributes", function()
			local map = validMap()
			expect(check(map).ok).toBeTruthy() -- barricade fixture carries Rojo_Target_PrimaryPart
			find(map, "DOOR-1").attributes.Links = "a,b"
			expect(anyError(check(map).errors, "unknown attribute Links")).toBeTruthy()
		end)

		it("reports every error, not just the first", function()
			local map = validMap()
			find(map, "DOOR-1").attributes.CostKey = "NOPE"
			find(map, "WB-1").attributes.ItemId = nil
			find(map, "ZS-A1").attributes.BarricadeId = nil
			local r = check(map)
			expect(r.ok).toBeFalsy()
			expect(r.data).toBeNil()
			expect(#r.errors).toBe(3)
		end)

		it("D-027: door RequiresFlag, perk/box/power/upgrade slots and Hazard markers", function()
			local map = validMap()
			find(map, "DOOR-1").attributes.RequiresFlag = "power_on"
			table.insert(map, {
				tag = "InteractSlot",
				name = "PK-1",
				className = "Part",
				attributes = {
					SlotId = "PK-1",
					ZoneId = "zone_start",
					Kind = "perk",
					ItemId = "perk_health",
					CostKey = "DOOR_COST_TEST_D1",
				},
			})
			table.insert(map, {
				tag = "InteractSlot",
				name = "PWR-1",
				className = "Part",
				attributes = { SlotId = "PWR-1", ZoneId = "zone_start", Kind = "power", CostKey = "DOOR_COST_TEST_D1" },
			})
			table.insert(map, {
				tag = "Hazard",
				name = "HZ-1",
				className = "Part",
				isBlock = true,
				attributes = { HazardId = "HZ-1", Kind = "radiation", ZoneId = "zone_start" },
			})
			local r = check(map)
			expect(r.errors).toEqual({})
			local data = r.data :: MarkerSchema.MapData
			expect(data.doors[1].requiresFlag).toBe("power_on")
			expect(#data.hazards).toBe(1)
			expect(data.hazards[1].kind).toBe("radiation")

			find(map, "PK-1").attributes.ItemId = nil
			find(map, "HZ-1").attributes.Kind = "acid"
			find(map, "HZ-1").attributes.ZoneId = "nowhere"
			local errors = check(map).errors
			expect(anyError(errors, "Kind perk requires ItemId")).toBeTruthy()
			expect(anyError(errors, "Kind must be radiation or fire")).toBeTruthy()
		end)

		it("doors without RequiresFlag default to no requirement", function()
			local r = check(validMap())
			expect((r.data :: MarkerSchema.MapData).doors[1].requiresFlag).toBe("")
			expect(#(r.data :: MarkerSchema.MapData).hazards).toBe(0)
		end)

		it("rejects a CostKey that is not a numeric Config entry", function()
			local map = validMap()
			find(map, "DOOR-1").attributes.CostKey = "NOPE"
			expect(anyError(check(map).errors, "CostKey 'NOPE'")).toBeTruthy()
			find(map, "DOOR-1").attributes.CostKey = "DEBUG_SHOW_MARKERS"
			expect(anyError(check(map).errors, "not a numeric Config entry")).toBeTruthy()
		end)

		it("requires exactly one start zone", function()
			local none = validMap()
			find(none, "zone_start_V1").attributes.IsStartZone = false
			expect(anyError(check(none).errors, "exactly one start zone")).toBeTruthy()
			local two = validMap()
			find(two, "zone_yard_V1").attributes.IsStartZone = true
			find(two, "zone_yard_V2").attributes.IsStartZone = true
			expect(anyError(check(two).errors, "found 2")).toBeTruthy()
		end)

		it("requires volumes of one zone to agree on IsStartZone/EnableFlag", function()
			local map = validMap()
			find(map, "zone_yard_V2").attributes.EnableFlag = ""
			expect(anyError(check(map).errors, "disagree")).toBeTruthy()
		end)

		it("rejects non-Block zone volumes", function()
			local map = validMap()
			find(map, "zone_yard_V1").isBlock = false
			expect(anyError(check(map).errors, "Block-shaped")).toBeTruthy()
		end)

		it("checks references to zones and barricades", function()
			local map = validMap()
			find(map, "ZS-B1").attributes.ZoneId = "nowhere"
			find(map, "ZS-A2").attributes.BarricadeId = "BAR-9"
			find(map, "DOOR-1").attributes.ZoneB = "nowhere"
			local errors = check(map).errors
			expect(anyError(errors, "ZombieSpawn 'ZS-B1' refers to unknown ZoneId 'nowhere'")).toBeTruthy()
			expect(anyError(errors, "unknown BarricadeId 'BAR-9'")).toBeTruthy()
			expect(anyError(errors, "Door 'DOOR-1' refers to unknown ZoneId")).toBeTruthy()
		end)

		it("enforces BarricadeId only on window spawns and Kind values", function()
			local map = validMap()
			find(map, "ZS-B1").attributes.BarricadeId = "BAR-1"
			find(map, "ZS-A1").attributes.Kind = "faller"
			local errors = check(map).errors
			expect(anyError(errors, "only allowed when Kind is window")).toBeTruthy()
			expect(anyError(errors, "Kind must be window, riser or open")).toBeTruthy()
		end)

		it("rejects duplicate ids and duplicate player spawn orders", function()
			local map = validMap()
			table.insert(map, windowSpawn("ZS-A1"))
			local dupOrder = playerSpawn(2)
			dupOrder.name = "PS-2b"
			dupOrder.attributes.SpawnId = "PS-2b"
			table.insert(map, dupOrder)
			local errors = check(map).errors
			expect(anyError(errors, "duplicate SpawnId 'ZS-A1'")).toBeTruthy()
			expect(anyError(errors, "duplicate Order 2")).toBeTruthy()
		end)

		it("needs a player spawn for every slot 1..MAX_PLAYERS, in the start zone", function()
			local map = validMap()
			for i = #map, 1, -1 do
				if map[i].name == "PS-4" then
					table.remove(map, i)
				end
			end
			expect(anyError(check(map).errors, "no spawn with Order 4")).toBeTruthy()
			local other = validMap()
			find(other, "PS-1").attributes.ZoneId = "zone_yard"
			expect(anyError(check(other).errors, "must be in the start zone")).toBeTruthy()
		end)

		it("checks barricade children: boards, blocker, repair point, attack spots, primary part", function()
			local fewBoards = validMap()
			childrenOf(find(fewBoards, "BAR-1")).Board6 = nil
			expect(anyError(check(fewBoards).errors, "Board1..Board6")).toBeTruthy()

			local noBlocker = validMap()
			childrenOf(find(noBlocker, "BAR-1")).PlayerBlocker = nil
			expect(anyError(check(noBlocker).errors, "PlayerBlocker")).toBeTruthy()

			local fewSpots = validMap()
			frameOf(find(fewSpots, "BAR-1")).AttackSpot3 = nil
			expect(anyError(check(fewSpots).errors, "AttackSpot1..AttackSpot3")).toBeTruthy()

			local noRepair = validMap()
			frameOf(find(noRepair, "BAR-1")).RepairPoint = nil
			expect(anyError(check(noRepair).errors, "RepairPoint")).toBeTruthy()

			local noFrame = validMap()
			find(noFrame, "BAR-1").frameChildren = nil
			expect(anyError(check(noFrame).errors, "no PrimaryPart")).toBeTruthy()
		end)

		it("accepts extra boards", function()
			local map = validMap()
			childrenOf(find(map, "BAR-1")).Board7 = "Part"
			local r = check(map)
			expect(r.ok).toBeTruthy()
			expect((r.data :: MarkerSchema.MapData).barricades[1].boardCount).toBe(7)
		end)

		it("rejects wrong attribute types and missing required attributes", function()
			local map = validMap()
			find(map, "DOOR-1").attributes.OneWay = "no"
			find(map, "PS-1").attributes.Order = nil
			local errors = check(map).errors
			expect(anyError(errors, "OneWay must be a boolean, got string")).toBeTruthy()
			expect(anyError(errors, "missing required attribute Order")).toBeTruthy()
		end)

		it("rejects an unknown tag and a door joining a zone to itself", function()
			local map = validMap()
			table.insert(map, { tag = "Banana", name = "x", className = "Part", attributes = {} })
			find(map, "DOOR-1").attributes.ZoneB = "zone_start"
			local errors = check(map).errors
			expect(anyError(errors, "unknown tag")).toBeTruthy()
			expect(anyError(errors, "ZoneA and ZoneB must differ")).toBeTruthy()
		end)
	end)
end
