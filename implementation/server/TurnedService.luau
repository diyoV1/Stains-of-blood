--!strict
-- TurnedService (server, D-139): the two fights of Chapter 4 where the players are the monster (TurnedConfig).
-- The friends and survivors are ordinary NPCService zombies dressed as people (attribute Human): the zombie AI walks
-- them up to their stand-off distance (ReachBonus) and their own hit does nothing (DamageMult 0); this service does
-- the shooting. StoryService starts / ticks / stops a fight and owns the Turned attribute through set().
--   husk: won when every friend that can die has died.   boss: over when the shared bar is empty (it always empties).
-- Damage to turned players goes through a PlayerStateService filter, so nobody is ever downed as the monster.
-- Security: the only client input is Power(name): alive, boss state, server cooldowns; radii and damage are server-side.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Turned = require(Shared:WaitForChild("TurnedConfig"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local C, L = Turned.config, Turned.logic

local TurnedService = {}

export type Deps = {
	spawnAt: (cframe: CFrame, round: number, prepare: ((handle: any) -> ())?) -> any,
	applyVariant: (
		id: number,
		variant: string,
		healthMult: number,
		scale: number,
		color: Color3,
		attrs: any
	) -> boolean,
	damageNpc: (id: number, amount: number, source: any) -> boolean,
	despawn: (id: number) -> boolean,
	getAlive: () -> { any },
	npcDied: any,
	damagePlayer: (Player, number) -> (),
	addDamageFilter: ((Player, number) -> number) -> (),
	excuse: (Player, number) -> (), -- MovementGuard
}

type Body = {
	id: number,
	def: Turned.Fighter,
	root: BasePart,
	model: Model,
	nextShot: number,
	hurt: boolean,
	full: number,
}

local deps: Deps? = nil
local folder: Folder
local fx: RemoteEvent
local mode: string? = nil -- the fight that runs: "husk" | "boss"
local token = 0
local bodies: { [number]: Body } = {}
local startedAt = 0
local bar, barMax = 0, 1
local nextIn = 0
local nextPick = 1
local said = 0
local felled = 0
local downed: { [string]: boolean } = {} -- friends killed in the husk fight
local spots: () -> { Vector3 } = function()
	return {}
end
local speak: (who: string, text: string) -> () = function(_who: string, _text: string) end
local lastPower: { [Player]: { [string]: number } } = {}
local rng = Random.new()

local function rootOf(p: Player): BasePart?
	local c = p.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- Everybody becomes `state` (nil = human again).
function TurnedService.set(state: string?)
	for _, p in Players:GetPlayers() do
		if p:GetAttribute(C.ATTRIBUTE) ~= state then
			p:SetAttribute(C.ATTRIBUTE, state)
			p:SetAttribute("StoryCarryMult", if state == "fever" then C.FEVER_SPEED else nil)
		end
	end
end

------------------------------------------------------------------------------------------------ bodies

-- A zombie model becomes a person: skin and clothes, human eyes, a gun in the hands.
local function dress(model: Model, def: Turned.Fighter)
	local function rgb(c: { number }): Color3
		return Color3.fromRGB(c[1], c[2], c[3])
	end
	for _, d in model:GetDescendants() do
		local clothes = d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") or d:IsA("Accessory")
		local wound = d:GetAttribute("Wound") or (d:IsA("Texture") and string.sub(d.Name, 1, 5) == "Grime") -- D-140
		if clothes or wound then
			d:Destroy()
		elseif d:IsA("BasePart") then
			if d.Name == "ZombieEye" then
				d.Color = Color3.fromRGB(24, 20, 18)
				d.Material = Enum.Material.SmoothPlastic
			elseif d.Name == "Head" or d.Name == "Left Arm" or d.Name == "Right Arm" then
				d.Color = rgb(def.skin)
			elseif d.Name == "Torso" then
				d.Color = rgb(def.shirt)
			elseif d.Name == "Left Leg" or d.Name == "Right Leg" then
				d.Color = rgb(def.pants)
			end
		end
	end
	local arm = model:FindFirstChild("Right Arm")
	if arm == nil or not arm:IsA("BasePart") then
		return
	end
	local ok, gun = pcall(WeaponModels.build, def.gun)
	if not ok or typeof(gun) ~= "Instance" then
		return
	end
	local handle = (gun :: Model).PrimaryPart
	local grip = handle and handle:FindFirstChild("GripR")
	if handle == nil or grip == nil or not grip:IsA("Attachment") then
		(gun :: Model):Destroy()
		return
	end
	for _, d in (gun :: Model):GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
		end
	end
	local weld = Instance.new("Weld")
	weld.Part0 = arm
	weld.Part1 = handle
	weld.C0 = CFrame.new(0, -1, 0) * CFrame.Angles(math.rad(-90), 0, 0)
	weld.C1 = CFrame.new(grip.Position)
	weld.Parent = handle;
	(gun :: Model).Name = "HeldGun"
	gun.Parent = model
end

local function players(): { BasePart }
	local out = {}
	for _, p in Players:GetPlayers() do
		local r = rootOf(p)
		if r and L.clawed(p:GetAttribute(C.ATTRIBUTE)) then
			table.insert(out, r)
		end
	end
	return out
end

-- the open spot nearest to the players that is not on top of them
local function spawnSpot(): CFrame?
	local here = players()
	if #here == 0 then
		return nil
	end
	local best, bestD = nil :: Vector3?, math.huge
	local list = spots()
	for _, at in list do
		local near = math.huge
		for _, r in here do
			near = math.min(near, (r.Position - at).Magnitude)
		end
		local score = near + rng:NextNumber(0, 40)
		if near >= C.SPAWN_MIN and score < bestD then
			best, bestD = at, score
		end
	end
	local at = best or list[1]
	if at == nil then
		return nil
	end
	local jitter = Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3))
	return CFrame.new(at + jitter)
