--!strict
-- SoulSealsService (server, D-114): the Soul Seals (SS) mission on Hollowmere. Design: architecture/soul-seals.md;
-- numbers: SoulSealsConfig.
--   SIGILS   five floor sigils (one per seal) in different zones, not the start zone. Dark until AWAKEN_ROUND; then
--            they glow faintly in their aura. A player who comes within FIND_RANGE "finds" one: it shows on the phone
--            (mission "Soul Seals"). Hold E (BREAK_HOLD) to break it.
--   TRIAL    after PULL_DELAY every living player is pulled into the seal's room (SoulRoom). Map spawning pauses and the
--            map's zombies are removed (the round's budget gets them back); the round can't end. WAVES waves of
--            aura zombies, then the warden (a big zombie, NPCService.makeBoss) with a soul pulse every PULSE_EVERY s.
--   ITEM     the warden drops the seal's item on the altar (Sketchfab model, ITEM_ASSETS); hold E to take it; the
--            team goes home RETURN_DELAY s later, map spawning goes on.
--   SUMMON   with all five items the Soul Altar rises at the start spawn; hold E there: every player gets a Soul
--            Companion (a floating ghost with a gun that shoots the nearest zombie in sight; its kills pay no points)
--            and SoulSeals = 1 is saved on every profile (GOAT camo with rank 60, D-113).
-- A game over or a new game resets everything. ReplicatedStorage.SoulSeals: attributes Taken (bitmask), Active (seal
-- number, 0 = none), Wave, WardenId, Summoned; RemoteEvent Event (server -> clients): ("broken", i), ("pulled", i),
-- ("wave", n), ("warden", i), ("pulse", position, radius, warn, i), ("item", i, position), ("taken", i, playerName),
-- ("home"), ("altar", position), ("summon"), ("shot", from, to). Player attribute InSoulRoom = seal number.

