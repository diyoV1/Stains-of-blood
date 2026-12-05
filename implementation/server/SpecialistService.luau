--!strict
-- SpecialistService (server, gap step 17, owner go 2026-12-05): the Wrath meter (SpecialistConfig).
--   * Every zombie a player kills (NPCService.Died with that player as the source) adds KILL_POWER to their Player
--     attribute "Wrath" (0..100), except while they wield the weapon.
--   * SpecialistRemotes.Use (no arguments, rate-limited): with a full meter and standing, the player gets the Grave
--     Howler for WIELD_TIME (WeaponService.giveTemporary, the same loan the Grinder uses; their guns come back after).
--     The meter is spent. Going down ends it (WeaponService.enterLastStand ends loans).
-- A new game empties every meter.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Specialist = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SpecialistConfig"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local WeaponService = require(script.Parent:WaitForChild("WeaponService"))
local PlayerStateService = require(script.Parent:WaitForChild("PlayerStateService"))

local C = Specialist.config
local L = Specialist.logic

local SpecialistService = {}

local lastUse: { [Player]: number } = {}

local function power(player: Player): number
	local v = player:GetAttribute(C.ATTRIBUTE)
	return if type(v) == "number" then v else 0
end

local function wielding(player: Player): boolean
	local e = player:GetAttribute(C.WIELD_END_ATTRIBUTE)
	return type(e) == "number" and e > Workspace:GetServerTimeNow()
end

local function onUse(player: Player)
	local now = os.clock()
	if now - (lastUse[player] or -math.huge) < 0.5 then
		return
	end
	lastUse[player] = now
	if PlayerStateService.getState(player) ~= "Alive" or wielding(player) or not L.ready(power(player)) then
		return
	end
	player:SetAttribute(C.ATTRIBUTE, 0)
	player:SetAttribute(C.WIELD_END_ATTRIBUTE, Workspace:GetServerTimeNow() + C.WIELD_TIME)
	WeaponService.giveTemporary(player, C.WEAPON_ID, C.WIELD_TIME)
	task.delay(C.WIELD_TIME, function()
		if player.Parent and not wielding(player) then
			player:SetAttribute(C.WIELD_END_ATTRIBUTE, nil)
		end
	end)
	print(string.format("[SpecialistService] %s unleashed %s", player.Name, C.NAME))
end

function SpecialistService.resetGame()
	for _, p in Players:GetPlayers() do
		p:SetAttribute(C.ATTRIBUTE, 0)
		p:SetAttribute(C.WIELD_END_ATTRIBUTE, nil)
	end
end

function SpecialistService.init()
	local folder = ReplicatedStorage:FindFirstChild(C.REMOTES_FOLDER)
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = C.REMOTES_FOLDER
		folder.Parent = ReplicatedStorage
	end
	local use = Instance.new("RemoteEvent")
	use.Name = C.USE_REMOTE
	use.Parent = folder
	use.OnServerEvent:Connect(onUse) -- no arguments are read
end

function SpecialistService.start()
	NPCService.Died.connect(function(_id: number, source: any)
		if typeof(source) == "Instance" and source:IsA("Player") and source.Parent then
			local p = source :: Player
			p:SetAttribute(C.ATTRIBUTE, L.afterKill(power(p), wielding(p)))
		end
	end)
	PlayerStateService.Downed.connect(function(player: Player)
		player:SetAttribute(C.WIELD_END_ATTRIBUTE, nil) -- the loan ended with last stand
	end)
	local function setup(p: Player)
		if p:GetAttribute(C.ATTRIBUTE) == nil then
			p:SetAttribute(C.ATTRIBUTE, 0)
		end
	end
	for _, p in Players:GetPlayers() do
		setup(p)
	end
	Players.PlayerAdded:Connect(setup)
	Players.PlayerRemoving:Connect(function(p)
		lastUse[p] = nil
	end)
end

return SpecialistService