end

local function bring(def: Turned.Fighter)
	local d = deps :: Deps
	local at = spawnSpot()
	if at == nil then
		return
	end
	local h = d.spawnAt(at, 1, function(handle: any)
		-- read by the AI and the clients when it registers
		local m = handle.model :: Model
		m:SetAttribute("Human", true)
		m:SetAttribute("DamageMult", 0)
		m:SetAttribute("ReachBonus", 0)
		m:SetAttribute("SpeedMult", 1.15)
		dress(m, def)
	end)
	if h == nil then
		return
	end
	local full = if def.immortal then def.health * 1000 else def.health
	d.applyVariant(h.id, "elite", full / math.max(1, h.maxHealth), 1, Color3.fromRGB(120, 190, 255), {
		EliteName = def.name,
		SpeedMult = 1.15,
	})
	bodies[h.id] = {
		id = h.id,
		def = def,
		root = h.root,
		model = h.model,
		nextShot = os.clock() + rng:NextNumber(1, 2.2),
		hurt = false,
		full = full,
	}
end

-- A clear line from this body to the nearest player it can see.
local function sight(b: Body): (Player?, BasePart?)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	local zombies = Workspace:FindFirstChild("Zombies")
	if zombies then
		table.insert(ignore, zombies)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local from = b.root.Position + Vector3.new(0, 1.5, 0)
	local best, bestP, bestD = nil :: BasePart?, nil :: Player?, C.SHOT_RANGE
	for _, p in Players:GetPlayers() do
		local r = rootOf(p)
		if r and L.clawed(p:GetAttribute(C.ATTRIBUTE)) then
			local to = r.Position - from
			if to.Magnitude < bestD and Workspace:Raycast(from, to, params) == nil then
				best, bestP, bestD = r, p, to.Magnitude
			end
		end
	end
	return bestP, best
end

local function setBar(v: number)
	bar = math.clamp(v, 0, barMax)
	folder:SetAttribute("BossHealth", bar / barMax)
