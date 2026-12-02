--!strict
-- DamageService (server): hitscan resolution for validated shots (architecture/weapons.md sections 2, 3, 5; D-015 APPROVED).
-- WeaponService has already validated and rate-limited the shot; this module raycasts, finds the zombie and hit location,
-- computes damage (WeaponMath), applies it through NPCService.damage, tells the shooter (HitConfirm) and the other players
-- (WeaponFx, unreliable), and fires ZombieDamaged for the future EconomyService (no points are awarded here).
-- Dependency order: NPCService -> DamageService -> WeaponService. Server only.
--
-- Ray rules: excludes every player character (no friendly fire, no shooting yourself) and uses the "WeaponRay" collision group,
-- which is not collidable with "ZombieCorpses", so corpses never absorb shots. Parts with CanQuery = false are ignored by the
-- engine. Lag compensation v1 = none (live zombie positions); the client's claim is only compared by WeaponService.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared:WaitForChild("Signal"))
local WeaponMath = require(Shared:WaitForChild("WeaponMath"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))

export type ShotResult = {
	kind: string, -- "zombie" | "world" | "none"
	position: Vector3, -- hit point (or the ray end for "none")
	distance: number,
	zombieId: number?,
	location: string?,
	damage: number,
	killed: boolean,
}

export type DamageInfo = {
	attacker: Player,
	zombieId: number,
	weaponId: string,
	shotId: number,
	amount: number,
	hitLocation: string,
	damageType: string,
	killed: boolean,
	position: Vector3,
	distance: number,
}

local RAY_GROUP = "WeaponRay"
local CORPSE_GROUP = "ZombieCorpses"
local SURFACE_WORLD, SURFACE_ZOMBIE, SURFACE_NONE = 0, 1, 2

local DamageService = {}
-- Fired as (info: DamageInfo) for every hit that damaged a zombie. EconomyService subscribes later.
DamageService.ZombieDamaged = Signal.new()

local initialised = false
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
local hitConfirm: RemoteEvent? = nil
local weaponFx: UnreliableRemoteEvent? = nil

local function characters(): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

-- The zombie id of the model a hit part belongs to, if it is a living zombie.
local function zombieOf(part: Instance): number?
	local model = part:FindFirstAncestorOfClass("Model")
	if model == nil then
		return nil
	end
	local id = model:GetAttribute("ZombieId")
	if type(id) == "number" and NPCService.isAlive(id) then
		return id
	end
	return nil
end

function DamageService.init()
	if initialised then
		return
	end
	initialised = true
	if not PhysicsService:IsCollisionGroupRegistered(RAY_GROUP) then
		PhysicsService:RegisterCollisionGroup(RAY_GROUP)
	end
	if not PhysicsService:IsCollisionGroupRegistered(CORPSE_GROUP) then
		PhysicsService:RegisterCollisionGroup(CORPSE_GROUP) -- NPCService.init does this too; both are idempotent
	end
	PhysicsService:CollisionGroupSetCollidable(RAY_GROUP, CORPSE_GROUP, false)
	rayParams.CollisionGroup = RAY_GROUP
end

function DamageService.start() end

-- Headshot stagger hook (set by Main: ZombieAIService.stagger with the ZombieFxConfig values). Kept as a hook so
-- DamageService does not depend on ZombieAIService.
local staggerHook: ((zombieId: number) -> ())? = nil
function DamageService.setStaggerHook(hook: ((zombieId: number) -> ())?)
	staggerHook = hook
end

-- Called by WeaponService.init once it has created the remotes.
function DamageService.bindRemotes(confirm: RemoteEvent, fx: UnreliableRemoteEvent)
	hitConfirm = confirm
	weaponFx = fx
end

-- Sends the cosmetic shot to every other player within def.FX_MAX_DIST of the shot origin.
local function relayFx(shooter: Player, def: any, origin: Vector3, hitPos: Vector3, surface: number)
	local remote = weaponFx
	if remote == nil then
		return
	end
	for _, other in Players:GetPlayers() do
		if other ~= shooter then
			local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and (root.Position - origin).Magnitude <= def.FX_MAX_DIST then
				remote:FireClient(other, shooter, origin, hitPos, surface)
			end
		end
	end
end

