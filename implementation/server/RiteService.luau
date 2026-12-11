--!strict
-- RiteService (server, gap step 15, owner go 2026-12-05): Forge rites (RiteConfig for the numbers and sources).
--   * Re-forge: ArmoryService calls RiteService.reforge(player, weaponId) when a FORGED gun is put in the Blood Forge
--     and RiteConfig.REPACK_COST was paid -> Player attribute "Rite_<weaponId>" = a new random rite.
--   * Trigger: every damaging hit (DamageService.ZombieDamaged, not melee) from a gun with a rite rolls its chance,
--     respecting the per-player and global cooldowns; the killing hit counts too (BO3 `occurs_on_death`).
--   * Effects (each kill gives the shooter normal body-kill points, EconomyService.awardKill):
--       ember: zombies around the hit burn — EMBER_TICKS ticks of health x EMBER_SHARE every EMBER_TICK_TIME;
--       storm: lightning jumps from the hit zombie to up to STORM_ARCS more within range, killing each;
--       gale:  a blast kills and flings up to GALE_MAX zombies around the hit.
--       spirit: a ghost gun floats over the spot and shoots the dead; thrall: the zombie turns on the others (D-137).
--     Visuals are server-made neon parts / flames (seen by everyone), removed after a moment.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Rite = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RiteConfig"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ZombieAIService = require(script.Parent:WaitForChild("ZombieAIService"))

local L = Rite.logic

local RiteService = {}

local rng = Random.new()
local lastMine: { [Player]: { [string]: number } } = {}
local lastAny: { [string]: number } = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- Damages a zombie for the shooter; a kill pays kill points (NPCService.damage alone pays nothing).
-- D-137: a boss only ever loses BOSS_SHARE of its health per hit (Storm used to kill it outright).
local function hurt(player: Player, id: number, amount: number)
	local handle = NPCService.getHandle(id)
	if handle and handle.model:GetAttribute("Boss") then
		local _, max = NPCService.getHealth(id)
		amount = math.min(amount, (max or amount) * Rite.BOSS_SHARE)
	end
	if NPCService.damage(id, amount, player) then
		EconomyService.awardKill(player)
	end
end

local function zombiesNear(center: Vector3, radius: number): { NPCService.ZombieHandle }
	local out = {}
	for _, h in NPCService.getAlive() do
		if (h.root.Position - center).Magnitude <= radius then
			table.insert(out, h)
		end
	end
	table.sort(out, function(a, b)
		return (a.root.Position - center).Magnitude < (b.root.Position - center).Magnitude
	end)
	return out
end

local function flash(at: Vector3, size: number, color: Color3, life: number)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.45
	p.Size = Vector3.one * size
	p.CFrame = CFrame.new(at)
	p.Parent = Workspace
	Debris:AddItem(p, life)
end

local function bolt(a: Vector3, b: Vector3, color: Color3)
	local d = (b - a).Magnitude
	if d < 0.1 then
		return
	end
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = Vector3.new(0.18, 0.18, d)
	p.CFrame = CFrame.lookAt((a + b) / 2, b)
	p.Parent = Workspace
	Debris:AddItem(p, 0.25)
end

local function ember(player: Player, rite: Rite.Rite, at: Vector3)
	flash(at, rite.radius * 2, rgb(rite.color), 0.3)
	for _, h in zombiesNear(at, rite.radius) do
		local id = h.id
		local health = NPCService.getHealth(id) or 0
		local tick = math.max(1, health * Rite.EMBER_SHARE)
		local fire = Instance.new("Fire")
		fire.Size = 4
		fire.Heat = 6
		fire.Parent = h.root
		Debris:AddItem(fire, Rite.EMBER_TICKS * Rite.EMBER_TICK_TIME)
		task.spawn(function()
			for _ = 1, Rite.EMBER_TICKS do
				if not NPCService.isAlive(id) then
					return
				end
				hurt(player, id, tick)
				task.wait(Rite.EMBER_TICK_TIME)
			end
		end)
	end
end

local function storm(player: Player, rite: Rite.Rite, firstId: number, at: Vector3)
	local color = rgb(rite.color)
	local hit: { [number]: boolean } = { [firstId] = true }
	local from = at
	if NPCService.isAlive(firstId) then
		local health = NPCService.getHealth(firstId) or 1e6
		hurt(player, firstId, health + 1)
	end
	for _ = 1, Rite.STORM_ARCS do
		local nextH: NPCService.ZombieHandle? = nil
		for _, h in zombiesNear(from, rite.radius) do
			if not hit[h.id] then
				nextH = h
				break
			end
		end
		if nextH == nil then
			break
		end
		local h = nextH :: NPCService.ZombieHandle
		hit[h.id] = true
		local to = h.root.Position
		bolt(from, to, color)
		local health = NPCService.getHealth(h.id) or 1e6
		hurt(player, h.id, health + 1)
		from = to
	end
end

local function gale(player: Player, rite: Rite.Rite, at: Vector3, origin: Vector3)
	flash(at, rite.radius * 2, rgb(rite.color), 0.35)
	local n = 0
	for _, h in zombiesNear(at, rite.radius) do
		if n >= Rite.GALE_MAX then
			break
		end
		n += 1
		local away = h.root.Position - origin
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
		h.root.AssemblyLinearVelocity = away * 60 + Vector3.new(0, 35, 0)
		local health = NPCService.getHealth(h.id) or 1e6
		hurt(player, h.id, health + 1)
	end
end

