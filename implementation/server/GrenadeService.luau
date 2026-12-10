--!strict
-- GrenadeService (owner request 2026-12-04): server-authoritative frag grenades.
--   Remote GrenadeRemotes.Throw (C->S): (origin: Vector3, direction: Vector3). Validated: types, finite, unit direction,
--   origin within MAX_ORIGIN_OFFSET of the thrower's head, player Alive, cooldown, count > 0.
--   The server spawns a ball (server-owned physics, visible to everyone), and after FUSE seconds blows it up through
--   DamageService.explode (zombies only, line of sight, falloff; players are never hurt, like the rocket) and draws the
--   blast on every client through DamageService.broadcastExplosion.
--   Count: Player attribute "Grenades": START_COUNT on a new game, BO3 refill table each round (not when downed).
-- Gap step 8 (2026-12-05): the same remote throws the Wailing Doll lure when the 3rd argument is "lure" (LureConfig):
--   count in attribute "Lures" (from the box only, GrenadeService.giveLures); once it lands it wails for ACTIVE_TIME,
--   registered with the zombie AI as a point of interest (lure hooks, set by Main), then blows up.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SoundConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundConfig"))

local Grenade = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GrenadeConfig"))
local WeaponConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeaponConfig"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local Lure = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LureConfig"))
local LureModel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LureModel"))

local C = Grenade.config
local Logic = Grenade.logic

local GrenadeService = {}

local lastThrow: { [Player]: number } = {}
local round = 1
local nextShotId = -1 -- negative ids: never collide with gun shot ids
local folder: Folder? = nil
local LC = Lure.config

type LureHooks = { add: (key: number, position: Vector3) -> (), remove: (key: number) -> () }
local lureHooks: LureHooks? = nil
-- Gap step 24: a grenade that goes off in the thrower's hand hurts them (Main sets PlayerStateService.damage).
local selfDamage: ((player: Player, amount: number) -> ())? = nil
function GrenadeService.setSelfDamage(fn: ((player: Player, amount: number) -> ())?)
	selfDamage = fn
end
local nextLureKey = 0
local activeLures: { [number]: boolean } = {}

function GrenadeService.setLureHooks(hooks: LureHooks?)
	lureHooks = hooks
end

local function finiteVector(v: Vector3): boolean
	return v.X == v.X
		and v.Y == v.Y
		and v.Z == v.Z
		and math.abs(v.X) < 1e6
		and math.abs(v.Y) < 1e6
		and math.abs(v.Z) < 1e6
end

local function blastDef(lure: boolean?): any
	-- a def-like table for DamageService.explode (same fields the rocket uses)
	local base = WeaponConfig.get("sunder_rl")
	local def: any = if base then table.clone(base :: any) else {}
	def.id = if lure then LC.ID else "frag_grenade"
	def.displayName = if lure then LC.DISPLAY_NAME else "Frag"
	def.EXPLOSION_RADIUS = if lure then LC.BLAST_RADIUS else C.RADIUS
	def.EXPLOSION_DAMAGE = Logic.centreDamage(round) * (if lure then LC.BLAST_DAMAGE_MULT else 1)
	def.EXPLOSION_MIN_MULT = C.EDGE_MULT
	return def
end

-- 2026-12-05: the thrown grenade looks like the real model ("M67 Fragmentation Grenade" by Vextin, CC BY), welded to
-- the invisible physics ball; plain ball if the model has not loaded.
-- D-137: does this player throw web grenades (Black Silk)? Set by Main.
local webCheck: ((player: Player) -> boolean)? = nil
function GrenadeService.setWebCheck(fn: ((player: Player) -> boolean)?)
	webCheck = fn
end

local function attachModel(ball: Part, lure: boolean)
	local copy: Model
	if lure then
		copy = LureModel.build(LC.MODEL_HEIGHT)
	else
		local models = ReplicatedStorage:FindFirstChild("SoBWeapons")
		local source = models and models:FindFirstChild(C.MODEL_ID)
		if source == nil or not source:IsA("Model") then
			return
		end
		copy = source:Clone()
	end
	local extent = copy:GetExtentsSize()
	local longest = math.max(extent.X, extent.Y, extent.Z)
	if longest <= 0 then
		copy:Destroy()
		return
	end
	if not lure then
		copy:ScaleTo(copy:GetScale() * C.MODEL_LENGTH / longest)
	end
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

-- D-087: told about every frag blast (Black Silk webs zombies near it).
local detonateHook: ((player: Player, center: Vector3) -> ())? = nil
function GrenadeService.setDetonateHook(fn: ((player: Player, center: Vector3) -> ())?)
	detonateHook = fn
end

local function detonate(player: Player, ball: BasePart, lure: boolean?)
	local center = ball.Position + Vector3.new(0, 0.5, 0)
	ball:Destroy()
	local hook = detonateHook
	if hook and not lure and player.Parent then
		task.spawn(hook, player, center)
	end
	local radius = if lure then LC.BLAST_RADIUS else C.RADIUS
	DamageService.broadcastExplosion(nil, center, center, 0, radius)
	nextShotId -= 1
	DamageService.explode(if player.Parent then player else nil, blastDef(lure), center, nextShotId)
