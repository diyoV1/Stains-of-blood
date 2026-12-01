--!strict
-- ArenaBuilder: turns the pure ArenaLayout data into anchored parts before any NPC spawns
-- (architecture/npc-benchmark.md §2, D-009). Floor and SpawnLocation are static Rojo instances.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ArenaLayout = require(ReplicatedStorage.NpcBenchShared.ArenaLayout)

type Vec = ArenaLayout.Vec

export type Arena = {
	folder: Folder,
	spawnPads: { Vector3 }, -- floor-level centres, Z1..Z4
	loopPoints: { Vector3 }, -- floor-level, in loop order
}

local WALL_COLOR = Color3.fromRGB(150, 150, 160)
local PAD_COLOR = Color3.fromRGB(170, 60, 60)
local LOOP_COLOR = Color3.fromRGB(60, 120, 200)

local function toVector3(p: Vec): Vector3
	return Vector3.new(p.x, p.y, p.z)
end

local function marker(name: string, position: Vector3, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Size = size
	part.Color = color
	part.Transparency = 0.5
	part.CFrame = CFrame.new(position + Vector3.new(0, size.Y / 2, 0))
	part.Parent = parent
	return part
end

local ArenaBuilder = {}

function ArenaBuilder.build(): Arena
	local existing = Workspace:FindFirstChild("BenchArena")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "BenchArena"

	for _, box in ArenaLayout.obstacles do
		local part = Instance.new("Part")
		part.Name = box.name
		part.Anchored = true
		part.Color = WALL_COLOR
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		local position = toVector3(box.position)
		if box.shape == "Cylinder" then
			-- Roblox cylinders extend along their local X axis: rotate X -> world Y.
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(box.size.y, box.size.x, box.size.z)
			part.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
		else
			part.Size = toVector3(box.size)
			part.CFrame = CFrame.new(position)
		end
		part.Parent = folder
	end

	local pads: { Vector3 } = {}
	local padSize = ArenaLayout.SPAWN_PAD_SIZE
	for _, pad in ArenaLayout.spawnPads do
		local position = toVector3(pad.position)
		local part = marker(pad.name, position, Vector3.new(padSize, 0.2, padSize), PAD_COLOR, folder)
		CollectionService:AddTag(part, "BenchSpawn")
		table.insert(pads, position)
	end

	local loop: { Vector3 } = {}
	for order, point in ArenaLayout.loopPoints do
		local position = toVector3(point.position)
		local part = marker(point.name, position, Vector3.new(1, 0.2, 1), LOOP_COLOR, folder)
		part:SetAttribute("Order", order)
		CollectionService:AddTag(part, "BenchLoopPoint")
		table.insert(loop, position)
	end

	folder.Parent = Workspace
	return { folder = folder, spawnPads = pads, loopPoints = loop }
end

return ArenaBuilder
