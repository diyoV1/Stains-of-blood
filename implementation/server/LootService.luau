--!strict
-- LootService (owner request 2026-12-04): zombie-kill drops (Bandage, Medkit, Kevlar Vest), a small inventory and armor.
--   * NPCService.Died by a player -> LootConfig.rollDrop. The drop sits on the floor (glowing box + label), bobbing,
--     for PICKUP_LIFETIME s; any living player who walks within PICKUP_RADIUS and has room takes it.
--   * Inventory = Player attributes Item_bandage / Item_medkit (counts). Armor = Player attribute Armor (0..ARMOR_MAX).
--   * Remote LootRemotes.UseItem (C->S, itemId): validated (known usable id, count > 0, Alive, not already using,
--     not at full health, rate-limited). The heal lands after the item's useTime if the player is still Alive.
--   * Armor: PlayerStateService.setDamageFilter -> LootConfig.absorb.
--   * New game: inventory and armor cleared (resetGame).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LootConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LootConfig"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local PlayerStateService = require(script.Parent:WaitForChild("PlayerStateService"))

local LootService = {}

type Drop = { id: string, part: BasePart, base: Vector3, born: number }

local drops: { Drop } = {}
local folder: Folder? = nil
local rng = Random.new()
local lastUse: { [Player]: number } = {}
local useToken: { [Player]: number } = {}
local connections: { RBXScriptConnection } = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function count(player: Player, id: string): number
	local v = player:GetAttribute(LootConfig.ITEM_PREFIX .. id)
	return if type(v) == "number" then v else 0
end

local function armorOf(player: Player): number
	local v = player:GetAttribute(LootConfig.ARMOR_ATTRIBUTE)
	return if type(v) == "number" then v else 0
end

local function aliveRoot(player: Player): BasePart?
	if PlayerStateService.getState(player) ~= "Alive" then
		return nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function floorAt(position: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	local zombies = Workspace:FindFirstChild("Zombies")
	if zombies then
		table.insert(exclude, zombies)
	end
	if folder then
		table.insert(exclude, folder)
	end
	params.FilterDescendantsInstances = exclude
	local hit = Workspace:Raycast(position + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), params)
	return if hit then hit.Position else position
end

local function makePart(id: string, at: Vector3): BasePart
	local def = LootConfig.ITEMS[id]
	local color = rgb(def.color)
	local part = Instance.new("Part")
	part.Name = "Loot_" .. id
	part.Size = if id == "vest" then Vector3.new(1.6, 1.8, 0.6) else Vector3.new(1.1, 0.7, 0.8)
	part.Material = if id == "vest" then Enum.Material.Fabric else Enum.Material.SmoothPlastic
	part.Color = color
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = CFrame.new(at)
	part:SetAttribute("LootId", id)
	if id ~= "vest" then
		-- a white cross on the box
		local cross = Instance.new("Part")
		cross.Name = "Cross"
		cross.Size = Vector3.new(0.5, 0.72, 0.15)
		cross.Color = if id == "medkit" then Color3.new(1, 1, 1) else Color3.fromRGB(200, 30, 30)
		cross.Material = Enum.Material.Neon
		cross.Anchored = true
		cross.CanCollide = false
		cross.CanQuery = false
		cross.CanTouch = false
		cross.CFrame = part.CFrame * CFrame.new(0, 0, -0.36)
		cross.Parent = part
	end
	local light = Instance.new("PointLight")
	light.Color = if id == "vest" then Color3.fromRGB(120, 170, 255) else Color3.fromRGB(255, 90, 80)
	light.Range = 8
	light.Brightness = 1.5
	light.Parent = part
	local board = Instance.new("BillboardGui")
	board.Name = "Label"
	board.Size = UDim2.fromScale(3, 0.9)
	board.StudsOffset = Vector3.new(0, 1.6, 0)
	board.LightInfluence = 0
	board.MaxDistance = 60
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.4)
	text.TextStrokeTransparency = 0.2
	text.Text = def.name
	text.Parent = board
	board.Parent = part
	part.Parent = folder
	return part
end

function LootService.dropAt(position: Vector3, id: string): boolean
	if LootConfig.ITEMS[id] == nil then
		return false
	end
	if #drops >= LootConfig.MAX_ON_GROUND then
		local oldest = table.remove(drops, 1)
		if oldest then
			oldest.part:Destroy()
		end
	end
	local at = floorAt(position) + Vector3.new(0, 0.9, 0)
	table.insert(drops, { id = id, part = makePart(id, at), base = at, born = os.clock() })
	return true
end

local function onDied(_id: number, source: any, position: Vector3)
	if not (typeof(source) == "Instance" and source:IsA("Player")) or typeof(position) ~= "Vector3" then
		return
	end
	local id = LootConfig.rollDrop(rng:NextNumber())
	if id then
		LootService.dropAt(position, id)
	end
end

