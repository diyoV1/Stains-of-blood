--!strict
-- Lune sanity tests for src/shared/ArenaLayout.luau (spec §2): doorway geometry, autopilot loop clear
-- of obstacles, markers inside the arena, player spawn consistent with npc-bench.project.json.
-- Run from the repo root (the project file is located relative to the working directory).

local fs = require("@lune/fs")
local serde = require("@lune/serde")

-- selene: allow(unused_variable) -- used only in typeof() annotations
local TestHarness = require("../../../tests/TestHarness")
local ArenaLayout = require("../src/shared/ArenaLayout")
local BenchTunables = require("../src/shared/BenchTunables")

type Vec = ArenaLayout.Vec

-- Clearance needed around the autopilot path: player half-width (1) + margin — HYPOTHESIS.
local PATH_CLEARANCE = 1.5

local function findObstacle(name: string): ArenaLayout.Box
	for _, box in ArenaLayout.obstacles do
		if box.name == name then
			return box
		end
	end
	error("no obstacle " .. name)
end

-- Horizontal (XZ) distance from a point to an obstacle's axis-aligned footprint (0 if inside).
local function footprintDistance(box: ArenaLayout.Box, x: number, z: number): number
	local hx, hz = box.size.x / 2, box.size.z / 2
	local dx = math.max(math.abs(x - box.position.x) - hx, 0)
	local dz = math.max(math.abs(z - box.position.z) - hz, 0)
	return math.sqrt(dx * dx + dz * dz)
end

local function minClearance(x: number, z: number): (number, string)
	local best, bestName = math.huge, ""
	for _, box in ArenaLayout.obstacles do
		local d = footprintDistance(box, x, z)
		if d < best then
			best, bestName = d, box.name
		end
	end
	return best, bestName
end

local function projectSpawnPosition(): { number }
	local candidates = {
		"benchmarks/npc/npc-bench.project.json",
		"npc-bench.project.json",
		"../npc-bench.project.json",
	}
	for _, path in candidates do
		if fs.isFile(path) then
			local project = serde.decode("json", fs.readFile(path))
			return project.tree.Workspace.SpawnLocation["$properties"].CFrame.CFrame.position
		end
	end
	error("npc-bench.project.json not found; run from the repo root")
end

-- The runner passes in its harness instance (avoids relying on module-cache identity).
return function(T: typeof(TestHarness))
	local describe, it, expect = T.describe, T.it, T.expect

	describe("ArenaLayout", function()
		it("doorway D is DOOR_WIDTH wide and wider than 2 x AgentRadius", function()
			local width = ArenaLayout.DOOR_Z_MAX - ArenaLayout.DOOR_Z_MIN
			expect(width).toBe(BenchTunables.DOOR_WIDTH)
			expect(width > 2 * BenchTunables.AGENT_RADIUS).toBe(true)
		end)

		it("divider segments leave exactly the doorway and the 16-stud gap open", function()
			local north = findObstacle("DividerNorth")
			local south = findObstacle("DividerSouth")
			expect(north.position.z - north.size.z / 2).toBe(-100)
			expect(north.position.z + north.size.z / 2).toBe(ArenaLayout.DOOR_Z_MIN)
			expect(south.position.z - south.size.z / 2).toBe(ArenaLayout.DOOR_Z_MAX)
			expect(south.position.z + south.size.z / 2).toBe(ArenaLayout.GAP_Z_MIN)
			expect(ArenaLayout.GAP_Z_MAX - ArenaLayout.GAP_Z_MIN).toBe(16)
		end)

		it("every straight autopilot segment keeps clear of all obstacles", function()
			local points = ArenaLayout.loopPoints
			for i, point in points do
				local a: Vec = point.position
				local b: Vec = points[(i % #points) + 1].position
				local length = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
				local steps = math.max(1, math.ceil(length / 0.5))
				for s = 0, steps do
					local t = s / steps
					local x = a.x + (b.x - a.x) * t
					local z = a.z + (b.z - a.z) * t
					local clearance, name = minClearance(x, z)
					if clearance < PATH_CLEARANCE then
						error(string.format("segment %d: (%.1f, %.1f) is %.2f studs from %s", i, x, z, clearance, name))
					end
				end
			end
		end)

		it("spawn pads, loop points and the player spawn are inside the arena and off obstacles", function()
			local half = ArenaLayout.INTERIOR_HALF
			local markers: { Vec } = { ArenaLayout.playerSpawn }
			for _, pad in ArenaLayout.spawnPads do
				table.insert(markers, pad.position)
			end
			for _, point in ArenaLayout.loopPoints do
				table.insert(markers, point.position)
			end
			for _, m in markers do
				expect(math.abs(m.x) < half and math.abs(m.z) < half).toBe(true)
				local clearance = minClearance(m.x, m.z)
				expect(clearance).toBeGreaterThanOrEqual(BenchTunables.AGENT_RADIUS)
			end
		end)

		it("has four spawn pads named Z1..Z4", function()
			local names = {}
			for _, pad in ArenaLayout.spawnPads do
				table.insert(names, pad.name)
			end
			expect(names).toEqual({ "Z1", "Z2", "Z3", "Z4" })
		end)

		it("player spawn matches Workspace.SpawnLocation in npc-bench.project.json", function()
			local position = projectSpawnPosition()
			expect(position[1]).toBe(ArenaLayout.playerSpawn.x)
			expect(position[3]).toBe(ArenaLayout.playerSpawn.z)
		end)
	end)

	describe("ArenaLayout client starts (QA-03)", function()
		it("loopStartFor spreads clients 1..4 a quarter loop apart (L1, L3, L5, L7)", function()
			expect({
				ArenaLayout.loopStartFor(1),
				ArenaLayout.loopStartFor(2),
				ArenaLayout.loopStartFor(3),
				ArenaLayout.loopStartFor(4),
			}).toEqual({ 1, 3, 5, 7 })
		end)

		it("approachRoute goes spawn -> L1 -> along the loop the shorter way", function()
			expect(ArenaLayout.approachRoute(1)).toEqual({ 1 })
			expect(ArenaLayout.approachRoute(3)).toEqual({ 1, 2, 3 })
			expect(ArenaLayout.approachRoute(5)).toEqual({ 1, 2, 3, 4, 5 })
			expect(ArenaLayout.approachRoute(7)).toEqual({ 1, 8, 7 })
		end)

		it("the spawn -> L1 segment (the only non-loop segment) is clear", function()
			local spawn = ArenaLayout.playerSpawn
			local l1 = ArenaLayout.loopPoints[1].position
			for s = 0, 20 do
				local t = s / 20
				local clearance = minClearance(spawn.x + (l1.x - spawn.x) * t, spawn.z + (l1.z - spawn.z) * t)
				expect(clearance).toBeGreaterThanOrEqual(PATH_CLEARANCE)
			end
		end)
	end)
end
