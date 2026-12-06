--!strict
-- RitualService (server, D-092): the blood rite before and around the final boss (RitualConfig header has the story).
--   HARVEST  round FINAL_ROUND - 1: every zombie death sends ("soul", position) to all clients; they draw the soul
--            rising and flying to the gathering point (the start spawns) where it kneels with the others.
--   RITE     BossService calls RitualService.begin on the boss round: ("rite", point) -> the souls spiral in; the
--            Blood Heart falls and lands ("land", point); PULL_TIME s later every player is dragged into the Blood Pit.
--   FIGHT    the Blood Abbot rises on the altar. The zombie AI lets go of it (ZombieAIService.release) and this module
--            moves it straight at the nearest player and runs its attacks: swipe, geysers, charge, soul swarm, rain.
--   RETURN   RETURN_DELAY s after the kill everyone goes back to the map's start spawns. A game over / new game
--            tears it all down (RitualService.reset).
-- ReplicatedStorage.Ritual: attributes State ("Idle" | "Harvest" | "Rite" | "Fight" | "Done"), Point (Vector3),
-- Souls (number), PullAt (server time), Phase (1-3); RemoteEvent Event (server -> clients only).
-- Player attribute InRitual = true while in the arena (client lighting).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BossConfig = require(Shared:WaitForChild("BossConfig"))
local RitualConfig = require(Shared:WaitForChild("RitualConfig"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local MovementGuard = require(script.Parent:WaitForChild("MovementGuard"))
local RitualArena = require(script.Parent:WaitForChild("RitualArena"))

local C = RitualConfig
local L = RitualConfig.logic

export type Deps = {
	spawnAt: (cframe: CFrame, round: number, prepare: ((handle: any) -> ())?) -> any,
	release: (id: number) -> (),
	makeBoss: (id: number, maxHealth: number, scale: number, attrs: { [string]: any }) -> boolean,
	adopt: (id: number, maxHealth: number, name: string) -> (),
	cancelPending: () -> (),
	bossFx: (kind: string, ...any) -> (),
	knock: (player: Player, velocity: Vector3) -> (),
	damagePlayer: (player: Player, amount: number) -> (),
	setEnraged: (on: boolean) -> (),
	stopSpawns: () -> (),
}

local RitualService = {}
local deps: Deps? = nil
local folder: Folder
local event: RemoteEvent
local token = 0
local state = "Idle"
local arena: RitualArena.Arena? = nil
local heart: Model? = nil
local bossId: number? = nil
local fightConn: RBXScriptConnection? = nil
local swarm: { { part: BasePart, born: number } } = {}

local function setState(s: string)
	state = s
	folder:SetAttribute("State", s)
end

local function gatherPoint(): Vector3
	local sum, n = Vector3.zero, 0
	if MapMarkers.hasMap() then
		for _, s in MapMarkers.getPlayerSpawns() do
			local ref = s.ref
			if typeof(ref) == "Instance" and ref:IsA("BasePart") then
				sum += ref.Position
				n += 1
			end
		end
	end
	if n == 0 then
		return Vector3.new(0, 3, 0)
	end
	local p = sum / n
	-- stand the point on the floor
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local chars = {}
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(chars, pl.Character)
		end
	end
	params.FilterDescendantsInstances = chars
	local hit = Workspace:Raycast(p + Vector3.new(0, 4, 0), Vector3.new(0, -30, 0), params)
	return if hit then hit.Position else p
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

------------------------------------------------------------------------------------------------- harvest

-- D-107: the harvest now, whatever the round (STORY mode's rite step). False when a rite is already under way.
function RitualService.startHarvest(): boolean
	if state ~= "Idle" then
		return false
	end
	folder:SetAttribute("Point", gatherPoint())
	folder:SetAttribute("Souls", 0)
	setState("Harvest")
	event:FireAllClients("harvest", folder:GetAttribute("Point"))
	return true
end

function RitualService.onRound(round: number)
	if ReplicatedStorage:GetAttribute("StoryChapter") ~= nil then
		return -- D-107: in STORY mode the story starts the harvest (startHarvest)
	end
	if round == BossConfig.FINAL_ROUND - 1 and state == "Idle" then
		RitualService.startHarvest()
	end
end

local function onZombieDied(id: number, _source: any, position: any)
	if id == bossId then
		return
	end
	if state ~= "Harvest" or typeof(position) ~= "Vector3" then
		return
	end
	folder:SetAttribute("Souls", (folder:GetAttribute("Souls") or 0) + 1)
	event:FireAllClients("soul", position)
end

------------------------------------------------------------------------------------------------- the Heart

local function buildHeart(at: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "BloodHeart"
	local core = Instance.new("Part")
	core.Name = "Core"
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.one * 4
	core.Material = Enum.Material.Neon
	core.Color = Color3.fromRGB(150, 8, 10)
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CFrame = CFrame.new(at)
	core.Parent = m
	local shell = core:Clone()
	shell.Name = "Shell"
	shell.Size = Vector3.one * 5.2
	shell.Material = Enum.Material.Glass
	shell.Transparency = 0.5
	shell.Color = Color3.fromRGB(60, 0, 0)
	shell.Parent = m
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 30, 20)
	light.Range = 30
	light.Brightness = 4
	light.Parent = core
	local drip = Instance.new("ParticleEmitter")
	drip.Color = ColorSequence.new(Color3.fromRGB(120, 0, 0))
	drip.Size = NumberSequence.new(0.35, 0.1)
	drip.Lifetime = NumberRange.new(0.8, 1.4)
	drip.Rate = 30
	drip.Speed = NumberRange.new(0.5, 2)
	drip.Acceleration = Vector3.new(0, -30, 0)
	drip.SpreadAngle = Vector2.new(40, 40)
	drip.Parent = core
	m.PrimaryPart = core
	m.Parent = Workspace
	return m
end

------------------------------------------------------------------------------------------------- the fight

local function nearestTarget(from: Vector3): (Player?, BasePart?)
	local best, bestRoot, bestD = nil, nil, math.huge
	for _, p in Players:GetPlayers() do
		local root, standing = alive(p)
		if root and standing and p:GetAttribute("InRitual") == true then
			local d = (root.Position - from).Magnitude
			if d < bestD then
				best, bestRoot, bestD = p, root, d
			end
		end
	end
	return best, bestRoot
end

local function hurtNear(center: Vector3, radius: number, damage: number, up: number)
	local d = deps :: Deps
	for _, p in Players:GetPlayers() do
		local root, standing = alive(p)
		if root and standing then
			local off = root.Position - center
			if Vector3.new(off.X, 0, off.Z).Magnitude <= radius and math.abs(off.Y) < 8 then
				d.damagePlayer(p, damage)
				if up > 0 then
					d.knock(p, Vector3.new(0, up, 0))
				end
			end
		end
	end
end

local function geysers(phase: number, my: number)
	local a = arena
	if a == nil then
		return
	end
	local spots: { Vector3 } = {}
	for _, p in Players:GetPlayers() do
		local root, standing = alive(p)
		if root and standing and p:GetAttribute("InRitual") == true then
			table.insert(spots, Vector3.new(root.Position.X, a.center.Y, root.Position.Z))
		end
	end
	if phase >= 3 then
		for _ = 1, C.RAIN_COUNT do
			local ang, r = math.random() * math.pi * 2, math.sqrt(math.random()) * (C.ARENA_RADIUS - 6)
			table.insert(spots, a.center + Vector3.new(r * math.cos(ang), 0, r * math.sin(ang)))
		end
	end
	for _, at in spots do
		event:FireAllClients("geyser", at, C.GEYSER_WARN, C.GEYSER_RADIUS)
	end
	task.delay(C.GEYSER_WARN, function()
		if my ~= token then
			return
		end
		for _, at in spots do
			hurtNear(at, C.GEYSER_RADIUS, C.GEYSER_DAMAGE, 40)
		end
	end)
end

local function spawnSwarm(count: number, from: Vector3)
	for i = 1, count do
		local p = Instance.new("Part")
		p.Name = "SoulWisp"
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * 1.6
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(255, 90, 80)
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		local ang = (i / count) * math.pi * 2
		p.CFrame = CFrame.new(from + Vector3.new(math.cos(ang) * 4, 6, math.sin(ang) * 4))
		local light = Instance.new("PointLight")
		light.Color = p.Color
		light.Range = 8
		light.Parent = p
		local trail = Instance.new("ParticleEmitter")
		trail.Color = ColorSequence.new(Color3.fromRGB(255, 60, 50), Color3.fromRGB(60, 0, 0))
		trail.Size = NumberSequence.new(0.8, 0)
		trail.Lifetime = NumberRange.new(0.4)
		trail.Rate = 40
		trail.Speed = NumberRange.new(0)
		trail.LightEmission = 1
		trail.Parent = p
		p.Parent = (arena :: RitualArena.Arena).model
		table.insert(swarm, { part = p, born = os.clock() })
	end
end

local function charge(boss: any, my: number)
	local a = arena
	local _, targetRoot = nearestTarget(boss.root.Position)
	if a == nil or targetRoot == nil then
		return false
	end
	local from = Vector3.new(boss.root.Position.X, a.center.Y, boss.root.Position.Z)
	local dir = Vector3.new(targetRoot.Position.X - from.X, 0, targetRoot.Position.Z - from.Z)
	if dir.Magnitude < 1 then
		return false
	end
	dir = dir.Unit
	local to = from + dir * C.CHARGE_LENGTH
	-- stay inside the rim
	local off = to - a.center
	local flat = Vector3.new(off.X, 0, off.Z)
	if flat.Magnitude > C.ARENA_RADIUS - 6 then
		to = a.center + flat.Unit * (C.ARENA_RADIUS - 6)
	end
	local humanoid = boss.model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = 0
		humanoid:MoveTo(boss.root.Position)
	end
	boss.root.CFrame = CFrame.lookAt(boss.root.Position, Vector3.new(to.X, boss.root.Position.Y, to.Z))
	event:FireAllClients("charge", from, to, C.CHARGE_WARN, C.CHARGE_WIDTH)
	task.delay(C.CHARGE_WARN, function()
		if my ~= token or not NPCService.isAlive(boss.id) then
			return
		end
		local length = (to - from).Magnitude
		local time = length / C.CHARGE_SPEED
		local start = os.clock()
		local hit: { [Player]: boolean } = {}
		local y = boss.root.Position.Y
		while os.clock() - start < time and my == token and NPCService.isAlive(boss.id) do
			local t = math.min(1, (os.clock() - start) / time)
			local at = from:Lerp(to, t)
			boss.root.CFrame = CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(to.X, y, to.Z))
			boss.root.AssemblyLinearVelocity = Vector3.zero
			for _, p in Players:GetPlayers() do
				local root, standing = alive(p)
				if
					root
					and standing
					and not hit[p]
					and L.nearSegment(root.Position.X, root.Position.Z, from.X, from.Z, at.X, at.Z, C.CHARGE_WIDTH)
				then
					hit[p] = true
					local d = deps :: Deps
					d.damagePlayer(p, C.CHARGE_DAMAGE)
					local side = Vector3.new(root.Position.X - at.X, 0, root.Position.Z - at.Z)
					d.knock(
						p,
						(if side.Magnitude > 0.1 then side.Unit else dir) * 50 + dir * 30 + Vector3.new(0, 25, 0)
					)
				end
			end
			RunService.Heartbeat:Wait()
		end
	end)
	return true
end

local function fight(boss: any, my: number)
	local d = deps :: Deps
	local humanoid = boss.model:FindFirstChildOfClass("Humanoid") :: Humanoid?
	local phase = 1
	folder:SetAttribute("Phase", 1)
	local now = os.clock()
	local nextGeyser = now + 4
	local nextCharge = now + C.CHARGE_EVERY
	local nextSwarm = now + C.SWARM_EVERY
	local nextSwipe = now
	local busyUntil = 0
	local acc = 0
	fightConn = RunService.Heartbeat:Connect(function(dt: number)
		if my ~= token then
			return
		end
		-- the swarm moves every frame
		local t = os.clock()
		for i = #swarm, 1, -1 do
			local w = swarm[i]
			local pos = w.part.Position
			local _, root = nearestTarget(pos)
			if t - w.born > C.SWARM_LIFE or root == nil then
				w.part:Destroy()
				table.remove(swarm, i)
				continue
			end
			local toward = (root :: BasePart).Position - pos
			if toward.Magnitude <= C.SWARM_HIT_RADIUS then
				local victim = Players:GetPlayerFromCharacter((root :: BasePart).Parent)
				if victim then
					d.damagePlayer(victim, C.SWARM_DAMAGE)
				end
				w.part:Destroy()
				table.remove(swarm, i)
				continue
			end
			w.part.CFrame = CFrame.new(pos + toward.Unit * math.min(toward.Magnitude, C.SWARM_SPEED * dt))
		end
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		if not NPCService.isAlive(boss.id) or humanoid == nil then
			return
		end
		local health, maxHealth = NPCService.getHealth(boss.id)
		local newPhase = if health and maxHealth then L.phase(health / maxHealth) else phase
		if newPhase > phase then
			phase = newPhase
			folder:SetAttribute("Phase", phase)
			d.bossFx("roar", boss.root.Position)
			d.setEnraged(phase >= 3)
			event:FireAllClients("phase", phase)
			spawnSwarm(C.SWARM_COUNT[phase], boss.root.Position)
			nextSwarm = t + C.SWARM_EVERY
		end
		if t < busyUntil then
			return
		end
		humanoid.WalkSpeed = C.SPEED[phase]
		local target, root = nearestTarget(boss.root.Position)
		if target == nil or root == nil then
			humanoid:MoveTo(boss.root.Position)
			return
		end
		humanoid:MoveTo(root.Position)
		if t >= nextGeyser then
			nextGeyser = t + C.GEYSER_EVERY[phase]
			geysers(phase, my)
		end
		if phase >= 2 and t >= nextSwarm then
			nextSwarm = t + C.SWARM_EVERY
			spawnSwarm(C.SWARM_COUNT[phase], boss.root.Position)
		end
		local dist = (root.Position - boss.root.Position).Magnitude
		if phase >= 2 and t >= nextCharge and dist > 14 then
			nextCharge = t + C.CHARGE_EVERY / (if phase >= 3 then 1.4 else 1)
			if charge(boss, my) then
				busyUntil = t + C.CHARGE_WARN + C.CHARGE_LENGTH / C.CHARGE_SPEED + 0.4
				return
			end
		end
		if dist <= C.SWIPE_REACH and t >= nextSwipe then
			nextSwipe = t + C.SWIPE_COOLDOWN
			NPCService.playAttack(boss.id)
			task.delay(0.35, function()
				if my ~= token or not NPCService.isAlive(boss.id) then
					return
				end
				local r2, standing = alive(target)
				if r2 and standing and (r2.Position - boss.root.Position).Magnitude <= C.SWIPE_REACH + 1.5 then
					d.damagePlayer(target, C.SWIPE_DAMAGE)
					local push =
						Vector3.new(r2.Position.X - boss.root.Position.X, 0, r2.Position.Z - boss.root.Position.Z)
					if push.Magnitude > 0.1 then
						d.knock(target, push.Unit * 35 + Vector3.new(0, 15, 0))
					end
				end
			end)
		end
	end)
end

------------------------------------------------------------------------------------------------- flow

local function clearFight()
	if fightConn then
		fightConn:Disconnect()
		fightConn = nil
	end
	for _, w in swarm do
		w.part:Destroy()
	end
	table.clear(swarm)
end

local function sendHome()
	local spawns = if MapMarkers.hasMap() then table.clone(MapMarkers.getPlayerSpawns()) else {} -- frozen list
	table.sort(spawns, function(a, b)
		return a.order < b.order
	end)
	for i, p in Players:GetPlayers() do
		p:SetAttribute("InRitual", nil)
		local s = spawns[((i - 1) % math.max(1, #spawns)) + 1]
		local ref = s and s.ref
		if typeof(ref) == "Instance" and ref:IsA("BasePart") then
			teleport(p, ref.CFrame + Vector3.new(0, 3, 0))
		end
	end
	event:FireAllClients("return")
end

-- BossService's ritual hook: start the rite now (asynchronously); true = the boss round is under way.
function RitualService.begin(round: number, players: number): boolean
	local d = deps
	if d == nil then
		return false
	end
	token += 1
	local my = token
	local point = folder:GetAttribute("Point")
	if typeof(point) ~= "Vector3" then
		point = gatherPoint()
		folder:SetAttribute("Point", point)
	end
	setState("Rite")
	event:FireAllClients("rite", point)
	task.spawn(function()
		-- the souls spiral in (client), then the Heart falls
		task.wait(3)
		if my ~= token then
			return
		end
		local h = buildHeart((point :: Vector3) + Vector3.new(0, 90, 0))
		heart = h
		local fall = C.RITE_TIME - 3
		local target = CFrame.new((point :: Vector3) + Vector3.new(0, 3, 0))
		for _, part in h:GetChildren() do
			if part:IsA("BasePart") then
				TweenService
					:Create(
						part,
						TweenInfo.new(fall, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
						{ CFrame = target }
					)
					:Play()
			end
		end
		task.wait(fall)
		if my ~= token then
			return
		end
		d.bossFx("slam", point :: Vector3, 14)
		event:FireAllClients("land", point)
		folder:SetAttribute("PullAt", Workspace:GetServerTimeNow() + C.PULL_TIME)
		task.wait(C.PULL_TIME)
		if my ~= token then
			return
		end
		-- the pull: build the pit, clear the map's zombies, drag everyone in
		local a = RitualArena.build()
		arena = a
		if heart then
			heart:Destroy()
			heart = nil
		end
		d.stopSpawns() -- no more map zombies: they could never reach the pit
		for _, hz in NPCService.getAlive() do
			NPCService.despawn(hz.id)
		end
		local i = 0
		for _, p in Players:GetPlayers() do
			if p.Character then
				i += 1
				local tip = a.tips[((i - 1) % #a.tips) + 1]
				local extra = math.floor((i - 1) / #a.tips) * 4
				local out = (tip - a.center).Unit
				local at = tip + out * extra + Vector3.new(0, 3, 0)
				p:SetAttribute("InRitual", true)
				teleport(p, CFrame.lookAt(at, Vector3.new(a.center.X, at.Y, a.center.Z)))
			end
		end
		event:FireAllClients("pulled", a.center)
		setState("Fight")
		task.wait(3.5)
		if my ~= token then
			return
		end
		-- the Abbot rises on the altar
		local handle = d.spawnAt(CFrame.new(a.center + Vector3.new(0, 1, 0)), round, nil)
		if handle == nil then
			warn("[RitualService] the boss could not spawn")
			d.cancelPending()
			return
		end
		d.release(handle.id)
		local maxHealth = L.health(handle.maxHealth, players)
		if not d.makeBoss(handle.id, maxHealth, 2.4, { BossName = C.NAME, DamageMult = 1, ReachBonus = 0 }) then
			NPCService.despawn(handle.id)
			d.cancelPending()
			return
		end
		bossId = handle.id
		d.adopt(handle.id, maxHealth, C.NAME)
		d.bossFx("roar", handle.root.Position)
		event:FireAllClients("risen", a.center)
		print(string.format("[RitualService] %s risen: %d health (%d players)", C.NAME, maxHealth, players))
		fight(handle, my)
	end)
	return true
end

local function onBossDied(id: number)
	if id ~= bossId then
		return
	end
	bossId = nil
	clearFight()
	setState("Done")
	event:FireAllClients("broken")
	local my = token
	task.delay(C.RETURN_DELAY, function()
		if my ~= token then
			return
		end
		sendHome()
		if arena then
			arena.model:Destroy()
			arena = nil
		end
	end)
end

-- New game / game over: tear everything down (characters are respawned at the map by PlayerStateService).
function RitualService.reset()
	token += 1
	clearFight()
	bossId = nil
	if heart then
		heart:Destroy()
		heart = nil
	end
	if arena then
		arena.model:Destroy()
		arena = nil
	end
	for _, p in Players:GetPlayers() do
		p:SetAttribute("InRitual", nil)
	end
	folder:SetAttribute("Souls", 0)
	folder:SetAttribute("Phase", nil)
	setState("Idle")
	event:FireAllClients("reset")
	local d = deps
	if d then
		d.cancelPending()
	end
end

function RitualService.setDeps(d: Deps)
	deps = d
end

function RitualService.init()
	local f = Instance.new("Folder")
	f.Name = "Ritual"
	local e = Instance.new("RemoteEvent")
	e.Name = "Event"
	e.Parent = f
	f.Parent = ReplicatedStorage
	folder, event = f, e
	setState("Idle")
end

function RitualService.start()
	NPCService.Died.connect(function(id: number, source: any, position: any)
		onBossDied(id)
		onZombieDied(id, source, position)
	end)
	NPCService.Despawned.connect(function(id: number)
		if id == bossId then
			-- lost without dying (fell through?): bring everyone home, the round finishes as a normal round
			bossId = nil
			clearFight()
			sendHome()
			if arena then
				arena.model:Destroy()
				arena = nil
			end
			setState("Done")
		end
	end)
	Players.PlayerAdded:Connect(function(p: Player)
		-- a late joiner during the fight is sent into the pit when their character loads
		p.CharacterAdded:Connect(function(_character: Model)
			local a = arena
			if a and state == "Fight" then
				task.wait(0.5)
				p:SetAttribute("InRitual", true)
				local at = a.tips[1] + Vector3.new(0, 3, 0)
				teleport(p, CFrame.lookAt(at, Vector3.new(a.center.X, at.Y, a.center.Z)))
			end
		end)
	end)
end

return RitualService
