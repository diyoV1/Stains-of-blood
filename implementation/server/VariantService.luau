--!strict
-- VariantService (server, D-044): special zombie types (ZombieVariantConfig / ZombieVariantLogic).
--   * decorate(handle): SpawnService calls it for every regular horde spawn (hook set by Main) BEFORE the AI registers
--     the zombie, so ForceSprint / SpeedMult / DamageMult are read on registration. The boss (spawnSpecial) is never
--     decorated.
--   * A kill of a special zombie pays its bonusPoints to the killer on top of the normal kill points.
--   * Bloater: BURST_FUSE s after death it bursts: player damage through the damage hook (PlayerStateService.damage,
--     so a burst can down you), zombie damage without points, and the rocket blast effect for everyone.
-- Model attribute Variant = id (presentation: the client can colour / label it; the Highlight is added server-side).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
	local id = ZombieVariantLogic.pick(handle.round, ZombieVariantConfig, rng:NextNumber(), rng:NextNumber())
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

function VariantService.init()
	initialised = true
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
	end)
	NPCService.Died.connect(function(id: number, _source: any, position: Vector3)
		local handle = NPCService.getHandle(id)
		if handle and handle.model:GetAttribute("Variant") == "bloater" and typeof(position) == "Vector3" then
			task.delay(ZombieVariantConfig.BURST_FUSE, burst, position)
		end
	end)
end

return VariantService
