--!strict
-- VariantService (server, D-044): special zombie types (ZombieVariantConfig / ZombieVariantLogic).
--   * decorate(handle): SpawnService calls it for every regular horde spawn (hook set by Main) BEFORE the AI registers
--     the zombie, so ForceSprint / SpeedMult / DamageMult are read on registration. The boss (spawnSpecial) is never
--     decorated.
--   * A kill of a special zombie pays its bonusPoints to the killer on top of the normal kill points.
--   * Bloater: BURST_FUSE s after death it bursts: player damage through the damage hook (PlayerStateService.damage,
--     so a burst can down you), zombie damage without points, and the rocket blast effect for everyone.
--   * Spitter (D-095): every 0.25 s each living spitter looks for the nearest standing player in SPIT_MIN..SPIT_MAX
--     with a clear line; off cooldown it rears up (attack pose), then lobs a glob at where the player is heading.
--     ReplicatedStorage.VariantFx ("spit", from, to, flight) lets clients draw the arc. On landing: SPLASH_DAMAGE to
--     players within SPLASH_RADIUS and an acid puddle (server part) that burns PUDDLE_DAMAGE per PUDDLE_TICK.
--   * D-127 Grave Robber (Hollowmere): onMeleeHit (ZombieAIService.MeleeHit, wired in Main) takes Blood from the player
--     (EconomyService.trySpend) into the robber's Loot attribute; a gold glow shows it carries loot; its killer gets
--     Loot x STEAL_RETURN. Hot One (Zone-7): every RAD_TICK s it hurts standing players within RAD_RADIUS.
-- Model attribute Variant = id (presentation: the client can colour / label it; the Highlight is added server-side).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ZombieVariantConfig = require(Shared:WaitForChild("ZombieVariantConfig"))
local ZombieVariantLogic = require(Shared:WaitForChild("ZombieVariantLogic"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))

local VariantService = {}
local initialised = false
local started = false
local rng = Random.new()
local damagePlayer: ((player: Player, amount: number) -> ())? = nil
local fxRemote: RemoteEvent
local C = ZombieVariantConfig
-- D-095 spitter state: last glob time per zombie id, live puddles
local lastSpit: { [number]: number } = {}
type Puddle = { part: BasePart, center: Vector3, ends: number, nextTick: number }
local puddles: { Puddle } = {}

-- Burst "weapon" for DamageService.explode (only the explosion fields are read).
local BURST_DEF = table.freeze({
	id = "bloater_burst",
	EXPLOSION_RADIUS = ZombieVariantConfig.BURST_RADIUS,
	EXPLOSION_DAMAGE = ZombieVariantConfig.BURST_ZOMBIE_DAMAGE,
	EXPLOSION_MIN_MULT = ZombieVariantConfig.BURST_MIN_MULT,
})

function VariantService.setDamageHook(fn: ((player: Player, amount: number) -> ())?)
	damagePlayer = fn
end

function VariantService.decorate(handle: NPCService.ZombieHandle)
	local map = ReplicatedStorage:GetAttribute("CurrentMap")
	local id = ZombieVariantLogic.pick(
		handle.round,
		ZombieVariantConfig,
		rng:NextNumber(),
		rng:NextNumber(),
		if type(map) == "string" then map else nil
	)
	if id == nil then
		return
	end
	local def = ZombieVariantConfig.VARIANTS[id]
	NPCService.applyVariant(
		handle.id,
		id,
		def.healthMult,
		def.scale,
		Color3.fromRGB(def.color[1], def.color[2], def.color[3]),
		{
			SpeedMult = def.speedMult,
			DamageMult = def.damageMult,
			ForceSprint = def.forceSprint,
		}
	)
	if id == "hotone" and handle.root then
		-- D-127: a green glow and drifting motes show the radiation reach
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(120, 255, 70)
		glow.Range = C.RAD_RADIUS * 1.6
		glow.Brightness = 1.6
		glow.Parent = handle.root
		local motes = Instance.new("ParticleEmitter")
		motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		motes.Color = ColorSequence.new(Color3.fromRGB(140, 255, 90))
		motes.LightEmission = 1
		motes.Rate = 14
		motes.Lifetime = NumberRange.new(0.8, 1.4)
		motes.Speed = NumberRange.new(1, 3)
		motes.SpreadAngle = Vector2.new(180, 180)
		motes.Size = NumberSequence.new(0.3, 0)
		motes.Parent = handle.root
	end
end

local function burst(position: Vector3)
	DamageService.broadcastExplosion(nil, position, position, 0, ZombieVariantConfig.BURST_RADIUS)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and player:GetAttribute("LifeState") ~= "Dead" then
			local dmg = ZombieVariantLogic.burstDamage((root.Position - position).Magnitude, ZombieVariantConfig)
			if dmg > 0 then
				local hook = damagePlayer
				if hook then
					hook(player, dmg)
				else
					local humanoid = character and character:FindFirstChildOfClass("Humanoid")
					if humanoid then
						humanoid:TakeDamage(dmg)
					end
				end
			end
		end
	end
	DamageService.explode(nil, BURST_DEF, position, 0)
