--!strict
-- GrenadeService (owner request 2026-12-04): server-authoritative frag grenades.
--   Remote GrenadeRemotes.Throw (C->S): (origin: Vector3, direction: Vector3). Validated: types, finite, unit direction,
--   origin within MAX_ORIGIN_OFFSET of the thrower's head, player Alive, cooldown, count > 0.
--   The server spawns a ball (server-owned physics, visible to everyone), and after FUSE seconds blows it up through
--   DamageService.explode (zombies only, line of sight, falloff; players are never hurt, like the rocket) and draws the
--   blast on every client through DamageService.broadcastExplosion.
--   Count: Player attribute "Grenades": START_COUNT on a new game, + REFILL_PER_ROUND each round (max MAX_COUNT).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Grenade = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GrenadeConfig"))
local WeaponConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeaponConfig"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))

local C = Grenade.config
local Logic = Grenade.logic

local GrenadeService = {}

local lastThrow: { [Player]: number } = {}
local round = 1
local nextShotId = -1 -- negative ids: never collide with gun shot ids
local folder: Folder? = nil

local function finiteVector(v: Vector3): boolean
	return v.X == v.X
		and v.Y == v.Y
		and v.Z == v.Z
		and math.abs(v.X) < 1e6
		and math.abs(v.Y) < 1e6
		and math.abs(v.Z) < 1e6
end

local function blastDef(): any
	-- a def-like table for DamageService.explode (same fields the rocket uses)
	local base = WeaponConfig.get("sunder_rl")
	local def: any = if base then table.clone(base :: any) else {}
	def.id = "frag_grenade"
	def.displayName = "Frag"
	def.EXPLOSION_RADIUS = C.RADIUS
	def.EXPLOSION_DAMAGE = Logic.centreDamage(round)
	def.EXPLOSION_MIN_MULT = C.EDGE_MULT
	return def
end

-- 2026-12-05: the thrown grenade looks like the real model ("M67 Fragmentation Grenade" by Vextin, CC BY), welded to
-- the invisible physics ball; plain ball if the model has not loaded.
local function attachModel(ball: Part)
	local models = ReplicatedStorage:FindFirstChild("SoBWeapons")
	local source = models and models:FindFirstChild(C.MODEL_ID)
	if source == nil or not source:IsA("Model") then
		return
	end
	local copy = source:Clone()
	local extent = copy:GetExtentsSize()
	local longest = math.max(extent.X, extent.Y, extent.Z)
	if longest <= 0 then
		copy:Destroy()
		return
	end
	copy:ScaleTo(copy:GetScale() * C.MODEL_LENGTH / longest)
	local cf = copy:GetBoundingBox()
	copy:PivotTo(ball.CFrame * cf:ToObjectSpace(copy:GetPivot()))
	for _, d in copy:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0 = ball
			w.Part1 = d
			w.Parent = d
		end
	end
	copy.Parent = ball
	ball.Transparency = 1
end

local function detonate(player: Player, ball: BasePart)
	local center = ball.Position + Vector3.new(0, 0.5, 0)
	ball:Destroy()
	DamageService.broadcastExplosion(nil, center, center, 0, C.RADIUS)
	nextShotId -= 1
	DamageService.explode(if player.Parent then player else nil, blastDef(), center, nextShotId)
end

local function onThrow(player: Player, origin: any, direction: any)
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
		return
	end
	if not finiteVector(origin) or not finiteVector(direction) then
		return
	end
	local mag = direction.Magnitude
	if mag < 0.9 or mag > 1.1 then
		return
	end
	local now = os.clock()
	if now - (lastThrow[player] or -math.huge) < C.COOLDOWN then
		return
	end
	local count = player:GetAttribute(C.ATTRIBUTE)
	if type(count) ~= "number" or count < 1 then
		return
	end
	if player:GetAttribute("LifeState") ~= nil and player:GetAttribute("LifeState") ~= "Alive" then
		return
	end
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if head == nil or not head:IsA("BasePart") or (head.Position - origin).Magnitude > C.MAX_ORIGIN_OFFSET then
		return
	end
	lastThrow[player] = now
	player:SetAttribute(C.ATTRIBUTE, count - 1)

	local start, velocity = Logic.launch(origin, direction)
	local ball = Instance.new("Part")
	ball.Name = "Grenade"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * C.BALL_SIZE
	ball.Color = Color3.fromRGB(52, 60, 40)
	ball.Material = Enum.Material.Metal
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CustomPhysicalProperties = PhysicalProperties.new(2, 0.8, 0.25)
	ball.CFrame = CFrame.new(start)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 40, 20)
	light.Range = 5
	light.Brightness = 2
	light.Parent = ball
	ball.Parent = folder or Workspace
	-- no collisions with characters (the thrower would bump it); world and zombies only
	pcall(function()
		ball.CollisionGroup = "ZombieCorpses"
	end)
	ball:SetNetworkOwner(nil)
	ball.AssemblyLinearVelocity = velocity
	ball.AssemblyAngularVelocity = Vector3.new(math.random() * 8 - 4, 0, 6)
	attachModel(ball)
	task.delay(C.FUSE, function()
		if ball.Parent then
			detonate(player, ball)
		end
	end)
end

function GrenadeService.init()
	local remotes = ReplicatedStorage:FindFirstChild(C.REMOTES_FOLDER)
	if remotes == nil then
		remotes = Instance.new("Folder")
		remotes.Name = C.REMOTES_FOLDER
		remotes.Parent = ReplicatedStorage
	end
	local throw = Instance.new("RemoteEvent")
	throw.Name = C.THROW_REMOTE
	throw.Parent = remotes
	throw.OnServerEvent:Connect(onThrow)
	local f = Instance.new("Folder")
	f.Name = "Grenades"
	f.Parent = Workspace
	folder = f
end

function GrenadeService.start()
	local function give(player: Player)
		if player:GetAttribute(C.ATTRIBUTE) == nil then
			player:SetAttribute(C.ATTRIBUTE, C.START_COUNT)
		end
	end
	for _, p in Players:GetPlayers() do
		give(p)
	end
	Players.PlayerAdded:Connect(give)
	Players.PlayerRemoving:Connect(function(p)
		lastThrow[p] = nil
	end)
end

-- New game: everyone back to the start count.
function GrenadeService.resetGame()
	round = 1
	for _, p in Players:GetPlayers() do
		p:SetAttribute(C.ATTRIBUTE, C.START_COUNT)
	end
end

-- New round: refill (the first round keeps the start count).
function GrenadeService.onRoundStarted(newRound: number)
	local first = round == 1 and newRound == 1
	round = newRound
	if first then
		return
	end
	for _, p in Players:GetPlayers() do
		local c = p:GetAttribute(C.ATTRIBUTE)
		p:SetAttribute(C.ATTRIBUTE, Logic.refill(if type(c) == "number" then c else 0))
	end
end

return GrenadeService