end

local function tickBodies(now: number)
	local isBoss = mode == "boss"
	local every = if isBoss then C.BOSS.shotEvery else C.HUSK.shotEvery
	local chance = if isBoss then C.BOSS.hitChance else C.HUSK.hitChance
	local mercy = if isBoss then 2 else C.HUSK.mercy
	for id, b in bodies do
		if b.model.Parent == nil or b.root.Parent == nil or b.root.Position.Y < -60 then
			bodies[id] = nil -- gone, or fell out of the world: another one comes in
			if deps then
				deps.despawn(id)
			end
			continue
		end
		if b.model:GetAttribute("Dead") == true then
			continue
		end
		local health = b.model:GetAttribute("Health")
		if not b.hurt and type(health) == "number" and health < b.full - 1 then
			b.hurt = true
			if b.def.hurt then
				speak(b.def.name, b.def.hurt)
			end
		end
		local p, r = sight(b)
		b.model:SetAttribute("ReachBonus", if r then C.STAND_OFF else 0)
		if p == nil or r == nil or now < b.nextShot or now - startedAt < mercy then
			continue
		end
		b.nextShot = now + every * rng:NextNumber(0.75, 1.35)
		local from = b.root.CFrame * Vector3.new(0.9, 0.9, -2.2)
		local hit = rng:NextNumber() < chance
		local miss = if hit
			then Vector3.zero
			else Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(0, 3), rng:NextNumber(-3, 3))
		fx:FireAllClients("shot", from, r.Position + miss, isBoss)
		if hit then
			p:SetAttribute("HitFrom", b.root.Position)
			p:SetAttribute("HitFromCount", ((p:GetAttribute("HitFromCount") :: number?) or 0) + 1)
			if isBoss then
				setBar(bar - L.bossHit(now - startedAt))
			else
				(deps :: Deps).damagePlayer(p, C.HUSK.shotDamage)
			end
		end
	end
end

------------------------------------------------------------------------------------------------ fights

local function clear()
	local d = deps
	for id in bodies do
		if d then
			d.despawn(id)
		end
	end
	table.clear(bodies)
end

function TurnedService.stop()
	mode = nil
	token += 1
	clear()
	folder:SetAttribute("Active", false)
end