local CollectionService = game:GetService("CollectionService")
local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local S = require(Shared:WaitForChild("SoulSealsConfig"))
local PhoneConfig = require(Shared:WaitForChild("PhoneConfig"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local MovementGuard = require(script.Parent:WaitForChild("MovementGuard"))
local SoulRoom = require(script.Parent:WaitForChild("SoulRoom"))

local C = S.config
local L = S.logic

export type Deps = {
	spawnAt: (cframe: CFrame, round: number, prepare: ((handle: any) -> ())?) -> any,
	setPaused: (on: boolean) -> (),
	damagePlayer: (player: Player, amount: number) -> (),
	addStat: (player: Player, stat: string, by: number) -> (),
	currentRound: () -> number,
}

local SoulSealsService = {}
local deps: Deps? = nil
local folder: Folder
local event: RemoteEvent
local enabled = false
local token = 0 -- bumps on every reset: running trials stop
local taken = 0 -- bitmask
local active = 0 -- seal in trial (0 = none)
local round = 0
local sigils: { [number]: Model } = {}
local found: { [number]: boolean } = {}
local room: SoulRoom.Room? = nil
local roomZombies: { [number]: boolean } = {}
local wardenId: number? = nil
local itemModel: Model? = nil
local altar: Model? = nil
local itemCache: { [string]: Model } = {}
type Companion = { model: Model, gun: BasePart?, nextShot: number, bob: number }
local companions: { [Player]: Companion } = {}

local FIND_RANGE = 22 -- studs: walking near a sigil "finds" it (phone)

local function setAttr(name: string, value: any)
	folder:SetAttribute(name, value)
end

local function alive(player: Player): (BasePart?, boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil, false
	end
	local life = player:GetAttribute("LifeState")
	return root, life == nil or life == "Alive"
end

local function teleport(player: Player, cf: CFrame)
	local character = player.Character
	if character == nil then
		return
	end
	MovementGuard.grantTeleport(player, cf)
	character:PivotTo(cf)
end

local function prompt(parent: BasePart, action: string, object: string, hold: number, reach: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = reach or C.PROMPT_REACH
	p.RequiresLineOfSight = false
	p.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	p.Parent = parent
	return p
end

local function near(player: Player, at: Vector3, reach: number): boolean
	local root = alive(player)
	return root ~= nil and (root.Position - at).Magnitude <= reach + 4
end

local function objective(part: BasePart, label: string, priority: number, on: boolean)
	part:SetAttribute(PhoneConfig.LABEL_ATTR, label)
	part:SetAttribute(PhoneConfig.PRIORITY_ATTR, priority)
	part:SetAttribute(PhoneConfig.MISSION_ATTR, "Soul Seals")
	part:SetAttribute(PhoneConfig.ACTIVE_ATTR, on)
	CollectionService:AddTag(part, PhoneConfig.TAG)
end

local function notice(text: string)
	for _, p in Players:GetPlayers() do
		p:SetAttribute("NoticeToast", text .. "|" .. os.clock())
	end
end

------------------------------------------------------------------------------------------------- item models

local function standIn(i: number): Model
	local seal = C.SEALS[i]
	local m = Instance.new("Model")
	local core = Instance.new("Part")
	core.Name = "Core"
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.one * 1.4
	core.Material = Enum.Material.Neon
	core.Color = C.rgb(seal.glow)
	core.Parent = m
	m.PrimaryPart = core
	return m
end

local function itemFor(i: number): Model
	local seal = C.SEALS[i]
	local cached = itemCache[seal.itemKey]
	if cached == nil then
		local id = C.ITEM_ASSETS[seal.itemKey] or 0
		if id > 0 then
			local ok, container = pcall(InsertService.LoadAsset, InsertService, id)
			if ok and container then
				local m = container:FindFirstChildWhichIsA("Model")
				if m then
					for _, d in m:GetDescendants() do
						if d:IsA("LuaSourceContainer") then
							d:Destroy()
						end
					end
					local _, size = m:GetBoundingBox()
					local long = math.max(size.X, size.Y, size.Z)
					if long > 0 then
						m:ScaleTo(m:GetScale() * C.ITEM_SIZE / long)
					end
					cached = m
				end
			else
				warn("[SoulSealsService] item model failed to load: " .. seal.itemKey)
			end
		end
		cached = cached or standIn(i)
		itemCache[seal.itemKey] = cached :: Model
	end
	local copy = (cached :: Model):Clone()
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	return copy
end

------------------------------------------------------------------------------------------------- sigils

local function sigilSpots(): { Vector3 }
	local others = {}
	for _, z in MapMarkers.getZones() do
		local ref = z.ref
		if typeof(ref) == "Instance" and ref:IsA("BasePart") and not z.isStartZone then
			table.insert(others, ref)
		end
	end
	table.sort(others, function(a: BasePart, b: BasePart)
		return a.Name < b.Name -- the same spots every game (a mission players learn)
	end)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local map = Workspace:FindFirstChild("Map")
	params.FilterDescendantsInstances = if map then { map } else {}
	local spots: { Vector3 } = {}
	for k, zone in others do
		if #spots >= #C.SEALS then
			break
		end
		-- a floor point off the zone's centre (a corner of the room, not the doorway)
		local off = Vector3.new(zone.Size.X * 0.3 * (if k % 2 == 0 then 1 else -1), 0, zone.Size.Z * 0.3)
		for _, try in { off, -off, Vector3.zero } do
			local from = zone.Position + try + Vector3.new(0, zone.Size.Y / 2, 0)
			local hit = Workspace:Raycast(from, Vector3.new(0, -zone.Size.Y - 20, 0), params)
			if hit then
				table.insert(spots, hit.Position)
				break
			end
		end
	end
	return spots
end

local function setSigilGlow(i: number, level: number)
	local m = sigils[i]
	if m == nil then
		return
	end
	local glow = m:FindFirstChild("Glow")
	if glow and glow:IsA("BasePart") then
		glow.Transparency = 1 - 0.85 * level
		local l = glow:FindFirstChildOfClass("PointLight")
		if l then
			l.Brightness = 2.5 * level
		end
	end
	local pp = m:FindFirstChild("Base")
	local pr = pp and pp:FindFirstChildOfClass("ProximityPrompt")
	if pr then
		pr.Enabled = level >= 0.5 and active == 0 and not L.has(taken, i)
	end
end

local startTrial: (player: Player, i: number) -> ()

local function buildSigil(i: number, at: Vector3)
	local seal = C.SEALS[i]
	local m = Instance.new("Model")
	m.Name = "SoulSigil_" .. seal.id
	local base = Instance.new("Part")
	base.Name = "Base"
	base.Shape = Enum.PartType.Cylinder
	base.Size = Vector3.new(0.12, 5, 5)
	base.CFrame = CFrame.new(at + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90))
	base.Material = Enum.Material.Slate
	base.Color = C.rgb(seal.aura)
	base.Anchored = true
	base.CanCollide = false
	base.CanTouch = false
	base.Parent = m
	local glow = Instance.new("Part")
	glow.Name = "Glow"
	glow.Shape = Enum.PartType.Cylinder
	glow.Size = Vector3.new(0.14, 3.2, 3.2)
	glow.CFrame = base.CFrame
	glow.Material = Enum.Material.Neon
	glow.Color = C.rgb(seal.glow)
	glow.Transparency = 1
	glow.Anchored = true
	glow.CanCollide = false
	glow.CanQuery = false
	glow.CanTouch = false
	glow.Parent = m
	local l = Instance.new("PointLight")
	l.Color = C.rgb(seal.glow)
	l.Range = 12
	l.Brightness = 0
	l.Parent = glow
	m:SetAttribute("SealIndex", i)
	m.Parent = Workspace
	sigils[i] = m
	objective(base, seal.name, 30 + i, false)
	local pr = prompt(base, "Break the seal", seal.name, C.BREAK_HOLD)
	pr.Enabled = false
	pr.Triggered:Connect(function(player: Player)
		if near(player, base.Position, C.PROMPT_REACH) and active == 0 and not L.has(taken, i) then
			startTrial(player, i)
		end
	end)
end

------------------------------------------------------------------------------------------------- trial

local function inRoom(): { Player }
	local out = {}
	for _, p in Players:GetPlayers() do
		if p:GetAttribute(C.ROOM_ATTRIBUTE) ~= nil then
			table.insert(out, p)
		end
	end
	return out
end

local function sendHome()
	local spawns = MapMarkers.getPlayerSpawns()
	local k = 0
	for _, p in Players:GetPlayers() do
		if p:GetAttribute(C.ROOM_ATTRIBUTE) ~= nil then
			p:SetAttribute(C.ROOM_ATTRIBUTE, nil)
			k += 1
			local sp = spawns[((k - 1) % math.max(#spawns, 1)) + 1]
			local ref = sp and sp.ref
			if typeof(ref) == "Instance" and ref:IsA("BasePart") then
				teleport(p, ref.CFrame + Vector3.new(0, 3, 0))
			end
		end
	end
	event:FireAllClients("home")
end

local function endTrial()
	local d = deps
	for id in roomZombies do
		if NPCService.isAlive(id) then
			NPCService.despawn(id)
		end
	end
	table.clear(roomZombies)
	wardenId = nil
	setAttr("WardenId", 0)
	if itemModel then
		itemModel:Destroy()
		itemModel = nil
	end
	sendHome()
	if room then
		room.model:Destroy()
		room = nil
	end
	active = 0
	setAttr("Active", 0)
	setAttr("Wave", 0)
	if d then
		d.setPaused(false)
	end
	for i in sigils do
		setSigilGlow(i, if L.has(taken, i) then 0 else 1)
	end
end

local function roomAlive(): number
	local n = 0
	for id in roomZombies do
		if NPCService.isAlive(id) then
			n += 1
		else
			roomZombies[id] = nil
		end
	end
	return n
end

local function spawnRoomZombie(i: number, cf: CFrame): any
	local d = deps
	if d == nil then
		return nil
	end
	local handle = d.spawnAt(cf, math.max(1, d.currentRound()), function(h: any)
		h.model:SetAttribute("SoulAura", i)
	end)
	if handle then
		roomZombies[handle.id] = true
	end
	return handle
end

local function waitUntil(my: number, cond: () -> boolean, limit: number): boolean
	local t0 = os.clock()
	while my == token and not cond() do
		if os.clock() - t0 > limit then
			return false
		end
		task.wait(0.25)
	end
	return my == token
end

local function placeItem(i: number, my: number)
	local r = room
	if r == nil then
		return
	end
	local m = itemFor(i)
	m.Name = "SoulItem"
	m:PivotTo(CFrame.new(r.altar + Vector3.new(0, C.ITEM_SIZE / 2 + 0.6, 0)))
	m.Parent = r.model
	itemModel = m
	local holder = Instance.new("Part")
	holder.Name = "ItemPrompt"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one * 2
	holder.Position = r.altar + Vector3.new(0, 1.5, 0)
	holder.Parent = m
	local seal = C.SEALS[i]
	event:FireAllClients("item", i, holder.Position)
	local reach = C.PROMPT_REACH + 6 -- reachable from the foot of the altar steps
	local pr = prompt(holder, "Take", seal.item, C.TAKE_HOLD, reach)
	local done = false
	pr.Triggered:Connect(function(player: Player)
		if done or my ~= token or not near(player, holder.Position, reach) then
			return
		end
		done = true
		taken = L.add(taken, i)
		setAttr("Taken", taken)
		event:FireAllClients("taken", i, player.DisplayName)
		notice(string.format("%s took the %s (%d/%d)", player.DisplayName, seal.item, L.count(taken), #C.SEALS))
		m:Destroy()
		itemModel = nil
		task.delay(C.RETURN_DELAY, function()
			if my == token then
				endTrial()
				if L.complete(taken) then
					SoulSealsService.raiseAltar()
				end
			end
		end)
	end)
end

local function pulseLoop(i: number, my: number)
	local d = deps
	while my == token and wardenId ~= nil and NPCService.isAlive(wardenId :: number) do
		task.wait(C.PULSE_EVERY)
		local id = wardenId
		local handle = id and NPCService.getHandle(id)
		if my ~= token or handle == nil or d == nil then
			return
		end
		local at = handle.root.Position
		event:FireAllClients("pulse", at, C.PULSE_RADIUS, C.PULSE_WARN, i)
		task.wait(C.PULSE_WARN)
		if my ~= token then
			return
		end
		for _, p in inRoom() do
			local root, ok = alive(p)
			if root and ok then
				local flat = Vector3.new(root.Position.X - at.X, 0, root.Position.Z - at.Z)
				if flat.Magnitude <= C.PULSE_RADIUS then
					d.damagePlayer(p, C.PULSE_DAMAGE)
				end
			end
		end
	end
end

startTrial = function(player: Player, i: number)
	local d = deps
	if d == nil or active ~= 0 then
		return
	end
	token += 1
	local my = token
	active = i
	setAttr("Active", i)
	local seal = C.SEALS[i]
	for k in sigils do
		setSigilGlow(k, if L.has(taken, k) then 0 else 1)
	end
	event:FireAllClients("broken", i)
	notice(string.format("%s broke the %s...", player.DisplayName, seal.name))
	task.spawn(function()
		task.wait(C.PULL_DELAY)
		if my ~= token then
			return
		end
		-- the pull: build the room, take the map's zombies away (the budget gets them back), pause spawning
		local r = SoulRoom.build(i)
		room = r
		d.setPaused(true)
		for _, h in NPCService.getAlive() do
			if not roomZombies[h.id] then
				NPCService.despawn(h.id)
			end
		end
		local k = 0
		for _, p in Players:GetPlayers() do
			local root, ok = alive(p)
			if root and ok then
				k += 1
				p:SetAttribute(C.ROOM_ATTRIBUTE, i)
				teleport(p, r.playerSpots[((k - 1) % #r.playerSpots) + 1])
			end
		end
		event:FireAllClients("pulled", i)
		task.spawn(function()
			while my == token and active == i do
				task.wait(1)
				local up = false
				for _, p in inRoom() do
					local _, ok = alive(p)
					up = up or ok
				end
				if my == token and active == i and not up then
					notice("The " .. seal.name .. " holds... try again later")
					token += 1
					endTrial()
					return
				end
			end
		end)
		local players = math.max(1, k)
		local broken = L.count(taken)
		-- waves
		for wave = 1, C.WAVES do
			if not waitUntil(my, function()
				return true
			end, 1) then
				return
			end
			setAttr("Wave", wave)
			event:FireAllClients("wave", wave)
			task.wait(C.WAVE_GAP)
			local count = L.waveSize(wave, players, broken)
			for n = 1, count do
				if my ~= token then
					return
				end
				-- respect the AI cap: wait for room before each spawn
				waitUntil(my, function()
					return roomAlive() < 20
				end, 60)
				spawnRoomZombie(i, r.zombieSpots[((n - 1) % #r.zombieSpots) + 1])
				task.wait(C.WAVE_SPAWN_GAP)
			end
			if not waitUntil(my, function()
				return roomAlive() == 0
			end, 600) then
				if my == token then
					endTrial() -- stuck: send everyone home, the seal stays unbroken
				end
				return
			end
		end
		-- the warden
		setAttr("Wave", C.WAVES + 1)
		local handle = spawnRoomZombie(i, CFrame.new(r.center + Vector3.new(0, 4, -20)))
		if handle == nil then
			endTrial()
			return
		end
		local health = L.wardenHealth(handle.maxHealth, players)
		NPCService.makeBoss(handle.id, health, C.WARDEN_SCALE, {
			BossName = seal.warden,
			DamageMult = C.WARDEN_DAMAGE_MULT,
			ReachBonus = 1,
		})
		wardenId = handle.id
		setAttr("WardenId", handle.id)
		setAttr("WardenName", seal.warden)
		event:FireAllClients("warden", i)
		print(string.format("[SoulSealsService] %s: %d health (%d players)", seal.warden, health, players))
		task.spawn(pulseLoop, i, my)
	end)
end

local function onDied(id: number)
	if id == wardenId and active ~= 0 then
		local i = active
		wardenId = nil
		setAttr("WardenId", 0)
		-- the rest of the room's zombies crumble
		for zid in roomZombies do
			if zid ~= id and NPCService.isAlive(zid) then
				local hp = NPCService.getHealth(zid)
				NPCService.damage(zid, (hp or 1e6) + 1, "SoulSeal")
			end
		end
		placeItem(i, token)
	end
	roomZombies[id] = nil
end

------------------------------------------------------------------------------------------------- altar + companion

local function makeCompanion(player: Player): Companion
	local m = Instance.new("Model")
	m.Name = "SoulCompanion_" .. player.UserId
	local function piece(name: string, shape: Enum.PartType, size: Vector3, color: Color3, mat: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Size = size
		p.Color = color
		p.Material = mat
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = m
		return p
	end
	local head = piece("Head", Enum.PartType.Ball, Vector3.one * 1.1, Color3.fromRGB(220, 230, 255), Enum.Material.Neon)
	local body = piece(
		"Body",
		Enum.PartType.Ball,
		Vector3.new(1.4, 1.9, 1.4),
		Color3.fromRGB(150, 110, 255),
		Enum.Material.ForceField
	)
	body:SetAttribute("Offset", CFrame.new(0, -1.3, 0))
	local tail = piece(
		"Tail",
		Enum.PartType.Ball,
		Vector3.new(0.8, 1.4, 0.8),
		Color3.fromRGB(120, 80, 220),
		Enum.Material.ForceField
	)
	tail:SetAttribute("Offset", CFrame.new(0, -2.6, 0.2))
	for _, eyeX in { -0.22, 0.22 } do
		local eye =
			piece("Eye", Enum.PartType.Ball, Vector3.one * 0.22, Color3.fromRGB(255, 210, 90), Enum.Material.Neon)
		eye:SetAttribute("Offset", CFrame.new(eyeX, 0.08, -0.48))
	end
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(180, 150, 255)
	l.Range = 14
	l.Brightness = 1.5
	l.Parent = head
	local wisp = Instance.new("ParticleEmitter")
	wisp.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	wisp.Rate = 14
	wisp.Lifetime = NumberRange.new(0.6, 1.2)
	wisp.Speed = NumberRange.new(0.2, 0.8)
	wisp.LightEmission = 1
	wisp.Size = NumberSequence.new(0.25, 0)
	wisp.Color = ColorSequence.new(Color3.fromRGB(200, 180, 255), Color3.fromRGB(255, 210, 90))
	wisp.Parent = tail
	-- its gun: a small copy of the Lumen Lance's model
	local gunPart: BasePart? = nil
	local ok, gun = pcall(WeaponModels.build, "lumen_lance")
	if ok and typeof(gun) == "Instance" and gun:IsA("Model") then
		local g = gun :: Model
		g:ScaleTo(g:GetScale() * 0.6)
		for _, d in g:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		g.Name = "Gun"
		g.Parent = m
		gunPart = g.PrimaryPart or g:FindFirstChildWhichIsA("BasePart", true)
	end
	m.PrimaryPart = head
	m.Parent = Workspace
	return { model = m, gun = gunPart, nextShot = 0, bob = math.random() * 6 }
end

local function companionTarget(from: Vector3): (any?, Vector3?)
	local best, bestD, bestPos = nil, C.COMPANION_RANGE, nil
	for _, h in NPCService.getAlive() do
		local pos = h.root.Position
		local dd = (pos - from).Magnitude
		if dd < bestD then
			best, bestD, bestPos = h, dd, pos
		end
	end
	if best == nil or bestPos == nil then
		return nil, nil
	end
	-- line of sight: nothing of the map in between
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	for _, c in companions do
		table.insert(ignore, c.model)
	end
	local z = Workspace:FindFirstChild("Zombies")
	if z then
		table.insert(ignore, z)
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(from, bestPos - from, params)
	if hit then
		return nil, nil
	end
	return best, bestPos
end

local function stepCompanions(dt: number)
	local now = os.clock()
	for player, c in companions do
		if player.Parent == nil then
			c.model:Destroy()
			companions[player] = nil
			continue
		end
		local root = alive(player)
		if root == nil then
			c.model:PivotTo(CFrame.new(0, -5000, 0))
			continue
		end
		c.bob += dt
		local base = root.CFrame * CFrame.new(2.6, 2.4 + math.sin(c.bob * 2) * 0.35, 1.2)
		local from = base.Position
		local target, pos = nil, nil
		if now >= c.nextShot then
			target, pos = companionTarget(from)
		end
		local facing = if pos then CFrame.lookAt(from, pos) else CFrame.new(from) * root.CFrame.Rotation
		for _, p in c.model:GetChildren() do
			if p:IsA("BasePart") then
				local off = p:GetAttribute("Offset")
				p.CFrame = facing * (if typeof(off) == "CFrame" then off else CFrame.new())
			end
		end
		local gun = c.model:FindFirstChild("Gun")
		if gun and gun:IsA("Model") then
			gun:PivotTo(facing * CFrame.new(0.9, -0.9, -0.6))
		end
		if target and pos then
			c.nextShot = now + C.COMPANION_FIRE
			local muzzle = if gun and gun:IsA("Model") then gun:GetPivot().Position else from
			NPCService.damage(target.id, L.companionDamage(target.maxHealth), "SoulCompanion")
			event:FireAllClients("shot", muzzle, pos)
		end
	end
end

function SoulSealsService.raiseAltar()
	if altar then
		return
	end
	local spawns = MapMarkers.getPlayerSpawns()
	local ref = spawns[1] and spawns[1].ref
	if typeof(ref) ~= "Instance" or not ref:IsA("BasePart") then
		return
	end
	local at = ref.Position + ref.CFrame.LookVector * 8
	local m = Instance.new("Model")
	m.Name = "SoulAltar"
	local stone = Instance.new("Part")
	stone.Name = "Stone"
	stone.Anchored = true
	stone.Size = Vector3.new(4, 3, 4)
	stone.Position = at + Vector3.new(0, 1.5, 0)
	stone.Material = Enum.Material.Marble
	stone.Color = Color3.fromRGB(40, 30, 55)
	stone.Parent = m
	for i, seal in C.SEALS do
		local a = (i - 1) / #C.SEALS * math.pi * 2
		local orb = Instance.new("Part")
		orb.Name = "Orb"
		orb.Shape = Enum.PartType.Ball
		orb.Anchored = true
		orb.CanCollide = false
		orb.CanQuery = false
		orb.Size = Vector3.one * 0.8
		orb.Material = Enum.Material.Neon
		orb.Color = C.rgb(seal.glow)
		orb.Position = at + Vector3.new(math.cos(a) * 2.6, 4.2, math.sin(a) * 2.6)
		orb.Parent = m
	end
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(190, 150, 255)
	l.Range = 20
	l.Brightness = 3
	l.Parent = stone
	m.Parent = Workspace
	altar = m
	objective(stone, "Soul Altar", 30, true)
	event:FireAllClients("altar", stone.Position)
	notice("All five Soul Seals broken - the Soul Altar has risen at the start")
	local pr = prompt(stone, "Summon the soul", "Soul Altar", C.SUMMON_HOLD)
	pr.Triggered:Connect(function(player: Player)
		if folder:GetAttribute("Summoned") == true or not near(player, stone.Position, C.PROMPT_REACH) then
			return
		end
		SoulSealsService.summon()
		pr.Enabled = false
		stone:SetAttribute(PhoneConfig.ACTIVE_ATTR, false)
	end)
end

-- Every player gets a companion and the profile flag (also used by the owner panel to test).
function SoulSealsService.summon()
	local d = deps
	setAttr("Summoned", true)
	event:FireAllClients("summon")
	notice("The Soul answers: a companion fights at your side")
	local n = 0
	for _, p in Players:GetPlayers() do
		if d then
			d.addStat(p, "SoulSeals", 1)
		end
		n += 1
		if n <= C.COMPANION_MAX and companions[p] == nil then
			companions[p] = makeCompanion(p)
			p:SetAttribute(C.COMPANION_ATTRIBUTE, true)
		end
	end
end

------------------------------------------------------------------------------------------------- lifecycle

function SoulSealsService.reset()
	token += 1
	if active ~= 0 then
		endTrial()
	end
	active = 0
	taken = 0
	setAttr("Taken", 0)
	setAttr("Active", 0)
	setAttr("Wave", 0)
	setAttr("Summoned", false)
	for p, c in companions do
		c.model:Destroy()
		p:SetAttribute(C.COMPANION_ATTRIBUTE, nil)
	end
	table.clear(companions)
	if altar then
		altar:Destroy()
		altar = nil
	end
	for i in sigils do
		setSigilGlow(i, 0)
	end
end

local function mapName(): string
	local id = ReplicatedStorage:GetAttribute("CurrentMap")
	return (type(id) == "string" and C.MAPS[id]) or "the ground"
end

function SoulSealsService.onRound(r: number)
	round = r
	if not enabled then
		return
	end
	if r >= C.AWAKEN_ROUND then
		for i in sigils do
			if not L.has(taken, i) and active == 0 then
				setSigilGlow(i, 1)
			end
		end
		if r == C.AWAKEN_ROUND then
			notice(string.format("Something stirs beneath %s... five seals are waking", mapName()))
		end
	end
end

-- Owner tests (OwnerService "soulseal" / "soulaltar"): start the next untaken seal's trial now; take all five items.
function SoulSealsService.devTrial(player: Player)
	if not enabled or active ~= 0 or round < 1 then
		return
	end
	for i in sigils do
		if not L.has(taken, i) then
			startTrial(player, i)
			return
		end
	end
end

function SoulSealsService.devAltar()
	if not enabled then
		return
	end
	for i = 1, #C.SEALS do
		taken = L.add(taken, i)
	end
	setAttr("Taken", taken)
	SoulSealsService.raiseAltar()
end

-- Hold for RoundService: a round can't end during a trial.
function SoulSealsService.holding(): boolean
	return active ~= 0
end

function SoulSealsService.setDeps(d: Deps)
	deps = d
end

function SoulSealsService.init()
	local f = Instance.new("Folder")
	f.Name = C.FOLDER
	f.Parent = ReplicatedStorage
	folder = f
	local e = Instance.new("RemoteEvent")
	e.Name = "Event"
	e.Parent = f
	event = e
	f:SetAttribute("Taken", 0)
	f:SetAttribute("Active", 0)
	f:SetAttribute("Wave", 0)
	f:SetAttribute("WardenId", 0)
	f:SetAttribute("Summoned", false)
end

function SoulSealsService.start()
	local mapId = ReplicatedStorage:GetAttribute("CurrentMap")
	enabled = type(mapId) == "string" and C.MAPS[mapId] ~= nil
	local spots = if enabled then sigilSpots() else {}
	if enabled and #spots < #C.SEALS then
		warn("[SoulSealsService] not enough rooms for five seals")
		enabled = false
	end
	folder:SetAttribute("Enabled", enabled)
	if not enabled then
		return
	end
	for i, at in spots do
		buildSigil(i, at)
	end
	print(string.format("[SoulSealsService] %d soul seal(s) placed", #sigils))
	NPCService.Died.connect(function(id: number)
		onDied(id)
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		if next(companions) then
			stepCompanions(dt)
		end
		-- finding: a player near an awake sigil puts it on the phone
		if round >= C.AWAKEN_ROUND then
			for i, m in sigils do
				if not found[i] and not L.has(taken, i) then
					local base = m:FindFirstChild("Base")
					if base and base:IsA("BasePart") then
						for _, p in Players:GetPlayers() do
							local root = alive(p)
							if root and (root.Position - base.Position).Magnitude <= FIND_RANGE then
								found[i] = true
								base:SetAttribute(PhoneConfig.ACTIVE_ATTR, true)
								notice("You found the " .. C.SEALS[i].name)
								break
							end
						end
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		local c = companions[p]
		if c then
			c.model:Destroy()
			companions[p] = nil
		end
	end)
end

return SoulSealsService