-- D-137 Spirit Rite: the ghost gun.
local function spirit(player: Player, rite: Rite.Rite, at: Vector3)
	local eye = at + Vector3.new(0, 4, 0)
	local gun = Instance.new("Part")
	gun.Name = "SpiritGun"
	gun.Anchored = true
	gun.CanCollide = false
	gun.CanQuery = false
	gun.CanTouch = false
	gun.Material = Enum.Material.Neon
	gun.Color = rgb(rite.color)
	gun.Transparency = 0.35
	gun.Size = Vector3.new(0.35, 0.5, 2.6)
	gun.CFrame = CFrame.new(eye)
	local light = Instance.new("PointLight")
	light.Color = gun.Color
	light.Range = 14
	light.Parent = gun
	gun.Parent = Workspace
	Debris:AddItem(gun, Rite.SPIRIT_TIME + 1)
	task.spawn(function()
		local stop = os.clock() + Rite.SPIRIT_TIME
		while os.clock() < stop and player.Parent do
			local h = zombiesNear(eye, rite.radius)[1]
			if h then
				local to = h.root.Position
				gun.CFrame = CFrame.lookAt(eye + Vector3.new(0, math.sin(os.clock() * 3) * 0.3, 0), to)
				bolt(gun.Position, to, gun.Color)
				local _, max = NPCService.getHealth(h.id)
				hurt(player, h.id, (max or 100) * Rite.SPIRIT_SHARE)
			end
			task.wait(Rite.SPIRIT_EVERY)
		end
		gun:Destroy()
	end)
end

-- D-137 Thrall Rite: the zombie stands its ground, the dead come to it and it tears them down; then it dies.
local nextThrall = 900000 -- lure keys, far from the grenade ones
local function thrall(player: Player, rite: Rite.Rite, id: number)
	local handle = NPCService.getHandle(id)
	if handle == nil or not NPCService.isAlive(id) or handle.model:GetAttribute("Boss") then
		return
	end
	local glow = Instance.new("Highlight")
	glow.FillColor = rgb(rite.color)
	glow.FillTransparency = 0.4
	glow.OutlineColor = rgb(rite.color)
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = handle.model
	ZombieAIService.stun(id, Rite.THRALL_TIME, 0.05)
	nextThrall += 1
	local key = nextThrall
	ZombieAIService.addLure(key, handle.root.Position)
	task.spawn(function()
		local stop, kills = os.clock() + Rite.THRALL_TIME, 0
		while os.clock() < stop and kills < Rite.THRALL_KILLS and NPCService.isAlive(id) and player.Parent do
			for _, h in zombiesNear(handle.root.Position, rite.radius) do
				if h.id ~= id and not h.model:GetAttribute("Boss") then
					bolt(handle.root.Position, h.root.Position, glow.FillColor)
					hurt(player, h.id, (NPCService.getHealth(h.id) or 1e6) + 1)
					kills += 1
					break
				end
			end
			task.wait(Rite.THRALL_EVERY)
		end
		ZombieAIService.removeLure(key)
		glow:Destroy()
		if NPCService.isAlive(id) then
			hurt(player, id, (NPCService.getHealth(id) or 1e6) + 1)
		end
	end)
end

local function onDamaged(info: any)
	local player = info.attacker
	if typeof(player) ~= "Instance" or not player:IsA("Player") or info.damageType == "melee" then
		return
	end
	local riteId = player:GetAttribute(Rite.ATTRIBUTE_PREFIX .. tostring(info.weaponId))
	local rite = if type(riteId) == "string" then L.get(riteId) else nil
	if rite == nil then
		return
	end
	local now = os.clock()
	local mine = lastMine[player] or {}
	lastMine[player] = mine
	if not L.triggers(rite, rng:NextNumber(), now, mine[rite.id], lastAny[rite.id]) then
		return
	end
	mine[rite.id] = now
	lastAny[rite.id] = now
	local at = if typeof(info.position) == "Vector3" then info.position else nil
	if at == nil then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local origin = if root and root:IsA("BasePart") then root.Position else at
	if rite.id == "ember" then
		ember(player, rite, at)
	elseif rite.id == "storm" then
		storm(player, rite, info.zombieId, at)
	elseif rite.id == "gale" then
		gale(player, rite, at, origin)
	elseif rite.id == "spirit" then
		spirit(player, rite, at)
	elseif rite.id == "thrall" then
		-- the hit often kills: then the nearest one still standing turns instead
		local id = info.zombieId
		if not NPCService.isAlive(id) then
			local other = zombiesNear(at, rite.radius * 2)[1]
			id = if other then other.id else id
		end
		thrall(player, rite, id)
	end
end

-- Blood Forge re-forge of a forged gun (cost already paid). Returns the new rite's name.
function RiteService.reforge(player: Player, weaponId: string): string
	local key = Rite.ATTRIBUTE_PREFIX .. weaponId
	local current = player:GetAttribute(key)
	local id = L.pickNew(if type(current) == "string" then current else nil, rng:NextNumber())
	player:SetAttribute(key, id)
	local rite = L.get(id)
	print(string.format("[RiteService] %s's %s now has %s", player.Name, weaponId, id))
	return if rite then rite.name else id
end

-- New game: every rite is gone.
function RiteService.resetGame()
	for _, p in Players:GetPlayers() do
		for name in p:GetAttributes() do
			if string.sub(name, 1, #Rite.ATTRIBUTE_PREFIX) == Rite.ATTRIBUTE_PREFIX then
				p:SetAttribute(name, nil)
			end
		end
	end
	table.clear(lastMine)
	table.clear(lastAny)
end

function RiteService.init() end

function RiteService.start()
	DamageService.ZombieDamaged.connect(onDamaged)
	Players.PlayerRemoving:Connect(function(p)
		lastMine[p] = nil
	end)
end

return RiteService