-- One ray of a shot (a bullet or one pellet). `quiet` = a pellet after the first few: no FX relay, no HitConfirm (the
-- caller sends one combined confirm). Returns the result and the HitConfirm kind ("hit"/"head"/"kill"/"headkill" or nil).
local function resolveRay(
	player: Player,
	def: any,
	origin: Vector3,
	dir: Vector3,
	shotId: number,
	confirmNow: boolean,
	relay: boolean
): (ShotResult, string?)
	local result = Workspace:Raycast(origin, dir * def.MAX_RANGE, rayParams)
	if result == nil then
		local endPos = origin + dir * math.min(def.MAX_RANGE, def.FX_MAX_DIST)
		if relay then
			relayFx(player, def, origin, endPos, SURFACE_NONE)
		end
		return {
			kind = "none",
			position = endPos,
			distance = def.MAX_RANGE,
			zombieId = nil,
			location = nil,
			damage = 0,
			killed = false,
		},
			nil
	end

	local zombieId = zombieOf(result.Instance)
	if zombieId == nil then
		if relay then
			relayFx(player, def, origin, result.Position, SURFACE_WORLD)
		end
		return {
			kind = "world",
			position = result.Position,
			distance = result.Distance,
			zombieId = nil,
			location = nil,
			damage = 0,
			killed = false,
		},
			nil
	end

	local location = WeaponMath.locationOf(result.Instance.Name)
	local damage = WeaponMath.damageAt(def, result.Distance, location)

	-- D-020: the last hit's direction / distance / headshot flag for the clients' flinch, stagger and death ragdoll. Written
	-- BEFORE the damage so a kill's Dead attribute arrives after them. Cosmetic only: the kill is decided below.
	local model = result.Instance:FindFirstAncestorOfClass("Model")
	if model then
		model:SetAttribute("HitDir", dir)
		model:SetAttribute("HitHead", location == "head")
		model:SetAttribute("HitLoc", location) -- run item 8: "legs" -> limp; class -> stagger / knockback
		model:SetAttribute("HitPos", result.Position) -- run item 8: exact blood spray point
		model:SetAttribute("HitPart", result.Instance.Name) -- which hitbox (limp picks the leg)
		model:SetAttribute("HitClass", def.CLASS or "rifle")
		model:SetAttribute("HitDist", result.Distance)
		model:SetAttribute("HitCount", ((model:GetAttribute("HitCount") :: number?) or 0) + 1)
	end
	local healthBefore = NPCService.getHealth(zombieId)
	local applied = if healthBefore then math.min(damage, healthBefore) else damage
	local killed = NPCService.damage(zombieId, damage, player)
	if not killed and location == "head" and staggerHook then
		staggerHook(zombieId)
	end

	local kind = WeaponMath.hitKind(location, killed)
	local confirm = hitConfirm
	if confirm and confirmNow then
		confirm:FireClient(player, shotId, kind)
	end
	if relay then
		relayFx(player, def, origin, result.Position, SURFACE_ZOMBIE)
	end

	DamageService.ZombieDamaged.fire({
		attacker = player,
		zombieId = zombieId,
		weaponId = def.id,
		shotId = shotId,
		amount = applied,
		hitLocation = location,
		damageType = "bullet",
		killed = killed,
		position = result.Position,
		distance = result.Distance,
	} :: DamageInfo)

	return {
		kind = "zombie",
		position = result.Position,
		distance = result.Distance,
		zombieId = zombieId,
		location = location,
		damage = applied,
		killed = killed,
	},
		kind
end

local PELLET_RELAY = 3 -- pellets whose tracers / impacts are relayed to other players

-- Resolves one already-validated shot. origin / dir are checked finite and unit by the caller. Never errors on a bad hit.
-- Shotguns (def.PELLETS > 1, run item 4): every pellet is its own ray along WeaponMath.pelletDirs(dir, def, shotId) — the
-- same directions the client drew — and one combined HitConfirm (best kind) goes back. Each pellet that damages a zombie is
-- a ZombieDamaged event (+10 per damaging pellet like any hit; only the killing pellet pays the kill).
function DamageService.resolveShot(
	player: Player,
	def: any,
	origin: Vector3,
	dir: Vector3,
	shotId: number,
	_claim: number?
): ShotResult
	rayParams.FilterDescendantsInstances = characters()
	local pellets = math.max(1, math.floor(def.PELLETS or 1))
	if pellets == 1 then
		return (resolveRay(player, def, origin, dir, shotId, true, true))
	end
	local dirs = WeaponMath.pelletDirs({ x = dir.X, y = dir.Y, z = dir.Z }, def, shotId)
	local best: ShotResult? = nil
	local kinds: { string } = {}
	for i, d in dirs do
		local r, kind = resolveRay(player, def, origin, Vector3.new(d.x, d.y, d.z), shotId, false, i <= PELLET_RELAY)
		if kind then
			table.insert(kinds, kind)
		end
		if best == nil or (r.kind == "zombie" and (best.kind ~= "zombie" or r.killed)) then
			best = r
		end
	end
	local combined = WeaponMath.bestHitKind(kinds)
	local confirm = hitConfirm
	if confirm and combined then
		confirm:FireClient(player, shotId, combined)
	end
	return best :: ShotResult
end

return DamageService