end

-- The doll: wait until it lands, wail (pulsing light, zombies drawn to it) for ACTIVE_TIME, then blow up.
local function runLure(player: Player, ball: Part)
	local thrownAt = os.clock()
	while ball.Parent and not Lure.logic.settled(ball.AssemblyLinearVelocity.Magnitude, os.clock() - thrownAt) do
		task.wait(0.1)
	end
	if ball.Parent == nil then
		return
	end
	ball.Anchored = true
	ball.AssemblyAngularVelocity = Vector3.zero
	-- stand it up
	ball.CFrame = CFrame.new(ball.Position + Vector3.new(0, LC.MODEL_HEIGHT * 0.25, 0))
	nextLureKey += 1
	local key = nextLureKey
	activeLures[key] = true
	if lureHooks then
		lureHooks.add(key, ball.Position)
	end
	local wail = Instance.new("Sound")
	wail.SoundId = SoundConfig.MISC.DOLL_WAIL
	wail.Volume = 1
	wail.PlaybackSpeed = 0.8
	wail.RollOffMaxDistance = 110
	wail.Parent = ball
	wail:Play()
	ball:SetAttribute("Wailing", true) -- clients: pulse / sway (LureFx)
	local light = ball:FindFirstChildOfClass("PointLight")
	local endAt = os.clock() + LC.ACTIVE_TIME
	while ball.Parent and os.clock() < endAt do
		if light then
			light.Brightness = 1.5 + math.sin(os.clock() * 10) * 1.3
			light.Range = 8
		end
		task.wait(0.1)
	end
	activeLures[key] = nil
	if lureHooks then
		lureHooks.remove(key)
	end
	if ball.Parent then
		detonate(player, ball, true)
	end
end

-- Box pickup: refills the player's dolls. False if they already carry the most.
-- D-087 (Black Silk contact blast): uses one frag; false when the player has none.
function GrenadeService.useOne(player: Player): boolean
	local c = player:GetAttribute(C.ATTRIBUTE)
	if type(c) ~= "number" or c < 1 then
		return false
	end
	player:SetAttribute(C.ATTRIBUTE, c - 1)
	return true
end

function GrenadeService.giveLures(player: Player): boolean
	local c = player:GetAttribute(LC.ATTRIBUTE)
	local current = if type(c) == "number" then c else 0
	local after = Lure.logic.afterPickup(current)
	if after <= current then
		return false
	end
	player:SetAttribute(LC.ATTRIBUTE, after)
	return true
end

function GrenadeService.hasMaxLures(player: Player): boolean
	local c = player:GetAttribute(LC.ATTRIBUTE)
	return type(c) == "number" and c >= LC.MAX_COUNT
end

local function onThrow(player: Player, origin: any, direction: any, kind: any, cooked: any)
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
		return
	end
	if kind ~= nil and kind ~= "frag" and kind ~= LC.KIND then
		return
	end
	local lure = kind == LC.KIND
	local attribute = if lure then LC.ATTRIBUTE else C.ATTRIBUTE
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
	local count = player:GetAttribute(attribute)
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
	player:SetAttribute(attribute, count - 1)

	local start, velocity = Logic.launch(origin, direction)
	local ball = Instance.new("Part")
	ball.Name = if lure then "WailingDoll" else "Grenade"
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
	attachModel(ball, lure)
	if not lure and webCheck and webCheck(player) then
		local silk = Instance.new("Highlight") -- D-137: a Black Silk grenade is wrapped in white
		silk.FillColor = Color3.fromRGB(240, 240, 245)
		silk.FillTransparency = 0.15
		silk.OutlineTransparency = 1
		silk.DepthMode = Enum.HighlightDepthMode.Occluded
		silk.Parent = ball
	end
	if lure then
		task.spawn(runLure, player, ball)
		return
	end
	local fuse, inHand = Logic.fuseAfterCook(if type(cooked) == "number" then cooked else 0)
	if inHand then
		-- held too long: it goes off where the thrower stands
		ball.Anchored = true
		local root = character and character:FindFirstChild("HumanoidRootPart")
		ball.CFrame = CFrame.new(if root and root:IsA("BasePart") then root.Position else start)
		detonate(player, ball)
		local hurt = selfDamage
		if hurt and player.Parent then
			hurt(player, C.IN_HAND_DAMAGE)
		end
		return
	end
	task.delay(fuse, function()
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
		if player:GetAttribute(LC.ATTRIBUTE) == nil then
			player:SetAttribute(LC.ATTRIBUTE, 0)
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
		p:SetAttribute(LC.ATTRIBUTE, 0)
	end
	-- dolls still wailing from the last game stop pulling zombies
	for key in activeLures do
		if lureHooks then
			lureHooks.remove(key)
		end
	end
	table.clear(activeLures)
	if folder then
		for _, b in folder:GetChildren() do
			b:Destroy()
		end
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
		local life = p:GetAttribute("LifeState")
		if life == nil or life == "Alive" then -- BO3: downed players get none
			local c = p:GetAttribute(C.ATTRIBUTE)
			p:SetAttribute(C.ATTRIBUTE, Logic.refill(if type(c) == "number" then c else 0))
		end
	end
end

return GrenadeService
