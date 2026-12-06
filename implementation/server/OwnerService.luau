--!strict
-- OwnerService (server, D-111): who the owner is, and the owner-only test commands (OwnerConfig).
-- Owner = playing in Studio, or the place's creator (user place), or rank 255 in the owning group (group place).
-- Sets Player attribute IsOwner on join. Other services call OwnerService.isOwner(player) to unlock everything.
-- Remote OwnerCommand (command, arg): refused unless the sender is the owner; known commands only; 5 a second.
-- Game services are required when a command runs (they only exist after the map is picked; a PvP map has fewer).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local OwnerConfig = require(Shared:WaitForChild("OwnerConfig"))
local PhoneConfig = require(Shared:WaitForChild("PhoneConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))

local OwnerService = {}

local owners: { [Player]: boolean } = {}
local rate: { [Player]: { n: number, t: number } } = {}
local godHooked = false

local function decide(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return game.CreatorId ~= 0 and player.UserId == game.CreatorId
	end
	if game.CreatorType == Enum.CreatorType.Group and game.CreatorId ~= 0 then
		local ok, rank = pcall(function()
			return player:GetRankInGroup(game.CreatorId)
		end)
		return ok and rank == 255
	end
	return false
end

function OwnerService.isOwner(player: Player): boolean
	local v = owners[player]
	if v == nil then
		v = decide(player)
		owners[player] = v
	end
	return v
end

local function service(name: string): any?
	local m = script.Parent:FindFirstChild(name)
	if m == nil then
		return nil
	end
	local ok, s = pcall(require, m)
	return if ok then s else nil
end

local function root(player: Player): BasePart?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function hookGod()
	if godHooked then
		return
	end
	local PlayerStateService = service("PlayerStateService")
	if PlayerStateService == nil then
		return
	end
	godHooked = true
	PlayerStateService.addDamageFilter(function(player: Player, amount: number): number
		if player:GetAttribute(OwnerConfig.GOD_ATTRIBUTE) == true and OwnerService.isOwner(player) then
			return 0
		end
		return amount
	end)
end

local function killAll()
	local NPCService = service("NPCService")
	if NPCService == nil then
		return
	end
	-- finite damage: ZombieHealth refuses math.huge (it was a no-op before 2026-12-06)
	for _, h in NPCService.getAlive() do
		local health = NPCService.getHealth(h.id)
		NPCService.damage(h.id, (health or h.maxHealth) + 1)
	end
end

local handlers: { [string]: (Player, any) -> () } = {
	points = function(player)
		local Economy = service("EconomyService")
		if Economy then
			Economy.award(player, OwnerConfig.POINTS, "owner")
		end
	end,
	doors = function()
		local Interaction = service("InteractionService")
		if Interaction and Interaction.devOpenAll then
			Interaction.devOpenAll()
		end
	end,
	power = function()
		local Interaction = service("InteractionService")
		if Interaction and Interaction.devPowerOn then
			Interaction.devPowerOn()
		end
	end,
	killall = function()
		killAll()
	end,
	soulseal = function(player)
		local Souls = service("SoulSealsService")
		if Souls and Souls.devTrial then
			Souls.devTrial(player)
		end
	end,
	soulaltar = function()
		local Souls = service("SoulSealsService")
		if Souls and Souls.devAltar then
			Souls.devAltar()
		end
	end,
	round = function(_, arg)
		if type(arg) ~= "number" or arg ~= arg then
			return
		end
		local n = math.clamp(math.floor(arg), 1, OwnerConfig.MAX_ROUND)
		local Round = service("RoundService")
		local Spawn = service("SpawnService")
		if Round and Round.devSetNextRound and Spawn then
			Round.devSetNextRound(n)
			Spawn.stopRound()
			killAll()
		end
	end,
	weapon = function(player, arg)
		if type(arg) ~= "string" or #arg > 64 or WeaponConfig.get(arg) == nil then
			return
		end
		local Weapons = service("WeaponService")
		if Weapons then
			Weapons.giveWeapon(player, arg)
		end
	end,
	god = function(player)
		hookGod()
		player:SetAttribute(OwnerConfig.GOD_ATTRIBUTE, player:GetAttribute(OwnerConfig.GOD_ATTRIBUTE) ~= true)
	end,
	heal = function(player)
		local c = player.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if h then
			h.Health = h.MaxHealth
		end
	end,
	-- arg = a part the tracker phone lists (tagged PhoneConfig.TAG): stand next to it
	teleport = function(player, arg)
		if
			typeof(arg) ~= "Instance"
			or not arg:IsA("BasePart")
			or not CollectionService:HasTag(arg, PhoneConfig.TAG)
		then
			return
		end
		local r = root(player)
		if r == nil then
			return
		end
		-- a clear spot next to it (a character-sized box with nothing solid in it), nearest first
		local at = (arg :: BasePart).Position
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { player.Character :: Model }
		params.RespectCanCollide = true
		local target = CFrame.new(at + Vector3.new(0, 3.5, 0))
		local found = false
		for _, d in { 3, 5, 8 } do
			for k = 0, 7 do
				local a = k * math.pi / 4
				local spot = at + Vector3.new(math.cos(a) * d, 3.2, math.sin(a) * d)
				if #workspace:GetPartBoundsInBox(CFrame.new(spot), Vector3.new(2.5, 5, 2.5), params) == 0 then
					target = CFrame.lookAt(spot, Vector3.new(at.X, spot.Y, at.Z))
					found = true
					break
				end
			end
			if found then
				break
			end
		end
		local Guard = service("MovementGuard")
		if Guard then
			Guard.grantTeleport(player, target)
		end
		(player.Character :: Model):PivotTo(target)
	end,
}

local function onCommand(player: Player, command: any, arg: any)
	if not OwnerService.isOwner(player) or type(command) ~= "string" or not OwnerConfig.COMMANDS[command] then
		return
	end
	local now = os.clock()
	local r = rate[player] or { n = 0, t = now }
	if now - r.t >= 1 then
		r.n, r.t = 0, now
	end
	r.n += 1
	rate[player] = r
	if r.n > 5 then
		return
	end
	local f = handlers[command]
	local ok, err = pcall(f, player, arg)
	if not ok then
		warn("[OwnerService] " .. command .. " failed: " .. tostring(err))
	end
end

function OwnerService.init()
	local old = ReplicatedStorage:FindFirstChild(OwnerConfig.REMOTE)
	if old then
		old:Destroy()
	end
	local e = Instance.new("RemoteEvent")
	e.Name = OwnerConfig.REMOTE
	e.Parent = ReplicatedStorage
	e.OnServerEvent:Connect(onCommand)
end

function OwnerService.start()
	local function join(p: Player)
		p:SetAttribute(OwnerConfig.ATTRIBUTE, OwnerService.isOwner(p))
	end
	for _, p in Players:GetPlayers() do
		task.spawn(join, p)
	end
	Players.PlayerAdded:Connect(join)
	Players.PlayerRemoving:Connect(function(p)
		owners[p] = nil
		rate[p] = nil
	end)
end

return OwnerService
