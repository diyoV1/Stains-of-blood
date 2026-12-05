--!strict
-- MineService (server, D-091): the Grave Charge, our placeable mine (BO3 claymore mechanics,
-- research/zombies/placeable-mines.md).
--   * InteractSlot Kind "minebuy": a wall station; buying (Config.MINE_COST) sets Player attribute Mines = HOLD.
--   * Remote MineRemotes.Plant (C->S, no arguments): plants one mine PLANT_DISTANCE in front of the player, on the
--     ground, facing where they face. Validated: Alive, carries a mine, PLANT_COOLDOWN, ground found below.
--   * A zombie inside the mine's front arc (MineConfig.logic.triggers) after ARM_TIME sets it off:
--     DamageService.explode with round x random(100, 200) at the core (walls block it, players are never hurt).
--   * Each round start tops buyers up to HOLD (MineService.onRound). A new game removes every mine and the attribute;
--     a bleed-out (dead) takes the carried mines away.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local MineConfig = require(Shared:WaitForChild("MineConfig"))
local RoundConfig = require(Shared:WaitForChild("RoundConfig"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local InteractionService = require(script.Parent:WaitForChild("InteractionService"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))

local C = MineConfig
local L = MineConfig.logic

type Mine = { owner: Player, model: Model, at: Vector3, facing: Vector3, armedAt: number }

local MineService = {}
local mines: { Mine } = {}
local lastPlant: { [Player]: number } = {}
local nextShotId = -3000000 -- negative ids, a range of their own
local folder: Folder? = nil
local initialised = false

local function currentRound(): number
	local f = ReplicatedStorage:FindFirstChild(RoundConfig.STATE_FOLDER)
	local r = f and f:GetAttribute("Round")
	return if type(r) == "number" then r else 1
end

local function held(player: Player): number?
	local v = player:GetAttribute(C.ATTRIBUTE)
	return if type(v) == "number" then v else nil
end

local function piece(model: Model, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Parent = model
	return p
end

-- A small curved box on two legs, a bone-white skull mark on its face and a red lamp that lights once armed.
local function buildMine(cf: CFrame): (Model, Part)
	local m = Instance.new("Model")
	m.Name = "GraveCharge"
	local body = piece(
		m,
		Vector3.new(1.1, 0.75, 0.3),
		cf * CFrame.new(0, 0.55, 0),
		Color3.fromRGB(46, 50, 40),
		Enum.Material.Metal
	)
	m.PrimaryPart = body
	piece(
		m,
		Vector3.new(0.08, 0.3, 0.08),
		cf * CFrame.new(-0.35, 0.15, 0),
		Color3.fromRGB(30, 30, 30),
		Enum.Material.Metal
	)
	piece(
		m,
		Vector3.new(0.08, 0.3, 0.08),
		cf * CFrame.new(0.35, 0.15, 0),
		Color3.fromRGB(30, 30, 30),
		Enum.Material.Metal
	)
	piece(
		m,
		Vector3.new(0.34, 0.3, 0.02),
		cf * CFrame.new(0, 0.58, -0.16),
		Color3.fromRGB(220, 210, 190),
		Enum.Material.SmoothPlastic
	)
	local lamp = piece(
		m,
		Vector3.new(0.1, 0.1, 0.1),
		cf * CFrame.new(0.42, 0.88, 0),
		Color3.fromRGB(60, 10, 10),
		Enum.Material.Neon
	)
	return m, lamp
end

local function blastDef(round: number): any
	return {
		id = "grave_charge",
		displayName = C.NAME,
		CLASS = "launcher",
		ATTACK = "explosive",
		DAMAGE = 0,
		EXPLOSION_RADIUS = C.BLAST_RADIUS,
		EXPLOSION_DAMAGE = L.damage(round, math.random()),
		EXPLOSION_MIN_MULT = C.BLAST_MIN_MULT,
	}
end

local function detonate(index: number)
	local mine = table.remove(mines, index)
	if mine == nil then
		return
	end
	local center = mine.at + Vector3.new(0, 0.6, 0)
	mine.model:Destroy()
	DamageService.broadcastExplosion(nil, center, center, 0, C.BLAST_RADIUS)
	nextShotId -= 1
	DamageService.explode(if mine.owner.Parent then mine.owner else nil, blastDef(currentRound()), center, nextShotId)
end

local function onPlant(player: Player)
	local count = held(player)
	if count == nil or count <= 0 then
		return
	end
	local life = player:GetAttribute("LifeState")
	if life ~= nil and life ~= "Alive" then
		return
	end
	local t = os.clock()
	if t - (lastPlant[player] or -math.huge) < C.PLANT_COOLDOWN then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character == nil or root == nil or not root:IsA("BasePart") then
		return
	end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if look.Magnitude < 1e-3 then
		return
	end
	look = look.Unit
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, folder :: Folder }
	-- the spot in front must be reachable (no wall between) and have ground under it
	local front = root.Position + look * C.PLANT_DISTANCE
	if Workspace:Raycast(root.Position, look * C.PLANT_DISTANCE, params) then
		front = root.Position + look * 0.8
	end
	local ground = Workspace:Raycast(front, Vector3.new(0, -8, 0), params)
	if ground == nil then
		return
	end
	lastPlant[player] = t
	player:SetAttribute(C.ATTRIBUTE, count - 1)
	-- too many planted: the oldest of this player's goes away
	local mine_count = 0
	for _, m in mines do
		if m.owner == player then
			mine_count += 1
		end
	end
	if mine_count >= C.MAX_PLANTED then
		for i, m in mines do
			if m.owner == player then
				m.model:Destroy()
				table.remove(mines, i)
				break
			end
		end
	end
	local at = ground.Position
	local cf = CFrame.lookAt(at, at + look)
	local model, lamp = buildMine(cf)
	model.Parent = folder
	table.insert(mines, { owner = player, model = model, at = at, facing = look, armedAt = t + C.ARM_TIME })
	task.delay(C.ARM_TIME, function()
		if lamp.Parent then
			lamp.Color = Color3.fromRGB(255, 40, 30)
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 40, 30)
			light.Range = 4
			light.Brightness = 1.5
			light.Parent = lamp
		end
	end)
end

local function buildStation(anchor: BasePart)
	anchor.Transparency = 1
	local cost = Config.MINE_COST
	local board = Instance.new("Part")
	board.Name = "MineBoard"
	board.Anchored = true
	board.CanCollide = false
	board.CanQuery = false
	board.Size = Vector3.new(2.6, 2.2, 0.2)
	board.CFrame = anchor.CFrame
	board.Color = Color3.fromRGB(40, 26, 20)
	board.Material = Enum.Material.WoodPlanks
	board.Parent = anchor.Parent
	-- two outlined mines on the board (the BO3 wall shows the item's chalk outline; ours is a painted silhouette)
	for i, x in { -0.6, 0.6 } do
		local s = Instance.new("Part")
		s.Name = "MineOutline" .. i
		s.Anchored = true
		s.CanCollide = false
		s.CanQuery = false
		s.Size = Vector3.new(0.8, 0.55, 0.05)
		s.CFrame = anchor.CFrame * CFrame.new(x, 0, -0.12)
		s.Color = Color3.fromRGB(220, 210, 190)
		s.Material = Enum.Material.SmoothPlastic
		s.Parent = anchor.Parent
	end
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = "Buy " .. C.NAME
	pp.ObjectText = string.format("%d mines  %d %s", C.HOLD, cost, EconomyConfig.CURRENCY_NAME)
	pp.KeyboardKeyCode = Enum.KeyCode.F
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.HoldDuration = 0.4
	pp.RequiresLineOfSight = false
	pp.MaxActivationDistance = EconomyConfig.PROMPT_DISTANCE
	pp.Parent = board
	pp.Triggered:Connect(function(player: Player)
		if held(player) ~= nil then
			return -- bought already: refills come each round
		end
		local life = player:GetAttribute("LifeState")
		if life ~= nil and life ~= "Alive" then
			return
		end
		if not InteractionService.canBuy(player, anchor, EconomyConfig.PROMPT_DISTANCE + 3) then
			return
		end
		if EconomyService.trySpend(player, cost, "mine_buy") then
			player:SetAttribute(C.ATTRIBUTE, C.HOLD)
			player:SetAttribute("NoticeToast", C.NAME .. ": press 5 to plant|" .. tostring(os.clock()))
		end
	end)
end

-- Round start: buyers are topped up to HOLD.
function MineService.onRound(_round: number)
	for _, p in Players:GetPlayers() do
		local h = held(p)
		if h ~= nil then
			p:SetAttribute(C.ATTRIBUTE, L.refill(h))
		end
	end
end

-- A dead player (bled out) loses the mines they carry, like BO3's spectator respawn. Planted mines stay.
function MineService.onDeath(player: Player)
	player:SetAttribute(C.ATTRIBUTE, nil)
end

function MineService.resetGame()
	for _, m in mines do
		m.model:Destroy()
	end
	table.clear(mines)
	for _, p in Players:GetPlayers() do
		p:SetAttribute(C.ATTRIBUTE, nil)
	end
end

function MineService.init()
	if initialised then
		return
	end
	initialised = true
	local f = Instance.new("Folder")
	f.Name = "GraveCharges"
	f.Parent = Workspace
	folder = f
	local remotes = Instance.new("Folder")
	remotes.Name = C.REMOTES
	local plant = Instance.new("RemoteEvent")
	plant.Name = C.PLANT_REMOTE
	plant.Parent = remotes
	remotes.Parent = ReplicatedStorage
	plant.OnServerEvent:Connect(onPlant)
	if MapMarkers.hasMap() then
		for _, slot in MapMarkers.getInteractSlots() do
			local ref = slot.ref :: Instance?
			if slot.kind == "minebuy" and ref and ref:IsA("BasePart") then
				buildStation(ref)
			end
		end
	end
end

function MineService.start()
	Players.PlayerRemoving:Connect(function(p: Player)
		lastPlant[p] = nil
		for i = #mines, 1, -1 do
			if mines[i].owner == p then
				mines[i].model:Destroy()
				table.remove(mines, i)
			end
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < C.CHECK_RATE or #mines == 0 then
			return
		end
		acc = 0
		local t = os.clock()
		local alive = NPCService.getAlive()
		for i = #mines, 1, -1 do
			local m = mines[i]
			if t >= m.armedAt then
				for _, h in alive do
					local d = h.root.Position - m.at
					if math.abs(d.Y) < 6 and L.triggers(d.X, d.Z, m.facing.X, m.facing.Z) then
						detonate(i)
						break
					end
				end
			end
		end
	end)
end

return MineService