-- `which` = "husk" | "boss". getSpots = open floor points of the map; say = a spoken line for everyone.
function TurnedService.begin(which: string, getSpots: () -> { Vector3 }, say: (string, string) -> ())
	TurnedService.stop()
	mode = which
	spots, speak = getSpots, say
	startedAt = os.clock()
	said, felled, nextPick = 0, 0, 1
	nextIn = startedAt + 1
	table.clear(lastPower)
	table.clear(downed)
	barMax = L.bossHealth(#Players:GetPlayers())
	setBar(barMax)
	folder:SetAttribute("Active", which == "boss")
	for _, p in Players:GetPlayers() do -- a monster starts whole
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if h then
			h.Health = h.MaxHealth
		end
	end
	if which == "husk" then
		local my = token
		for i, def in C.HUSK.fighters do
			task.delay(i * 0.6, function()
				if token == my then
					bring(def)
				end
			end)
		end
	end
end

-- Call often. True when the fight is over.
function TurnedService.tick(): boolean
	local now = os.clock()
	if mode == nil or deps == nil then
		return true
	end
	TurnedService.set(mode) -- late joiners too
	tickBodies(now)
	if mode == "husk" then
		local mortal = 0
		for _, f in C.HUSK.fighters do
			if not f.immortal then
				mortal += 1
			end
		end
		-- somebody fell out of the world or never made it in: bring them back
		if felled < mortal and now - startedAt > 6 and now >= nextIn then
			nextIn = now + 4
			for _, f in C.HUSK.fighters do
				local here = false
				for _, b in bodies do
					if b.def == f then
						here = true
					end
				end
				if not here and not f.immortal and not downed[f.name] then
					bring(f)
				end
			end
		end
		return felled >= mortal
	end
	-- boss
	local list = C.BOSS.survivors
	local wanted = C.BOSS.alive + #Players:GetPlayers() - 1
	local alive, wren = 0, false
	for _, b in bodies do
		if b.model:GetAttribute("Dead") ~= true then
			alive += 1
			wren = wren or b.def.immortal == true
		end
	end
	if now >= nextIn and alive < wanted then
		nextIn = now + C.BOSS.every
		if not wren then
			bring(list[1])
		else
			nextPick = nextPick % #list + 1
			if nextPick == 1 then
				nextPick = 2 -- the first one is Wren
			end
			bring(list[nextPick])
		end
	end
	local due = L.linesDue(bar / barMax, said)
	while said < due do
		said += 1
		local line = C.BOSS.lines[said]
		speak(line.who, line.text)
	end
	return bar <= 0 or now - startedAt >= C.BOSS.limit
end

local function onDied(id: number)
	local b = bodies[id]
	if b == nil then
		return
	end
	bodies[id] = nil
	if b.def.die then
		speak(b.def.name, b.def.die)
	end
	if mode == "husk" and not downed[b.def.name] then
		downed[b.def.name] = true
		felled += 1
		fx:FireAllClients("fell", b.root.Position)
	elseif mode == "boss" then
		setBar(bar + C.BOSS.killHeal)
	end
end

------------------------------------------------------------------------------------------------ powers

local function blast(at: Vector3, radius: number, damage: number)
	local d = deps :: Deps
	for _, h in d.getAlive() do
		local b = bodies[h.id]
		if b and (h.root.Position - at).Magnitude <= radius then
			d.damageNpc(h.id, damage, nil)
		end
	end
end

local function onPower(player: Player, name: any)
	local d = deps
	if d == nil or mode ~= "boss" or player:GetAttribute(C.ATTRIBUTE) ~= "boss" then
		return
	end
	local root = rootOf(player)
	local now = os.clock()
	local mine = lastPower[player]
	if mine == nil then
		mine = {}
		lastPower[player] = mine
	end
	if root == nil or not L.ready(name, now, mine[name]) then
		return
	end
	mine[name] = now
	local p = C.POWERS[name]
	if name == "leap" then
		d.excuse(player, 2)
		local my = token
		task.delay(p.air or 1, function()
			local r = rootOf(player)
			if token == my and r then
				fx:FireAllClients("land", r.Position)
				blast(r.Position, p.radius, p.damage)
			end
		end)
		return
	end
	fx:FireAllClients(name, root.Position)
	blast(root.Position, p.radius, p.damage)
	if p.heal then
		setBar(bar + p.heal)
	end
end

------------------------------------------------------------------------------------------------ lifecycle

function TurnedService.setDeps(d: Deps)
	deps = d
	d.npcDied.connect(onDied)
	d.addDamageFilter(function(player: Player, amount: number): number
		local state = player:GetAttribute(C.ATTRIBUTE)
		if state == "boss" then
			return 0 -- the bar is what dies
		elseif state == "husk" then
			local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			return L.huskDamage(if h then h.Health else 0, amount)
		end
		return amount
	end)
end

function TurnedService.init()
	local f = Instance.new("Folder")
	f.Name = C.FOLDER
	f:SetAttribute("Active", false)
	f:SetAttribute("BossHealth", 1)
	local power = Instance.new("RemoteEvent")
	power.Name = "Power"
	power.OnServerEvent:Connect(onPower)
	power.Parent = f
	local e = Instance.new("RemoteEvent")
	e.Name = "Fx"
	e.Parent = f
	f.Parent = ReplicatedStorage
	folder, fx = f, e
	Players.PlayerRemoving:Connect(function(p: Player)
		lastPower[p] = nil
	end)
end

function TurnedService.start() end

return TurnedService
