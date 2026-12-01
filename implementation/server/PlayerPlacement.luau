--!strict
-- PlayerPlacement: INTERIM placement of characters at PlayerSpawn markers + "Players" collision group.
-- Spec: architecture/map-markers.md section 9.3 says PlayerStateService loads characters itself
-- (CharacterAutoLoads = false) at the PlayerSpawn whose Order equals the player's slot. PlayerStateService is a later
-- step, so for now Roblox keeps auto-loading characters and this module only pivots each new character to the free
-- slot's marker. Replace by PlayerStateService (TODO step 7+); delete this module then.
--
-- Slot = lowest Order in 1..Config.MAX_PLAYERS not held by another player; released when the player leaves.
-- Only runs when a map is loaded (Main adds it conditionally).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local MovementGuard = require(script.Parent:WaitForChild("MovementGuard"))

local SPAWN_LIFT = 3.5 -- studs above the marker's centre so the character settles on the floor — [ROBLOX] presentation

local PlayerPlacement = {}

local initialised = false
local started = false
local slotOf: { [Player]: number } = {}
local markerByOrder: { [number]: BasePart } = {}

local function takeSlot(player: Player): number?
	local taken: { [number]: boolean } = {}
	for _, order in slotOf do
		taken[order] = true
	end
	for order = 1, Config.MAX_PLAYERS do
		if not taken[order] then
			slotOf[player] = order
			return order
		end
	end
	return nil
end

local function onCharacter(player: Player, character: Model)
	local function assignGroup(d: Instance)
		if d:IsA("BasePart") then
			d.CollisionGroup = MapMarkers.COLLISION_GROUPS.Players
		end
	end
	for _, d in character:GetDescendants() do
		assignGroup(d)
	end
	character.DescendantAdded:Connect(assignGroup)

	local order = slotOf[player] or takeSlot(player)
	local marker = if order then markerByOrder[order] else nil
	if marker == nil then
		return
	end
	-- Yields until the character is built; the character may be gone by then.
	if character:WaitForChild("HumanoidRootPart", 10) and character.Parent ~= nil then
		local target = marker.CFrame * CFrame.new(0, SPAWN_LIFT, 0)
		MovementGuard.grantTeleport(player, target) -- before the move, same frame: the guard must not read it as a hack
		character:PivotTo(target)
	end
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		task.spawn(onCharacter, player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

function PlayerPlacement.init()
	if initialised then
		return
	end
	initialised = true
	for _, p in MapMarkers.getPlayerSpawns() do
		markerByOrder[p.order] = p.ref :: BasePart
	end
end

function PlayerPlacement.start()
	assert(initialised, "[PlayerPlacement] start() called before init()")
	if started then
		return
	end
	started = true
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		slotOf[player] = nil
	end)
end

return PlayerPlacement
