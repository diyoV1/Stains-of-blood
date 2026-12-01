--!strict
-- ArenaLayout: pure data for the NPC benchmark arena (architecture/npc-benchmark.md §2, D-009).
-- Plain numbers only (no Vector3) so it stays Lune-testable; ArenaBuilder converts to instances.
-- All sizes/positions are bench tunables — HYPOTHESIS — chosen to match the §2 top-view sketch.
--
-- Coordinates: studs. Floor top is Y = 0 (the Floor part lives in npc-bench.project.json).
-- Interior is X, Z in [-100, 100]. Room A = X < 0 (west), room B = X > 0 (east).
-- North = -Z. Walls are 12 studs high (centre Y = 6), 2 studs thick.
--
--   * Divider wall at X = 0 with narrow doorway D (Z -43..-37, 6 wide) and a wide gap at its
--     south end (Z 84..100, 16 wide) -> two routes between the rooms.
--   * Central block 40 x 40 in room B (X 30..70, Z -20..20) -> loop.
--   * U-trap in room A, open to the west, back wall facing doorway D: a greedy straight-line
--     chaser from Z1 towards D runs into the pocket.
--   * Pillars (vertical cylinders) in room A.
--   * Spawn pads Z1..Z4 (tag BenchSpawn), loop points (tag BenchLoopPoint, attribute Order).

export type Vec = { x: number, y: number, z: number }
export type Shape = "Block" | "Cylinder"
-- `size` is the world-axis-aligned extent. For a vertical Cylinder: x = z = diameter, y = height.
export type Box = { name: string, size: Vec, position: Vec, shape: Shape }
export type Marker = { name: string, position: Vec }

local function v(x: number, y: number, z: number): Vec
	return { x = x, y = y, z = z }
end

local WALL_H = 12
local WALL_Y = WALL_H / 2
local T = 2 -- wall thickness

local ArenaLayout = {}

ArenaLayout.INTERIOR_HALF = 100
ArenaLayout.WALL_HEIGHT = WALL_H
ArenaLayout.DOOR_Z_MIN = -43
ArenaLayout.DOOR_Z_MAX = -37 -- width 6 = BenchTunables.DOOR_WIDTH
ArenaLayout.GAP_Z_MIN = 84
ArenaLayout.GAP_Z_MAX = 100 -- width 16

local obstacles: { Box } = {
	-- outer walls
	{ name = "WallNorth", size = v(204, WALL_H, T), position = v(0, WALL_Y, -101), shape = "Block" },
	{ name = "WallSouth", size = v(204, WALL_H, T), position = v(0, WALL_Y, 101), shape = "Block" },
	{ name = "WallWest", size = v(T, WALL_H, 200), position = v(-101, WALL_Y, 0), shape = "Block" },
	{ name = "WallEast", size = v(T, WALL_H, 200), position = v(101, WALL_Y, 0), shape = "Block" },
	-- divider: Z -100..-43 and Z -37..84 (doorway D between, wide gap after)
	{ name = "DividerNorth", size = v(T, WALL_H, 57), position = v(0, WALL_Y, -71.5), shape = "Block" },
	{ name = "DividerSouth", size = v(T, WALL_H, 121), position = v(0, WALL_Y, 23.5), shape = "Block" },
	-- central block in room B
	{ name = "CentralBlock", size = v(40, WALL_H, 40), position = v(50, WALL_Y, 0), shape = "Block" },
	-- U-trap in room A (X -61..-29, Z -76..-44), open to the west
	{ name = "UTrapNorthArm", size = v(30, WALL_H, T), position = v(-45, WALL_Y, -75), shape = "Block" },
	{ name = "UTrapSouthArm", size = v(30, WALL_H, T), position = v(-45, WALL_Y, -45), shape = "Block" },
	{ name = "UTrapBack", size = v(T, WALL_H, 32), position = v(-30, WALL_Y, -60), shape = "Block" },
	-- pillars in room A (diameter 4)
	{ name = "Pillar1", size = v(4, WALL_H, 4), position = v(-80, WALL_Y, 50), shape = "Cylinder" },
	{ name = "Pillar2", size = v(4, WALL_H, 4), position = v(-65, WALL_Y, 50), shape = "Cylinder" },
	{ name = "Pillar3", size = v(4, WALL_H, 4), position = v(-50, WALL_Y, 50), shape = "Cylinder" },
	{ name = "Pillar4", size = v(4, WALL_H, 4), position = v(-35, WALL_Y, 50), shape = "Cylinder" },
}
ArenaLayout.obstacles = obstacles

-- NPC spawn pads (Y = floor). Z1/Z3 in room A, Z2/Z4 far corners of room B.
local spawnPads: { Marker } = {
	{ name = "Z1", position = v(-90, 0, -90) },
	{ name = "Z2", position = v(90, 0, -90) },
	{ name = "Z3", position = v(-90, 0, 90) },
	{ name = "Z4", position = v(90, 0, 90) },
}
ArenaLayout.spawnPads = spawnPads
ArenaLayout.SPAWN_PAD_SIZE = 8

-- Player spawn P in room B. MUST match Workspace.SpawnLocation in npc-bench.project.json.
ArenaLayout.playerSpawn = v(85, 0, 45)

-- Closed autopilot loop (in order): around the central block and through doorway D,
-- back into room B via the wide gap. Straight segments between consecutive points are clear
-- of every obstacle (checked by tests/ArenaLayout.spec.luau).
local loopPoints: { Marker } = {
	{ name = "L1", position = v(85, 0, 35) },
	{ name = "L2", position = v(85, 0, -35) },
	{ name = "L3", position = v(20, 0, -35) },
	{ name = "L4", position = v(8, 0, -40) },
	{ name = "L5", position = v(-12, 0, -40) },
	{ name = "L6", position = v(-15, 0, 92) },
	{ name = "L7", position = v(8, 0, 92) },
	{ name = "L8", position = v(20, 0, 35) },
}
ArenaLayout.loopPoints = loopPoints

return table.freeze(ArenaLayout)
