--!strict
-- QuestService (server, D-046): the side quest "The Conduit" (QuestConfig / QuestLogic).
--   Spots: BaseParts under Workspace.Map with attribute QuestSpot = "cell" / "altar" win. Otherwise cells go to the
--   floor under the centre of up to CELL_COUNT random zones (start zone last resort) and the Conduit stands
--   ALTAR_OFFSET studs in front of the first player spawn. No map / no spot = no quest (warning only).
--   Storm Cell prompt -> QuestLogic.takeCell; Conduit prompt -> startCharge, later claim (Arc Caster via
--   WeaponService.giveWeapon). Charging ticks every 0.2 s while a living player is within CHARGE_RADIUS.
--   Every prompt is re-checked on the server: alive character, distance <= reach + REACH_SLACK, stage.
-- Presentation: GameState attributes QuestStage / QuestCells / QuestCharge; QuestRemotes.QuestEvent (RemoteEvent, all
-- clients): (kind: "cell" | "ready" | "charging" | "done" | "claim", text: string).
-- Hooks (Main): dropPowerup(position) -> boolean (PowerupService.dropAt).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestConfig = require(Shared:WaitForChild("QuestConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
-- D-096: this map's names, colours and wonder weapon
local function theme(): QuestConfig.Theme
	local id = game:GetService("ReplicatedStorage"):GetAttribute("CurrentMap")
	if id == nil then
		local map = workspace:FindFirstChild("Map")
		id = map and map:GetAttribute("MapId")
	end
	return QuestConfig.themeFor(id)
end
local function weaponName(): string
	local def = WeaponConfig.get(theme().weapon) :: any
	return if def then def.displayName else theme().weapon
end
local QuestLogic = require(Shared:WaitForChild("QuestLogic"))
local PhoneConfig = require(Shared:WaitForChild("PhoneConfig")) -- D-104 tracker phone targets
local Signal = require(Shared:WaitForChild("Signal"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local WeaponService = require(script.Parent:WaitForChild("WeaponService"))

local TICK = 0.2 -- s — [ROBLOX]

local QuestService = {}
QuestService.Claimed = Signal.new() -- D-107: (player: Player) took the wonder weapon from the altar
local initialised = false
local started = false
local rng = Random.new()
local state: QuestLogic.State = QuestLogic.new()
local folder: Folder? = nil
local cellSpots: { Vector3 } = {}
local altarSpot: Vector3? = nil
local cellParts: { [number]: BasePart } = {}
local altarPrompt: ProximityPrompt? = nil
local altarCore: BasePart? = nil
local eventRemote: RemoteEvent
local cellCount = 0
local dropPowerup: ((position: Vector3) -> boolean)? = nil

function QuestService.setDropHook(fn: ((position: Vector3) -> boolean)?)
	dropPowerup = fn
end

local function color(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function gameState(): Instance?
	return ReplicatedStorage:FindFirstChild("GameState")
end

local function publish()
	local gs = gameState()
	if gs then
		gs:SetAttribute(QuestConfig.STAGE_ATTRIBUTE, state.stage)
		gs:SetAttribute(QuestConfig.CELLS_ATTRIBUTE, state.cells)
		gs:SetAttribute(QuestConfig.CHARGE_ATTRIBUTE, state.charge)
		gs:SetAttribute("QuestCellTotal", cellCount)
	end
end

local function announce(kind: string, text: string)
	eventRemote:FireAllClients(kind, text)
end

local function aliveRoot(player: Player): BasePart?
	if player:GetAttribute("LifeState") ~= nil and player:GetAttribute("LifeState") ~= "Alive" then
		return nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil
	end
	return root
end

local function inReach(player: Player, at: Vector3, reach: number): boolean
	local root = aliveRoot(player)
	return root ~= nil and (root.Position - at).Magnitude <= reach + QuestConfig.REACH_SLACK
end

-- Spots ---------------------------------------------------------------------------------------------------------

local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Include

local function floorBelow(from: Vector3, depth: number): Vector3?
	local map = Workspace:FindFirstChild("Map")
	if map == nil then
		return nil
	end
	-- only solid map geometry (markers are CanQuery = false or transparent volumes; skip non-collidable parts)
	floorParams.FilterDescendantsInstances = { map }
	local origin = from
	for _ = 1, 4 do
		local hit = Workspace:Raycast(origin, Vector3.new(0, -depth, 0), floorParams)
		if hit == nil then
			return nil
		end
		if hit.Instance.CanCollide then
			return hit.Position
		end
		origin = hit.Position - Vector3.new(0, 0.05, 0)
	end
	return nil
end

-- A random point on the zone's real floor: the floor hit must be near the bottom of the volume (not on top of a prop)
-- with HEADROOM studs of open air above. Tries SPOT_TRIES points in the inner 70 % of the volume.
local SPOT_TRIES = 16
local HEADROOM = 6
local function groundSpot(part: BasePart): Vector3?
	local bottom = part.Position.Y - part.Size.Y / 2
	for _ = 1, SPOT_TRIES do
		local offset = Vector3.new(
			(rng:NextNumber() - 0.5) * part.Size.X * 0.7,
			part.Size.Y / 2 - 0.5,
			(rng:NextNumber() - 0.5) * part.Size.Z * 0.7
		)
		local top = part.CFrame:PointToWorldSpace(offset)
		local floor = floorBelow(top, part.Size.Y + 4)
		if floor and floor.Y <= bottom + 2 then
			local map = Workspace:FindFirstChild("Map")
			floorParams.FilterDescendantsInstances = if map then { map } else {}
			local blocked = Workspace:Raycast(floor + Vector3.new(0, 0.2, 0), Vector3.new(0, HEADROOM, 0), floorParams)
			if blocked == nil or not blocked.Instance.CanCollide then
				return floor
			end
		end
	end
	return nil
end

local function findSpots()
	table.clear(cellSpots)
	altarSpot = nil
	local map = Workspace:FindFirstChild("Map")
	if map then
		for _, d in map:GetDescendants() do
			if d:IsA("BasePart") then
				local tag = d:GetAttribute(QuestConfig.SPOT_ATTRIBUTE)
				if tag == "cell" then
					table.insert(cellSpots, d.Position)
				elseif tag == "altar" and altarSpot == nil then
					altarSpot = d.Position
				end
			end
		end
	end
	if #cellSpots == 0 then
		local zones = MapMarkers.getZones()
		local others: { BasePart } = {}
		local startZones: { BasePart } = {}
		for _, z in zones do
			local ref = z.ref
			if typeof(ref) == "Instance" and ref:IsA("BasePart") then
				table.insert(if z.isStartZone then startZones else others, ref)
			end
		end
		local pickFrom = others
		if #pickFrom < QuestConfig.CELL_COUNT then
			for _, p in startZones do
				table.insert(pickFrom, p)
			end
		end
		for _, i in
			QuestLogic.pickDistinct(#pickFrom, QuestConfig.CELL_COUNT, function(k: number): number
				return rng:NextInteger(1, k)
			end)
		do
			local floor = groundSpot(pickFrom[i])
			if floor then
				table.insert(cellSpots, floor + Vector3.new(0, 1.6, 0))
			end
		end
	end
	if altarSpot == nil then
		local best: any = nil
		for _, s in MapMarkers.getPlayerSpawns() do
			if best == nil or s.order < best.order then
				best = s
			end
		end
		local ref = best and best.ref
		if typeof(ref) == "Instance" and ref:IsA("BasePart") then
			local want = ref.Position + ref.CFrame.LookVector * QuestConfig.ALTAR_OFFSET
			local floor = floorBelow(want + Vector3.new(0, 6, 0), 20)
			altarSpot = if floor then floor else ref.Position
		end
	end
	cellCount = math.min(QuestConfig.CELL_COUNT, #cellSpots)
end

-- World objects --------------------------------------------------------------------------------------------------

local function newPart(name: string, size: Vector3, c: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = c
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

local function addPrompt(parent: BasePart, action: string, object: string, hold: number, reach: number): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = reach
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F -- E is the right shoulder peek (D-042); every prompt uses F
	prompt.Parent = parent
	return prompt
end

-- D-104: marks a part as a tracker-phone objective (PhoneConfig.TAG + attributes; tags replicate to clients).
local function trackable(part: BasePart, label: string, priority: number, active: boolean)
	part:SetAttribute(PhoneConfig.LABEL_ATTR, label)
	part:SetAttribute(PhoneConfig.PRIORITY_ATTR, priority)
	part:SetAttribute(PhoneConfig.ACTIVE_ATTR, active)
	part:SetAttribute(PhoneConfig.MISSION_ATTR, weaponName()) -- the phone's mission list shows the wonder weapon
	CollectionService:AddTag(part, PhoneConfig.TAG)
end

local function everyoneClaimed(): boolean
	for _, p in Players:GetPlayers() do
		if not state.claimed[p.UserId] then
			return false
		end
	end
	return true
end

local function refreshAltar()
	local prompt = altarPrompt
	local core = altarCore
	if prompt == nil or core == nil then
		return
	end
	-- D-104: what the phone shows for the altar at this stage (hidden while items are still missing)
	local label = if state.stage == "charging"
		then "Defend " .. theme().altar
		elseif state.stage == "done" then "Take the " .. weaponName()
		else theme().charge .. " " .. theme().altar
	core:SetAttribute(PhoneConfig.LABEL_ATTR, label)
	core:SetAttribute(PhoneConfig.MISSION_ATTR, weaponName()) -- the map can change between games
	core:SetAttribute(
		PhoneConfig.ACTIVE_ATTR,
		state.stage == "charge" or state.stage == "charging" or (state.stage == "done" and not everyoneClaimed())
	)
	if state.stage == "cells" then
		prompt.Enabled = false
		core.Transparency = 0.6
	elseif state.stage == "charge" then
		prompt.Enabled = true
		prompt.ActionText = theme().charge .. " " .. theme().altar
		core.Transparency = 0.3
	elseif state.stage == "charging" then
		prompt.Enabled = false
		core.Transparency = 0.3 - 0.3 * state.charge
	else
		prompt.Enabled = true
		prompt.ActionText = "Take the " .. weaponName()
		core.Transparency = 0
	end
end

local function onCell(index: number, player: Player)
	local part = cellParts[index]
	if part == nil or not inReach(player, part.Position, QuestConfig.CELL_REACH) then
		return
	end
	if not QuestLogic.takeCell(state, index, cellCount) then
		return
	end
	part:Destroy()
	cellParts[index] = nil
	publish()
	refreshAltar()
	announce("cell", string.format("%s found a %s (%d/%d)", player.Name, theme().item, state.cells, cellCount))
	if state.stage == "charge" then
		announce("ready", string.format("All %s found. %s %s!", theme().items, theme().charge, theme().altar))
	end
end

local function onAltar(player: Player)
	local at = altarSpot
	if at == nil or not inReach(player, at, QuestConfig.CELL_REACH) then
		return
	end
	if state.stage == "charge" then
		if QuestLogic.startCharge(state) then
			publish()
			refreshAltar()
			announce("charging", string.format("%s is waking. Hold the area!", theme().altar:gsub("^%l", string.upper)))
		end
	elseif state.stage == "done" then
		local rewardId = theme().weapon
		if WeaponService.ownedIds(player)[rewardId] or WeaponService.ownedIds(player)[rewardId .. "_forged"] then
			return
		end
		if QuestLogic.claim(state, player.UserId) then
			if WeaponService.giveWeapon(player, rewardId) then
				announce("claim", player.Name .. " took the " .. weaponName())
				QuestService.Claimed.fire(player)
				refreshAltar() -- D-104: the phone stops pointing here once everyone has it
			else
				state.claimed[player.UserId] = nil -- could not give it (no loadout): try again later
			end
		end
	end
end

local function build()
	local f = folder
	if f == nil then
		return
	end
	f:ClearAllChildren()
	table.clear(cellParts)
	altarPrompt = nil
	altarCore = nil
	for i = 1, cellCount do
		local spot = cellSpots[i]
		local cell =
			newPart("StormCell_" .. i, Vector3.new(0.8, 1.6, 0.8), color(theme().itemColor), Enum.Material.Neon)
		cell.CFrame = CFrame.new(spot) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 359)), math.rad(12))
		local light = Instance.new("PointLight")
		light.Color = cell.Color
		light.Range = 10
		light.Brightness = 1.5
		light.Parent = cell
		local prompt =
			addPrompt(cell, "Take " .. theme().item, theme().item, QuestConfig.CELL_HOLD, QuestConfig.CELL_REACH)
		prompt.Triggered:Connect(function(player: Player)
			onCell(i, player)
		end)
		trackable(cell, theme().item, 1, true) -- D-104
		cell.Parent = f
		cellParts[i] = cell
	end
	local at = altarSpot
	if at then
		local base = newPart("ConduitBase", Vector3.new(3, 1.2, 3), Color3.fromRGB(46, 48, 54), Enum.Material.Slate)
		base.CanCollide = true
		base.CFrame = CFrame.new(at + Vector3.new(0, 0.6, 0))
		base.Parent = f
		local core = newPart("ConduitCore", Vector3.new(4, 1, 1), color(theme().altarColor), Enum.Material.Neon)
		core.Shape = Enum.PartType.Cylinder
		core.CFrame = CFrame.new(at + Vector3.new(0, 3.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
		core.Parent = f
		local light = Instance.new("PointLight")
		light.Color = core.Color
		light.Range = 16
		light.Parent = core
		local prompt = addPrompt(
			base,
			theme().charge .. " " .. theme().altar,
			theme().quest,
			QuestConfig.CLAIM_HOLD,
			QuestConfig.CELL_REACH
		)
		prompt.Triggered:Connect(onAltar)
		altarPrompt = prompt
		altarCore = core
		trackable(core, theme().altar, 2, false) -- D-104 (refreshAltar sets label / active)
	end
	refreshAltar()
end

local function anyoneNear(at: Vector3): boolean
	for _, p in Players:GetPlayers() do
		local root = aliveRoot(p)
		if root and (root.Position - at).Magnitude <= QuestConfig.CHARGE_RADIUS then
			return true
		end
	end
	return false
end

local function tick(dt: number)
	local at = altarSpot
	if at == nil or state.stage ~= "charging" then
		return
	end
	local done = QuestLogic.tick(state, dt, anyoneNear(at), QuestConfig)
	publish()
	refreshAltar()
	if done then
		announce("done", string.format("%s is awake! Take the %s.", theme().quest, weaponName()))
		if QuestConfig.REWARD_POWERUP and dropPowerup then
			dropPowerup(at + Vector3.new(0, 0, 4))
		end
	end
end

-- Lifecycle ---------------------------------------------------------------------------------------------------

function QuestService.resetGame()
	state = QuestLogic.new()
	findSpots()
	if cellCount == 0 or altarSpot == nil then
		warn("[QuestService] no quest spots on this map: " .. theme().quest .. " is off")
		cellCount = 0
		if folder then
			folder:ClearAllChildren()
		end
		state.stage = "off"
		publish()
		return
	end
	build()
	publish()
end

function QuestService.init()
	if initialised then
		return
	end
	initialised = true
	local remotes = Instance.new("Folder")
	remotes.Name = "QuestRemotes"
	remotes.Parent = ReplicatedStorage
	local r = Instance.new("RemoteEvent")
	r.Name = "QuestEvent"
	r.Parent = remotes
	eventRemote = r
	local f = Instance.new("Folder")
	f.Name = "Quest"
	f.Parent = Workspace
	folder = f
end

function QuestService.start()
	assert(initialised, "[QuestService] start() called before init()")
	if started then
		return
	end
	started = true
	QuestService.resetGame()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= TICK then
			tick(acc)
			acc = 0
		end
	end)
end

return QuestService
