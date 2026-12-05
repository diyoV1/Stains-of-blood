--!strict
-- HoundService (server, gap step 7, owner go 2026-12-05): "Hound Night", the special round (HoundConfig, research
-- zombies/dog-rounds.md, BO3 `_zm_ai_dogs.gsc` rules). RoundService asks it through special-round hooks (Main):
--   * isSpecialRound(round): true on the scheduled hound night (first on rounds 5-7, then every 4-5 rounds).
--   * beginNight(round, players): GameState.SpecialRound = "hounds" (client banner + red fog), PRE_DELAY s of build-up,
--     then hounds come out near the standing players (not through windows), at most 2 alive per standing player,
--     faster as the round goes on, until the budget (players x 6, later x 8) is spent.
--   * remaining(): hounds still to come; the round ends when that is 0 and none are alive.
--   * finishNight(round): the last hound's spot gets a Resupply; the next hound night is scheduled.
-- A hound is a zombie (NPCService) shrunk to HoundConfig.SCALE with its humanoid body hidden and a four-legged body
-- built from parts welded to its root. The hound's own parts are the hit areas (named Hitbox_Head / Hitbox_Torso /
-- Hitbox_Leg*, so headshots work); the hidden body's hitboxes stop taking hits. Legs are animated by the client
-- (HoundAnimator). Speed / bite damage [ROBLOX] HYPOTHESIS (BO3 values are asset data, UNKNOWN).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hound = require(Shared:WaitForChild("HoundConfig"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local SpawnService = require(script.Parent:WaitForChild("SpawnService"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))

local C = Hound.config
local L = Hound.logic

local HoundService = {}

local rng = Random.new()
local nextRound = 0 -- the round of the next hound night
local nightIndex = 0 -- hound nights played this game
local token = 0
local budget = 0
local spawned = 0
local alive: { [number]: boolean } = {}
local lastDeathAt: Vector3? = nil
local zoneParts: { BasePart } = {}
local dropHook: ((position: Vector3, id: string) -> boolean)? = nil

local DARK = Color3.fromRGB(26, 20, 18)
local EMBER = Color3.fromRGB(255, 90, 30)

function HoundService.setDropHook(fn: ((position: Vector3, id: string) -> boolean)?)
	dropHook = fn
end

local function gameState(): Instance?
	return ReplicatedStorage:FindFirstChild("GameState")
end

local function standingPlayers(): { Player }
	local out = {}
	for _, p in Players:GetPlayers() do
		local life = p:GetAttribute("LifeState")
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if (life == nil or life == "Alive") and root then
			table.insert(out, p)
		end
	end
	return out
end

local function insideZone(pos: Vector3): boolean
	if #zoneParts == 0 then
		return true
	end
	for _, part in zoneParts do
		local p = part.CFrame:PointToObjectSpace(pos)
		local h = part.Size / 2
		if math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y + 4 and math.abs(p.Z) <= h.Z then
			return true
		end
	end
	return false
end

-- A floor spot 16-26 studs from a random standing player, in the same open space (clear line), inside a zone.
local function spotNearPlayers(): CFrame?
	local players = standingPlayers()
	if #players == 0 then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local zombies = Workspace:FindFirstChild("Zombies")
	if zombies then
		table.insert(ignore, zombies)
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	for _ = 1, 12 do
		local target = players[rng:NextInteger(1, #players)]
		local root = (target.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
		local angle = rng:NextNumber() * math.pi * 2
		local dist = rng:NextNumber(16, 26)
		local flat = Vector3.new(math.cos(angle), 0, math.sin(angle)) * dist
		local eye = root.Position + Vector3.new(0, 1.5, 0)
		-- the hound must be reachable: nothing solid between the player and the spot
		if Workspace:Raycast(eye, flat, params) == nil then
			local above = eye + flat
			local floor = Workspace:Raycast(above, Vector3.new(0, -12, 0), params)
			if floor and insideZone(floor.Position) then
				return CFrame.lookAt(floor.Position, Vector3.new(root.Position.X, floor.Position.Y, root.Position.Z))
			end
		end
	end
	return nil
end

-- Builds the hound body on a (shrunk) zombie: hides the humanoid body, welds a four-legged body to the root.
local function shapeHound(handle: NPCService.ZombieHandle)
	local model = handle.model
	local root = handle.root
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d ~= root then
				d.Transparency = 1
			end
			if string.sub(d.Name, 1, 7) == "Hitbox_" then
				d.CanQuery = false -- the hound's own parts take the hits
			end
		elseif d:IsA("Decal") then
			d.Transparency = 1
		end
	end
	model:SetAttribute("Hound", true)
	local _, size = model:GetBoundingBox()
	local groundY = -(root.Position.Y - (model:GetBoundingBox().Position.Y - size.Y / 2))
	local body = Instance.new("Folder")
	body.Name = "HoundBody"
	body.Parent = model
	local function part(name: string, s: Vector3, at: CFrame, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = s
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = true
		p.Massless = true
		p.CastShadow = true
		p.CFrame = root.CFrame * at
		p.Parent = body
		return p
	end
	local function weld(p: BasePart, to: BasePart)
		local w = Instance.new("WeldConstraint")
		w.Part0 = to
		w.Part1 = p
		w.Parent = p
	end
	-- forward = -Z of the root
	local bodyY = groundY + 1.55
	local torso = part("Hitbox_Torso", Vector3.new(1.15, 1.05, 2.7), CFrame.new(0, bodyY, 0), DARK)
	weld(torso, root)
	local chest = part("Chest", Vector3.new(1.3, 1.25, 1.0), CFrame.new(0, bodyY + 0.1, -1.05), DARK)
	chest.CanQuery = false
	weld(chest, torso)
	local head = part("Hitbox_Head", Vector3.new(0.95, 0.85, 1.0), CFrame.new(0, bodyY + 0.65, -1.85), DARK)
	weld(head, torso)
	local snout = part("Snout", Vector3.new(0.55, 0.45, 0.7), CFrame.new(0, bodyY + 0.5, -2.55), DARK)
	snout.CanQuery = false
	weld(snout, head)
	for _, side in { -1, 1 } do
		local eye = part(
			"Eye",
			Vector3.new(0.14, 0.12, 0.08),
			CFrame.new(0.25 * side, bodyY + 0.8, -2.36),
			EMBER,
			Enum.Material.Neon
		)
		eye.CanQuery = false
		weld(eye, head)
		local ear = part(
			"Ear",
			Vector3.new(0.22, 0.4, 0.15),
			CFrame.new(0.32 * side, bodyY + 1.2, -1.75) * CFrame.Angles(0.3, 0, 0.25 * side),
			DARK
		)
		ear.CanQuery = false
		weld(ear, head)
	end
	local tail =
		part("Tail", Vector3.new(0.2, 0.2, 1.1), CFrame.new(0, bodyY + 0.35, 1.7) * CFrame.Angles(0.5, 0, 0), DARK)
	tail.CanQuery = false
	weld(tail, torso)
	-- legs on Motor6Ds (the client swings them: HoundAnimator)
	local legLen = 1.15 -- hip (bodyY - 0.4) down to the floor
	for i, at in
		{
			Vector3.new(-0.45, 0, -1.0),
			Vector3.new(0.45, 0, -1.0),
			Vector3.new(-0.45, 0, 1.0),
			Vector3.new(0.45, 0, 1.0),
		}
	do
		local hip = CFrame.new(at.X, -0.4, at.Z) -- in torso space
		local leg = part(
			"Hitbox_Leg" .. i,
			Vector3.new(0.3, legLen, 0.3),
			CFrame.new(0, bodyY, 0) * hip * CFrame.new(0, -legLen / 2, 0),
			DARK
		)
		local m = Instance.new("Motor6D")
		m.Name = "Leg" .. i
		m.Part0 = torso
		m.Part1 = leg
		m.C0 = hip
		m.C1 = CFrame.new(0, legLen / 2, 0)
		m.Parent = torso
	end
	local glow = Instance.new("PointLight")
	glow.Color = EMBER
	glow.Range = 7
	glow.Brightness = 1.2
	glow.Parent = head
end

local function prepare(handle: NPCService.ZombieHandle)
	local maxHealth = L.health(nightIndex)
	NPCService.applyVariant(
		handle.id,
		"hound",
		maxHealth / math.max(1, handle.maxHealth),
		C.SCALE,
		EMBER,
		{ SpeedMult = C.SPEED_MULT, DamageMult = C.DAMAGE_MULT, ForceSprint = true }
	)
	shapeHound(handle)
end

local function spawnOne(round: number): boolean
	local at = spotNearPlayers()
	if at == nil then
		-- no open floor near anyone: come out of a normal spawn instead
		local handle = SpawnService.spawnSpecial(round)
		if handle then
			prepare(handle)
			alive[handle.id] = true
			return true
		end
		return false
	end
	local handle = SpawnService.spawnAt(at, round, prepare)
	if handle == nil then
		return false
	end
	alive[handle.id] = true
	return true
end

local function countAlive(): number
	local n = 0
	for _ in alive do
		n += 1
	end
	return n
end

-- Special-round hooks (RoundService) ------------------------------------------------------------------------

function HoundService.isSpecialRound(round: number): boolean
	-- test switch: ServerStorage attribute SoB_ForceHoundNight = true makes the next round a hound night (server only,
	-- clients cannot set it)
	local ServerStorage = game:GetService("ServerStorage")
	if ServerStorage:GetAttribute("SoB_ForceHoundNight") == true then
		ServerStorage:SetAttribute("SoB_ForceHoundNight", nil)
		return true
	end
	return C.ENABLED and round == nextRound
end

function HoundService.beginNight(round: number, players: number)
	token += 1
	local myToken = token
	nightIndex += 1
	budget = L.budget(nightIndex, players)
	spawned = 0
	table.clear(alive)
	lastDeathAt = nil
	local state = gameState()
	if state then
		state:SetAttribute("SpecialRound", "hounds")
	end
	print(string.format("[HoundService] hound night %d on round %d: %d hounds", nightIndex, round, budget))
	task.spawn(function()
		task.wait(C.PRE_DELAY)
		while token == myToken and spawned < budget do
			local standing = #standingPlayers()
			if standing > 0 and L.canSpawn(countAlive(), standing) then
				if spawnOne(round) then
					spawned += 1
				end
				task.wait(L.spawnWait(nightIndex, spawned, budget))
			else
				task.wait(0.5)
			end
		end
	end)
end

function HoundService.remaining(): number
	return math.max(0, budget - spawned)
end

function HoundService.finishNight(round: number)
	token += 1
	local state = gameState()
	if state then
		state:SetAttribute("SpecialRound", nil)
	end
	if lastDeathAt and dropHook then
		dropHook(lastDeathAt, C.REWARD)
	end
	nextRound = L.nextRound(round, rng:NextNumber())
	budget, spawned = 0, 0
	table.clear(alive)
	print(string.format("[HoundService] next hound night on round %d", nextRound))
end

-- Lifecycle -------------------------------------------------------------------------------------------------

function HoundService.resetGame()
	token += 1
	nightIndex = 0
	budget, spawned = 0, 0
	table.clear(alive)
	nextRound = L.firstRound(1, rng:NextNumber())
	local state = gameState()
	if state then
		state:SetAttribute("SpecialRound", nil)
	end
end

function HoundService.init()
	for _, z in MapMarkers.getZones() do
		local ref = z.ref
		if typeof(ref) == "Instance" and ref:IsA("BasePart") then
			table.insert(zoneParts, ref)
		end
	end
	HoundService.resetGame()
end

function HoundService.start()
	NPCService.Died.connect(function(id: number, _source: any, position: Vector3)
		if alive[id] then
			alive[id] = nil
			if typeof(position) == "Vector3" then
				lastDeathAt = position
			end
		end
	end)
	NPCService.Despawned.connect(function(id: number)
		if alive[id] then
			alive[id] = nil
			spawned = math.max(0, spawned - 1) -- lost without dying: it comes back
		end
	end)
end

return HoundService