end

local function hurt(player: Player, amount: number)
	local hook = damagePlayer
	if hook then
		hook(player, amount)
	else
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:TakeDamage(amount)
		end
	end
end

local function standingRoot(player: Player): BasePart?
	local life = player:GetAttribute("LifeState")
	if life ~= nil and life ~= "Alive" then
		return nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	return root
end

local function floorBelow(at: Vector3, ignore: { Instance }): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(at + Vector3.new(0, 3, 0), Vector3.new(0, -40, 0), params)
	return if hit then hit.Position else at - Vector3.new(0, 3, 0)
end

local function makePuddle(center: Vector3)
	local p = Instance.new("Part")
	p.Name = "AcidPuddle"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.12, C.PUDDLE_RADIUS * 2, C.PUDDLE_RADIUS * 2)
	p.CFrame = CFrame.new(center + Vector3.new(0, 0.07, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(150, 230, 60)
	p.Transparency = 0.35
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	local fumes = Instance.new("ParticleEmitter")
	fumes.Color = ColorSequence.new(Color3.fromRGB(170, 240, 80))
	fumes.Size = NumberSequence.new(0.6, 1.6)
	fumes.Transparency = NumberSequence.new(0.4, 1)
	fumes.Lifetime = NumberRange.new(0.8, 1.4)
	fumes.Rate = 14
	fumes.Speed = NumberRange.new(1, 3)
	fumes.EmissionDirection = Enum.NormalId.Right
	fumes.Parent = p
	p.Parent = Workspace
	local now = os.clock()
	table.insert(puddles, { part = p, center = center, ends = now + C.PUDDLE_TIME, nextTick = now })
end

local function spit(handle: NPCService.ZombieHandle, root: BasePart)
	lastSpit[handle.id] = os.clock()
	NPCService.playAttack(handle.id)
	task.delay(C.SPIT_WINDUP, function()
		if not NPCService.isAlive(handle.id) then
			return
		end
		local from = handle.root.Position + Vector3.new(0, 1.5, 0)
		local dist = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(from.X, 0, from.Z)).Magnitude
		local flight = ZombieVariantLogic.spitFlight(dist, C)
		local v = root.AssemblyLinearVelocity
		local aim = root.Position + Vector3.new(v.X, 0, v.Z) * flight * C.SPIT_LEAD
		local ignore: { Instance } = { handle.model }
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(ignore, p.Character)
			end
		end
		local to = floorBelow(aim, ignore)
		fxRemote:FireAllClients("spit", from, to, flight)
		task.delay(flight, function()
			for _, p in Players:GetPlayers() do
				local r = standingRoot(p)
				if r and (r.Position - to).Magnitude <= C.SPLASH_RADIUS + 2.5 then
					hurt(p, C.SPLASH_DAMAGE)
				end
			end
			makePuddle(to)
		end)
	end)
end

local function hasSight(from: Vector3, to: Vector3, zombie: Model, character: Model): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	-- the glob is lobbed: other zombies don't block the line, walls and windows do
	local zombies = Workspace:FindFirstChild("Zombies")
	params.FilterDescendantsInstances = if zombies then { zombie, zombies } else { zombie }
	params.CollisionGroup = "Default"
	local hit = Workspace:Raycast(from, to - from, params)
	return hit == nil or hit.Instance:IsDescendantOf(character)
end

local function spitterStep()
	local now = os.clock()
	for _, handle in NPCService.getAlive() do
		if handle.model:GetAttribute("Variant") == "spitter" then
			if lastSpit[handle.id] == nil then
				lastSpit[handle.id] = now - C.SPIT_COOLDOWN + rng:NextNumber(1, C.SPIT_COOLDOWN)
			end
			local from = handle.root.Position + Vector3.new(0, 1.5, 0)
			local best, bestRoot, bestD = nil, nil, math.huge
			for _, p in Players:GetPlayers() do
				local r = standingRoot(p)
				if r then
					local d = (r.Position - from).Magnitude
					if d < bestD then
						best, bestRoot, bestD = p, r, d
					end
				end
			end
			if best and bestRoot then
				local since = now - lastSpit[handle.id]
				if since >= C.SPIT_COOLDOWN and bestD >= C.SPIT_MIN and bestD <= C.SPIT_MAX then
					local sight = hasSight(from, bestRoot.Position, handle.model, bestRoot.Parent :: Model)
					if ZombieVariantLogic.canSpit(bestD, sight, since, C) then
						spit(handle, bestRoot)
					end
				end
			end
		end
	end
end

local function puddleStep()
	local now = os.clock()
	for i = #puddles, 1, -1 do
		local pd = puddles[i]
		if now >= pd.ends then
			pd.part:Destroy()
			table.remove(puddles, i)
		elseif now >= pd.nextTick then
			pd.nextTick = now + C.PUDDLE_TICK
			for _, p in Players:GetPlayers() do
				local r = standingRoot(p)
				if r then
					local off = r.Position - pd.center
					if Vector3.new(off.X, 0, off.Z).Magnitude <= C.PUDDLE_RADIUS and math.abs(off.Y) < 6 then
						hurt(p, C.PUDDLE_DAMAGE)
					end
				end
			end
		end
	end
end

-- D-127 Grave Robber: a hit takes Blood into the robber's loot (gold glow while it carries any).
function VariantService.onMeleeHit(zombieId: number, player: Player, _damage: number)
	local handle = NPCService.getHandle(zombieId)
	if handle == nil or handle.model:GetAttribute("Variant") ~= "graverobber" then
		return
	end
	local take = ZombieVariantLogic.steal(EconomyService.getPoints(player), ZombieVariantConfig)
	if take <= 0 or not EconomyService.trySpend(player, take, "stolen") then
		return
	end
	local loot = ((handle.model:GetAttribute("Loot") :: number?) or 0) + take
	handle.model:SetAttribute("Loot", loot)
	player:SetAttribute("NoticeToast", string.format("A GRAVE ROBBER TOOK %d BLOOD. KILL IT!|%s", take, os.clock()))
	local root = handle.root
	if root and root:FindFirstChild("SoB_Loot") == nil then
		local glow = Instance.new("PointLight")
		glow.Name = "SoB_Loot"
		glow.Color = Color3.fromRGB(255, 200, 70)
		glow.Range = 10
		glow.Brightness = 2
		glow.Parent = root
		local sparkle = Instance.new("Sparkles")
		sparkle.Name = "SoB_LootSparkle"
		sparkle.SparkleColor = Color3.fromRGB(255, 210, 90)
		sparkle.Parent = root
	end
end

-- D-127 Hot One: radiation around each living one
local lastRad = 0
local function radiationStep()
	local now = os.clock()
	if now - lastRad < C.RAD_TICK then
		return
	end
	lastRad = now
	local hot: { Vector3 } = {}
	for _, h in NPCService.getAlive() do
		if h.model:GetAttribute("Variant") == "hotone" then
			table.insert(hot, h.root.Position)
		end
	end
	if #hot == 0 then
		return
	end
	for _, p in Players:GetPlayers() do
		local r = standingRoot(p)
		if r then
			for _, at in hot do
				if (r.Position - at).Magnitude <= C.RAD_RADIUS then
					hurt(p, C.RAD_DAMAGE)
					p:SetAttribute("HitFrom", at)
					break
				end
			end
		end
	end
end

-- New game: clear the puddles.
function VariantService.resetGame()
	for _, pd in puddles do
		pd.part:Destroy()
	end
	table.clear(puddles)
	table.clear(lastSpit)
end

function VariantService.init()
	initialised = true
	local old = ReplicatedStorage:FindFirstChild("VariantFx")
	if old then
		old:Destroy()
	end
	local r = Instance.new("RemoteEvent")
	r.Name = "VariantFx"
	r.Parent = ReplicatedStorage
	fxRemote = r
end

function VariantService.start()
	assert(initialised, "[VariantService] start() called before init()")
	if started then
		return
	end
	started = true
	DamageService.ZombieDamaged.connect(function(info: any)
		if not info.killed then
			return
		end
		local handle = NPCService.getHandle(info.zombieId)
		local variant = handle and handle.model:GetAttribute("Variant")
		local def = if type(variant) == "string" then ZombieVariantConfig.VARIANTS[variant] else nil
		if def and def.bonusPoints > 0 and typeof(info.attacker) == "Instance" then
			EconomyService.award(info.attacker, def.bonusPoints, "variant:" .. def.id)
		end
		-- D-127: the Grave Robber's loot goes to its killer, with interest
		local loot = handle and handle.model:GetAttribute("Loot")
		if type(loot) == "number" and loot > 0 and typeof(info.attacker) == "Instance" then
			handle.model:SetAttribute("Loot", 0)
			local back = math.floor(loot * C.STEAL_RETURN)
			EconomyService.award(info.attacker, back, "loot")
			info.attacker:SetAttribute("NoticeToast", string.format("LOOT RECOVERED: +%d BLOOD|%s", back, os.clock()))
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		spitterStep()
		puddleStep()
		radiationStep()
	end)
	NPCService.Despawned.connect(function(id: number)
		lastSpit[id] = nil
	end)
	NPCService.Died.connect(function(id: number, _source: any, position: Vector3)
		local handle = NPCService.getHandle(id)
		if handle and handle.model:GetAttribute("Variant") == "bloater" and typeof(position) == "Vector3" then
			task.delay(ZombieVariantConfig.BURST_FUSE, burst, position)
		end
	end)
end

return VariantService
