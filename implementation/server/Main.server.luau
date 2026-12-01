--!strict
-- Server bootstrap: calls every service's init() in order, then every start() in the same order
-- (architecture/game-systems.md, D-003). Add services to SERVICES as they are implemented, dependencies first.
--
-- Debug: set Config.DEBUG_SPAWN_ZOMBIES_ON_START = true (implementation/shared/Config.luau) to spawn
-- Config.DEBUG_SPAWN_COUNT zombies in a row near the world origin on start. If nothing is under the origin
-- (e.g. a place built with `rojo build`, which has no Baseplate) a small anchored DebugFloor part is created.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))

type Service = { init: () -> (), start: () -> () }

local SERVICES: { { name: string, service: Service } } = {
	{ name = "NPCService", service = NPCService },
}

for _, entry in SERVICES do
	entry.service.init()
end
for _, entry in SERVICES do
	entry.service.start()
end
print("[Main] services started; NPC rig source: " .. NPCService.getTemplateSource())

local DEBUG_SPACING = 4 -- studs between debug zombies — [ROBLOX] presentation only
local DEBUG_ROW_Z = -12 -- studs; row in front of a default SpawnLocation at the origin — [ROBLOX]

local function debugFloorY(): number
	local hit = Workspace:Raycast(Vector3.new(0, 100, DEBUG_ROW_Z), Vector3.new(0, -200, 0))
	if hit then
		return hit.Position.Y
	end
	local floor = Instance.new("Part")
	floor.Name = "DebugFloor"
	floor.Anchored = true
	floor.Size = Vector3.new(128, 1, 128)
	floor.CFrame = CFrame.new(0, -0.5, 0)
	floor.Parent = Workspace
	return 0
end

if Config.DEBUG_SPAWN_ZOMBIES_ON_START then
	local y = debugFloorY()
	local count = math.min(Config.DEBUG_SPAWN_COUNT, Config.ZOMBIE_AI_LIMIT)
	local width = (count - 1) * DEBUG_SPACING
	for i = 1, count do
		local feet = Vector3.new(-width / 2 + (i - 1) * DEBUG_SPACING, y, DEBUG_ROW_Z)
		-- face the origin (+Z)
		local handle = NPCService.spawn(CFrame.lookAt(feet, feet + Vector3.zAxis), Config.DEBUG_SPAWN_ROUND)
		if handle then
			print(string.format("[Main] debug zombie %d spawned (health %d)", handle.id, handle.maxHealth))
		end
	end
end
