--!strict
-- MapExtrasService (server, D-137): the Grave Gun, the Blood Gates and the Bone Springs (MapExtrasConfig).
-- Places them itself when the map starts: a spot is a floor point inside a zone, off its middle, with a wall behind it
-- for the gun. The Blood Gates stand in the two zones farthest apart; one only works once BOTH zones are open, and (on
-- maps with a switch) the power is on. Every purchase is checked on the server (alive, reach, rate, Blood).
-- The springs are the only client-driven part: the server marks the pads (attribute BoneSpring = launch velocity), the
-- player's own client launches itself (MapExtrasFx) and MovementGuard is told to expect it.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("MapExtrasConfig"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local Music = require(Shared:WaitForChild("MusicConfig")).config
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local InteractionService = require(script.Parent:WaitForChild("InteractionService"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local MovementGuard = require(script.Parent:WaitForChild("MovementGuard"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local PlayerStateService = require(script.Parent:WaitForChild("PlayerStateService"))
local ZombieAIService = require(script.Parent:WaitForChild("ZombieAIService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

local L = C.logic

local MapExtrasService = {}

type Turret = {
	yaw: BasePart,
	barrel: BasePart,
	barrelOffset: CFrame,
	lamp: BasePart,
	prompt: ProximityPrompt,
	boughtAt: number?,
	token: number,
}
type Gate = { pad: BasePart, zoneId: string, prompt: ProximityPrompt, ring: BasePart }

local folder: Folder? = nil
local turret: Turret? = nil
local gates: { Gate } = {}
local gateReadyAt = 0
local gateBusy = false
local springs: { BasePart } = {}
local springUsed: { [Player]: number } = {}
local mapHasPower = false

local IRON = Color3.fromRGB(44, 40, 38)
local BONE = Color3.fromRGB(214, 200, 172)
local BLOOD = Color3.fromRGB(190, 20, 24)

local function powered(): boolean
	return not mapHasPower or ZoneService.hasFlag(InteractionService.POWER_FLAG)
end

local function part(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, solid: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.CanCollide = solid == true
	p.CanQuery = false
	p.CanTouch = false
	p.Parent = folder
	return p
end

local function sound(at: BasePart, id: string, speed: number, volume: number)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = speed
	s.Volume = volume
	s.RollOffMaxDistance = 120
	s.Parent = at
	s:Play()
	Debris:AddItem(s, 6)
end

local function makePrompt(at: BasePart, action: string, object: string): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.KeyboardKeyCode = Enum.KeyCode.F
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.HoldDuration = 0.4
	pp.RequiresLineOfSight = false
	pp.MaxActivationDistance = EconomyConfig.PROMPT_DISTANCE
	pp.Parent = at
	return pp
end

-- Placement ----------------------------------------------------------------------------------------------------
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include

type Spot = { zoneId: string, start: boolean, at: Vector3, zone: BasePart }

-- Is there room (no wall, prop or machine) for a box of this size standing here?
local function roomy(at: Vector3, size: Vector3): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = ground.FilterDescendantsInstances
	for _, p in Workspace:GetPartBoundsInBox(CFrame.new(at + Vector3.new(0, size.Y / 2 + 0.4, 0)), size, params) do
		if p.CanCollide or p:FindFirstChildWhichIsA("ProximityPrompt") ~= nil then
			return false
		end
	end
	-- clear of every buy prompt, so two prompts never fight
	for _, slot in MapMarkers.getInteractSlots() do
		local ref = slot.ref
		if typeof(ref) == "Instance" and ref:IsA("BasePart") and (ref.Position - at).Magnitude < 9 then
			return false
		end
	end
	for _, door in MapMarkers.getDoors() do
		local ref = door.ref
		local pos = if typeof(ref) == "Instance" and ref:IsA("PVInstance")
			then (ref :: any):GetPivot().Position
			else nil
		if pos and (pos - at).Magnitude < 9 then
			return false
		end
	end
	return true
end

-- A free floor point in the zone: tries a ring of points from the corners inward.
local function findSpot(zone: BasePart, size: Vector3, skip: { Vector3 }): Vector3?
	local tries = { { 0.34, 0.34 }, { -0.34, 0.34 }, { 0.34, -0.34 }, { -0.34, -0.34 }, { 0.36, 0 }, { -0.36, 0 } }
	for _, t in { { 0, 0.36 }, { 0, -0.36 }, { 0.2, 0.2 }, { -0.2, -0.2 }, { 0.2, -0.2 }, { -0.2, 0.2 } } do
		table.insert(tries, t)
	end
	for _, t in tries do
		local from = (zone.CFrame * CFrame.new(zone.Size.X * t[1], zone.Size.Y / 2 - 0.5, zone.Size.Z * t[2])).Position
		local hit = Workspace:Raycast(from, Vector3.new(0, -zone.Size.Y - 6, 0), ground)
		if hit and hit.Normal.Y > 0.97 and hit.Position.Y < zone.Position.Y + zone.Size.Y / 4 then
			local free = roomy(hit.Position, size)
			for _, other in skip do
				free = free and (other - hit.Position).Magnitude > 12
			end
			if free then
				return hit.Position
			end
		end
	end
	return nil
end

local function zones(): { { id: string, start: boolean, part: BasePart } }
	local out = {}
	for _, z in MapMarkers.getZones() do
		local ref = z.ref
		if typeof(ref) == "Instance" and ref:IsA("BasePart") then
			table.insert(out, { id = z.zoneId, start = z.isStartZone, part = ref })
		end
	end
	table.sort(out, function(a, b)
		return if a.id == b.id then a.part.Size.Magnitude > b.part.Size.Magnitude else a.id < b.id
	end)
	return out
end

local function alive(player: Player): BasePart?
	if PlayerStateService.getState(player) ~= "Alive" then
		return nil
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Grave Gun ------------------------------------------------------------------------------------------------------
local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Include

local function refreshTurret(t: Turret)
	local phase, left = L.turretPhase(if t.boughtAt then os.clock() - t.boughtAt else nil)
	t.prompt.Enabled = phase == "ready"
	t.prompt.ObjectText = string.format("%s  %d %s", C.TURRET_NAME, C.TURRET_COST, EconomyConfig.CURRENCY_NAME)
	t.lamp.Color = if phase == "ready"
		then Color3.fromRGB(70, 220, 90)
		elseif phase == "active" then Color3.fromRGB(240, 40, 30)
		else Color3.fromRGB(255, 170, 40)
	t.lamp:SetAttribute("Left", math.ceil(left))
end

local function runTurret(t: Turret, token: number)
	local shotAt = 0
	while t.token == token do
		local phase = L.turretPhase(if t.boughtAt then os.clock() - t.boughtAt else nil)
		refreshTurret(t)
		if phase == "ready" then
			return
		end
		if phase == "active" and os.clock() >= shotAt then
			shotAt = os.clock() + C.TURRET_EVERY
			local eye = t.yaw.Position + Vector3.new(0, 1, 0)
			local best: any, bestD = nil, C.TURRET_RANGE
			for _, h in NPCService.getAlive() do
				local d = (h.root.Position - eye).Magnitude
				if d < bestD and Workspace:Raycast(eye, h.root.Position - eye, sight) == nil then
					best, bestD = h, d
				end
			end
			if best then
				local at = best.root.Position
				local aim = CFrame.lookAt(eye, at)
				t.barrel.CFrame = aim * t.barrelOffset
				local _, max = NPCService.getHealth(best.id)
				local boss = best.model:GetAttribute("Boss") == true
				NPCService.damage(best.id, if boss then C.TURRET_MIN else L.turretDamage(max or 100), "turret")
				local muzzle = (aim * CFrame.new(0, 0, -3)).Position
				local tracer = part(
					"Tracer",
					Vector3.new(0.12, 0.12, (at - muzzle).Magnitude),
					CFrame.lookAt((muzzle + at) / 2, at),
					Color3.fromRGB(255, 190, 90),
					Enum.Material.Neon
				)
				Debris:AddItem(tracer, 0.06)
				sound(t.barrel, SoundConfig.MISC.TURRET_SHOT, 1 + math.random() * 0.1, 0.5)
			end
		end
		task.wait(if phase == "active" then 0.05 else 1)
	end
end

local function buildTurret(at: Vector3)
	local base = CFrame.new(at)
	for k = 0, 2 do
		local a = math.rad(120 * k)
		part(
			"Leg",
			Vector3.new(0.35, 3, 0.35),
			base * CFrame.Angles(0, a, 0) * CFrame.new(0, 1.3, 0.8) * CFrame.Angles(math.rad(30), 0, 0),
			IRON,
			Enum.Material.Metal
		)
	end
	local yaw = part("Post", Vector3.new(1.1, 1.2, 1.1), base * CFrame.new(0, 2.8, 0), IRON, Enum.Material.Metal, true)
	-- one welded-looking barrel part: a skull-white block with two pipes drawn by a mesh-free cylinder
	local barrel = part(
		"Barrel",
		Vector3.new(3.6, 0.7, 0.7),
		base * CFrame.new(0, 3.8, -1) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(70, 62, 56),
		Enum.Material.DiamondPlate
	)
	barrel.Shape = Enum.PartType.Cylinder
	local lamp = part("Lamp", Vector3.new(0.5, 0.5, 0.5), base * CFrame.new(0, 2.9, 0.8), BONE, Enum.Material.Neon)
	lamp.Shape = Enum.PartType.Ball
	local light = Instance.new("PointLight")
	light.Range = 8
	light.Brightness = 1
	light.Parent = lamp
	local t: Turret = {
		yaw = yaw,
		barrel = barrel,
		barrelOffset = CFrame.new(0, 0, -1) * CFrame.Angles(0, math.rad(90), 0),
		lamp = lamp,
		prompt = makePrompt(yaw, "Turn on", C.TURRET_NAME),
		boughtAt = nil,
		token = 0,
	}
	turret = t
	t.prompt.Triggered:Connect(function(player: Player)
		if (L.turretPhase(if t.boughtAt then os.clock() - t.boughtAt else nil)) ~= "ready" or alive(player) == nil then
			return
		end
		if not InteractionService.canBuy(player, yaw, EconomyConfig.PROMPT_DISTANCE + 3) then
			return
		end
		if not EconomyService.trySpend(player, C.TURRET_COST, "turret") then
			return
		end
		t.boughtAt = os.clock()
		t.token += 1
		task.spawn(runTurret, t, t.token)
	end)
	refreshTurret(t)
end

-- Blood Gates ----------------------------------------------------------------------------------------------------
local function gatesOpen(): boolean
	if #gates < 2 or not powered() then
		return false
	end
	for _, g in gates do
		if not ZoneService.isZoneEnabled(g.zoneId) then
			return false
		end
	end
	return true
end

local function refreshGates()
	local open = gatesOpen()
	local left = math.ceil(gateReadyAt - os.clock())
	for _, g in gates do
		local ready = open and left <= 0 and not gateBusy
		g.ring.Color = if ready then Color3.fromRGB(255, 40, 40) else Color3.fromRGB(60, 14, 14)
		local light = g.ring:FindFirstChildOfClass("PointLight")
		if light then
			light.Enabled = ready
		end
		g.prompt.ActionText = if ready then "Step through" elseif gateBusy then "..." else "Asleep"
		g.prompt.ObjectText = if ready
			then string.format("%s  %d %s", C.GATE_NAME, C.GATE_COST, EconomyConfig.CURRENCY_NAME)
			elseif gateBusy then C.GATE_NAME
			elseif not powered() then C.GATE_NAME .. "  (needs power)"
			elseif not open then C.GATE_NAME .. "  (the other gate is still locked away)"
			else string.format("%s  (%d s)", C.GATE_NAME, left)
	end
end

local function useGate(g: Gate, player: Player)
	if gateBusy or os.clock() < gateReadyAt or not gatesOpen() or alive(player) == nil then
		return
	end
	if not InteractionService.canBuy(player, g.pad, EconomyConfig.PROMPT_DISTANCE + 4) then
		return
	end
	if not EconomyService.trySpend(player, C.GATE_COST, "gate") then
		return
	end
	gateBusy = true
	refreshGates()
	sound(g.pad, SoundConfig.MISC.GATE, 0.8, 1)
	task.wait(C.GATE_CHARGE)
	local to = if gates[1] == g then gates[2] else gates[1]
	local i = 0
	for _, p in Players:GetPlayers() do
		local root = alive(p)
		local character = p.Character
		if root and character and (root.Position - g.pad.Position).Magnitude <= C.GATE_RADIUS then
			i += 1
			local a = i * 1.6
			local cf = CFrame.new(to.pad.Position + Vector3.new(math.cos(a) * 1.8, 3.4, math.sin(a) * 1.8))
				* root.CFrame.Rotation
			MovementGuard.grantTeleport(p, cf)
			character:PivotTo(cf)
		end
	end
	sound(to.pad, SoundConfig.MISC.GATE, 1.1, 1)
	for _, h in NPCService.getAlive() do
		if (h.root.Position - to.pad.Position).Magnitude <= C.GATE_BLAST then
			ZombieAIService.stun(h.id, 2, 0.1)
		end
	end
	gateBusy = false
	gateReadyAt = os.clock() + C.GATE_COOLDOWN
	refreshGates()
end

local function buildGate(zoneId: string, at: Vector3)
	local pad =
		part("GatePad", Vector3.new(6, 0.3, 6), CFrame.new(at + Vector3.new(0, 0.1, 0)), IRON, Enum.Material.Slate)
	local ring = part(
		"GateRing",
		Vector3.new(0.34, 4.6, 4.6),
		CFrame.new(at + Vector3.new(0, 0.16, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		BLOOD,
		Enum.Material.Neon
	)
	ring.Shape = Enum.PartType.Cylinder
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 50, 40)
	light.Range = 16
	light.Brightness = 2
	light.Parent = ring
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(
				"GateStone",
				Vector3.new(0.9, 4, 0.9),
				CFrame.new(at + Vector3.new(sx * 2.8, 2, sz * 2.8)) * CFrame.Angles(sz * 0.12, 0, -sx * 0.12),
				BONE,
				Enum.Material.Slate
			)
		end
	end
	local g: Gate = { pad = pad, zoneId = zoneId, prompt = makePrompt(pad, "Step through", C.GATE_NAME), ring = ring }
	table.insert(gates, g)
	g.prompt.Triggered:Connect(function(player: Player)
		useGate(g, player)
	end)
end

-- Bone Springs ---------------------------------------------------------------------------------------------------
local function buildSpring(at: Vector3)
	local pad = part(
		"BoneSpring",
		Vector3.new(0.5, 5, 5),
		CFrame.new(at + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		BONE,
		Enum.Material.Marble
	)
	pad.Shape = Enum.PartType.Cylinder
	local glow =
		part("SpringGlow", Vector3.new(0.56, 3, 3), pad.CFrame, Color3.fromRGB(255, 150, 60), Enum.Material.Neon)
	glow.Shape = Enum.PartType.Cylinder
	pad:SetAttribute("BoneSpring", C.SPRING_SPEED_UP)
	table.insert(springs, pad)
end

-- Every 0.1 s: a player standing on a spring may be thrown up by their own client; tell MovementGuard to expect it.
local function watchSprings()
	while true do
		task.wait(0.1)
		for _, p in Players:GetPlayers() do
			local root = alive(p)
			if root then
				for _, s in springs do
					local d = root.Position - s.Position
					if Vector2.new(d.X, d.Z).Magnitude < 3 and d.Y > 0 and d.Y < 5 then
						local now = os.clock()
						if now - (springUsed[p] or 0) > C.SPRING_REST then
							springUsed[p] = now
							MovementGuard.excuse(p, 3)
							p:SetAttribute("SpringAt", now)
							sound(s, SoundConfig.MISC.SPRING, 1, 0.8)
						end
					end
				end
			end
		end
	end
end

-- The secret song (D-138): three broken music boxes in three rooms. Wind all three and the dead get a concert.
local boxes: { { part: BasePart, prompt: ProximityPrompt } } = {}
local wound = 0

local function say(text: string)
	for _, p in Players:GetPlayers() do
		p:SetAttribute("NoticeToast", text .. "|" .. os.clock())
	end
end

local function buildMusicBox(at: Vector3)
	local box = part(
		"MusicBox",
		Vector3.new(0.9, 0.6, 0.6),
		CFrame.new(at + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, math.random() * 6, 0),
		Color3.fromRGB(72, 40, 24),
		Enum.Material.Wood
	)
	local prompt = makePrompt(box, "Wind it", "Broken music box")
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 5 -- you have to find it
	local entry = { part = box, prompt = prompt }
	table.insert(boxes, entry)
	prompt.Triggered:Connect(function(player: Player)
		local root = alive(player)
		if not prompt.Enabled or root == nil or (root.Position - box.Position).Magnitude > 12 then
			return
		end
		prompt.Enabled = false
		wound += 1
		sound(box, SoundConfig.MISC.DOLL_WAIL, 1.2, 0.8)
		if wound >= #boxes then
			say("The music boxes remember the song")
			ReplicatedStorage:SetAttribute(Music.SECRET_ATTRIBUTE, Workspace:GetServerTimeNow())
		else
			say(string.format("A music box plays one broken note... (%d/%d)", wound, #boxes))
		end
	end)
end

function MapExtrasService.init() end

function MapExtrasService.start()
	local mapId = ReplicatedStorage:GetAttribute("CurrentMap")
	local map = Workspace:FindFirstChild("Map")
	if map == nil or (type(mapId) == "string" and C.SKIP_MAPS[mapId]) then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "MapExtras"
	f.Parent = map
	folder = f
	ground.FilterDescendantsInstances = { map }
	sight.FilterDescendantsInstances = { map }
	for _, slot in MapMarkers.getInteractSlots() do
		if slot.kind == "power" then
			mapHasPower = true
		end
	end
	local list = zones()
	local used: { Vector3 } = {}
	-- one candidate per zone for the gates
	local ids, points, spots = {}, {}, {}
	for _, z in list do
		if not table.find(ids, z.id) then
			local at = findSpot(z.part, Vector3.new(6, 6, 6), used)
			if at then
				table.insert(ids, z.id)
				table.insert(points, { at.X, at.Y, at.Z })
				table.insert(spots, at)
			end
		end
	end
	local a, b = L.farthest(points)
	if a and b then
		for _, i in { a, b } do
			buildGate(ids[i], spots[i])
			table.insert(used, spots[i])
		end
	end
	-- the gun: the biggest zone that is neither the start nor a gate's
	local sorted = table.clone(list)
	table.sort(sorted, function(x, y)
		return x.part.Size.X * x.part.Size.Z > y.part.Size.X * y.part.Size.Z
	end)
	for _, z in sorted do
		local at = if not z.start then findSpot(z.part, Vector3.new(4, 5, 4), used) else nil
		if at then
			buildTurret(at)
			table.insert(used, at)
			break
		end
	end
	for _, z in sorted do
		if #springs >= C.SPRINGS then
			break
		end
		local at = findSpot(z.part, Vector3.new(5, 5, 5), used)
		if at and Workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, C.SPRING_CLEAR, 0), ground) == nil then
			buildSpring(at)
			table.insert(used, at)
		end
	end
	for i = #sorted, 1, -1 do -- the smallest rooms first
		if #boxes >= 3 then
			break
		end
		local z = sorted[i]
		local at = if not z.start then findSpot(z.part, Vector3.new(2, 2, 2), used) else nil
		if at then
			buildMusicBox(at)
			table.insert(used, at)
		end
	end
	print(
		string.format(
			"[MapExtrasService] %d gate(s), %d spring(s), gun %s",
			#gates,
			#springs,
			if turret then "placed" else "none"
		)
	)
	task.spawn(watchSprings)
	task.spawn(function()
		while true do
			refreshGates()
			task.wait(1)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		springUsed[p] = nil
	end)
end

-- New game: everything ready again.
function MapExtrasService.resetGame()
	gateReadyAt = 0
	local t = turret
	if t then
		t.token += 1
		t.boughtAt = nil
		refreshTurret(t)
	end
	refreshGates()
	wound = 0
	ReplicatedStorage:SetAttribute(Music.SECRET_ATTRIBUTE, nil)
	for _, b in boxes do
		b.prompt.Enabled = true
	end
end

return MapExtrasService
