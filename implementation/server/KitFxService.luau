--!strict
-- KitFxService (server, D-122): the attachment effects that act on zombies.
--   * Cinder Rounds (fx "burn"): a damaging, non-lethal hit sets the zombie burning: BURN_FRACTION of the hit's damage
--     again, spread over BURN_TIME in BURN_TICK ticks. One burn per zombie (a new hit restarts it with the bigger share).
--     Burn ticks go straight to NPCService.damage: no hit points, no ZombieDamaged (so they never re-trigger anything);
--     a burn kill pays the normal kill points.
--   * Blind Light (fx "dazzle"): while a player holds a gun with it, zombies within DAZZLE_RANGE inside a
--     DAZZLE_CONE_DEG cone in front of the player's body are slowed (ZombieAIService.stagger) for DAZZLE_TIME.
-- The kit is read from the server-written kit attribute (WeaponKits.kitOf), never from the client.
-- Zombie maps only (Main.server registers it next to the AI).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Att = require(Shared:WaitForChild("AttachmentConfig"))
local WeaponKits = require(Shared:WaitForChild("WeaponKits"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local ZombieAIService = require(script.Parent:WaitForChild("ZombieAIService"))

local C, L = Att.config, Att.logic

local KitFxService = {}

local DAZZLE_SCAN = 0.2 -- seconds between glare checks

local burning: { [number]: { token: number, per: number } } = {}
local nextToken = 0
local started = false

local function kitHas(player: Player, weaponId: any, fx: string): boolean
	if type(weaponId) ~= "string" then
		return false
	end
	return L.withFx(WeaponKits.kitOf(player, weaponId), fx) ~= nil
end

local function burn(player: Player, id: number, amount: number)
	local ticks = math.max(1, math.floor(C.BURN_TIME / C.BURN_TICK + 0.5))
	local per = amount * C.BURN_FRACTION / ticks
	local cur = burning[id]
	if cur and cur.per >= per then
		return -- already burning at least as hard
	end
	nextToken += 1
	local token = nextToken
	burning[id] = { token = token, per = per }
	local handle: any = nil
	for _, h in NPCService.getAlive() do
		if h.id == id then
			handle = h
			break
		end
	end
	local fire: Fire? = nil
	if handle and handle.root then
		fire = handle.root:FindFirstChild("SoB_KitBurn") :: Fire?
		if fire == nil then
			local f = Instance.new("Fire")
			f.Name = "SoB_KitBurn"
			f.Size = 3
			f.Heat = 5
			f.Color = Color3.fromRGB(255, 120, 40)
			f.SecondaryColor = Color3.fromRGB(120, 20, 10)
			f.Parent = handle.root
			fire = f
		end
	end
	task.spawn(function()
		for _ = 1, ticks do
			task.wait(C.BURN_TICK)
			local b = burning[id]
			if b == nil or b.token ~= token or not NPCService.isAlive(id) then
				break
			end
			if NPCService.damage(id, per, player) and player.Parent then
				EconomyService.awardKill(player)
				break
			end
		end
		local b = burning[id]
		if b and b.token == token then
			burning[id] = nil
			if fire and fire.Parent then
				fire:Destroy()
			end
		end
	end)
end

local function onDamaged(info: any)
	local player = info.attacker
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return
	end
	if info.killed or info.damageType == "burn" or info.damageType == "melee" then
		return
	end
	if type(info.amount) ~= "number" or info.amount <= 0 or type(info.zombieId) ~= "number" then
		return
	end
	if kitHas(player, info.weaponId, "burn") then
		burn(player, info.zombieId, info.amount)
	end
end

local function dazzleStep()
	local lights: { { pos: Vector3, look: Vector3 } } = {}
	for _, player in Players:GetPlayers() do
		local state = player:GetAttribute("LifeState")
		if (state == nil or state == "Alive") and kitHas(player, player:GetAttribute("WeaponId"), "dazzle") then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local look = root.CFrame.LookVector
				table.insert(lights, { pos = root.Position, look = Vector3.new(look.X, 0, look.Z).Unit })
			end
		end
	end
	if #lights == 0 then
		return
	end
	local cosCone = math.cos(math.rad(C.DAZZLE_CONE_DEG))
	for _, h in NPCService.getAlive() do
		for _, l in lights do
			local d = h.root.Position - l.pos
			local flat = Vector3.new(d.X, 0, d.Z)
			local dist = d.Magnitude
			if dist <= C.DAZZLE_RANGE and flat.Magnitude > 0.1 and flat.Unit:Dot(l.look) >= cosCone then
				ZombieAIService.stagger(h.id, C.DAZZLE_TIME, C.DAZZLE_SLOW)
				break
			end
		end
	end
end

function KitFxService.init() end

function KitFxService.start()
	if started then
		return
	end
	started = true
	DamageService.ZombieDamaged.connect(onDamaged)
	task.spawn(function()
		while true do
			task.wait(DAZZLE_SCAN)
			local ok, err = pcall(dazzleStep)
			if not ok then
				warn("[KitFxService] dazzle: " .. tostring(err))
			end
		end
	end)
end

return KitFxService