local function give(player: Player, id: string)
	if id == "vest" then
		player:SetAttribute(LootConfig.ARMOR_ATTRIBUTE, LootConfig.ARMOR_MAX)
	else
		player:SetAttribute(LootConfig.ITEM_PREFIX .. id, count(player, id) + 1)
	end
	player:SetAttribute("LootPicked", id .. "|" .. tostring(os.clock()))
end

local function step()
	local t = os.clock()
	for i = #drops, 1, -1 do
		local d = drops[i]
		local age = t - d.born
		if age > LootConfig.PICKUP_LIFETIME or d.part.Parent == nil then
			d.part:Destroy()
			table.remove(drops, i)
			continue
		end
		-- blink in the last 5 s
		local fading = age > LootConfig.PICKUP_LIFETIME - 5 and math.floor(age * 4) % 2 == 0
		d.part.Transparency = if fading then 0.7 else 0
		d.part.CFrame = CFrame.new(d.base + Vector3.new(0, math.sin(age * 2) * 0.2, 0)) * CFrame.Angles(0, age * 1.2, 0)
		local cross = d.part:FindFirstChild("Cross") :: BasePart?
		if cross then
			cross.CFrame = d.part.CFrame * CFrame.new(0, 0, -0.36)
		end
		for _, player in Players:GetPlayers() do
			local root = aliveRoot(player)
			if
				root
				and (root.Position - d.base).Magnitude <= LootConfig.PICKUP_RADIUS
				and LootConfig.canTake(d.id, count(player, d.id), armorOf(player))
			then
				give(player, d.id)
				d.part:Destroy()
				table.remove(drops, i)
				break
			end
		end
	end
end

local function onUse(player: Player, id: any)
	if type(id) ~= "string" or table.find(LootConfig.USABLE, id :: any) == nil then
		return
	end
	local now = os.clock()
	if now - (lastUse[player] or -math.huge) < 0.4 then
		return
	end
	lastUse[player] = now
	if player:GetAttribute(LootConfig.USING_ATTRIBUTE) ~= nil or count(player, id) < 1 then
		return
	end
	if aliveRoot(player) == nil then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health >= humanoid.MaxHealth then
		return
	end
	local token = (useToken[player] or 0) + 1
	useToken[player] = token
	player:SetAttribute(LootConfig.USING_ATTRIBUTE, id)
	task.delay(LootConfig.ITEMS[id].useTime, function()
		if useToken[player] ~= token or player.Parent == nil then
			return
		end
		player:SetAttribute(LootConfig.USING_ATTRIBUTE, nil)
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if h == nil or PlayerStateService.getState(player) ~= "Alive" or count(player, id) < 1 then
			return
		end
		player:SetAttribute(LootConfig.ITEM_PREFIX .. id, count(player, id) - 1)
		h.Health = LootConfig.healed(id, h.Health, h.MaxHealth)
	end)
end

local function clear(player: Player)
	useToken[player] = (useToken[player] or 0) + 1
	player:SetAttribute(LootConfig.USING_ATTRIBUTE, nil)
	player:SetAttribute(LootConfig.ARMOR_ATTRIBUTE, 0)
	for _, id in LootConfig.USABLE do
		player:SetAttribute(LootConfig.ITEM_PREFIX .. id, 0)
	end
end

function LootService.init()
	local remotes = ReplicatedStorage:FindFirstChild(LootConfig.REMOTES_FOLDER)
	if remotes == nil then
		remotes = Instance.new("Folder")
		remotes.Name = LootConfig.REMOTES_FOLDER
		remotes.Parent = ReplicatedStorage
	end
	local use = Instance.new("RemoteEvent")
	use.Name = LootConfig.USE_REMOTE
	use.Parent = remotes
	table.insert(connections, use.OnServerEvent:Connect(onUse))
	local f = Instance.new("Folder")
	f.Name = "Loot"
	f.Parent = Workspace
	folder = f
	PlayerStateService.setDamageFilter(function(player: Player, amount: number): number
		local armor = armorOf(player)
		if armor <= 0 then
			return amount
		end
		local left, through = LootConfig.absorb(armor, amount)
		player:SetAttribute(LootConfig.ARMOR_ATTRIBUTE, math.floor(left + 0.5))
		return through
	end)
end

function LootService.start()
	for _, p in Players:GetPlayers() do
		clear(p)
	end
	table.insert(connections, Players.PlayerAdded:Connect(clear))
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(p: Player)
			lastUse[p], useToken[p] = nil, nil
		end)
	)
	NPCService.Died.connect(onDied)
	table.insert(connections, RunService.Heartbeat:Connect(step))
end

-- New game: drops removed, inventory and armor emptied.
function LootService.resetGame()
	for _, d in drops do
		d.part:Destroy()
	end
	table.clear(drops)
	for _, p in Players:GetPlayers() do
		clear(p)
	end
end

function LootService.stop()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
end

-- Going down cancels a use in progress (PlayerStateService does not know about items).
function LootService.cancelUse(player: Player)
	useToken[player] = (useToken[player] or 0) + 1
	player:SetAttribute(LootConfig.USING_ATTRIBUTE, nil)
end

return LootService
