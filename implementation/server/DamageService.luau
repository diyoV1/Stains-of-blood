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
--
-- D-039 attack types (def.ATTACK): "bullet" (one ray / pellets, unchanged), "beam" (a ray that passes through up to
-- PIERCE zombies), "melee" (a cone around the aim: up to MELEE_MAX_TARGETS zombies within MELEE_RANGE, line of sight
-- needed) and "explosive" (a rocket: the ray finds the impact, the blast goes off distance / PROJECTILE_SPEED later and
-- hurts every zombie inside EXPLOSION_RADIUS with line of sight to the centre; never hurts players). Every damaged zombie
-- goes through the same applyHit -> NPCService.damage -> ZombieDamaged path, so points work for every type.
-- D-045 "chain" (Arc Caster): a bullet ray; the zombie it hits passes the bolt on to up to CHAIN_JUMPS more zombies
-- (nearest within CHAIN_RADIUS of the last victim, line of sight needed), each at CHAIN_FALLOFF x the previous damage.
-- Every client draws the arc from the ChainFx remote (shooter, points).
-- D-043 damage modifier hook (PowerupService: Deathtouch turns any player damage into a kill; set by Main).

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared:WaitForChild("Signal"))
local WeaponMath = require(Shared:WaitForChild("WeaponMath"))
local CamoStyle = require(Shared:WaitForChild("CamoStyle")) -- 2026-12-06 camo kill bursts
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local HitRewind = require(script.Parent:WaitForChild("HitRewind")) -- D-135

export type ShotResult = {
	kind: string, -- "zombie" | "player" (D-090 PvP) | "world" | "none"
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
-- D-097: called (async) when a validated shot hits the world, not a zombie: (shooter, instance hit, position).
local worldHitHook: ((player: Player, instance: Instance, position: Vector3) -> ())? = nil
function DamageService.setWorldHitHook(fn: ((player: Player, instance: Instance, position: Vector3) -> ())?)
	worldHitHook = fn
end

local initialised = false
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
local hitConfirm: RemoteEvent? = nil
local weaponFx: UnreliableRemoteEvent? = nil
local explosionFx: RemoteEvent? = nil -- D-039: (shooterOrNil, origin, impact, flightSeconds, radius) to every client
local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude
losParams.IgnoreWater = true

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
	-- 2026-12-05 (owner): shots go through a window's invisible player blocker, so a zombie tearing the boards can be
	-- shot from inside (the boards themselves are made non-queryable by BarricadeService).
	if not PhysicsService:IsCollisionGroupRegistered("PlayerBlocker") then
		PhysicsService:RegisterCollisionGroup("PlayerBlocker")
	end
	PhysicsService:CollisionGroupSetCollidable(RAY_GROUP, "PlayerBlocker", false)
	rayParams.CollisionGroup = RAY_GROUP
end

function DamageService.start() end

-- D-090 PvP (deathmatch): with a hook set, bullet rays ignore only the shooter's own character and a hit on another
-- player's character goes to the hook, which applies the damage and returns the HitConfirm kind
-- ("hit"/"head"/"kill"/"headkill") or nil when nothing was applied. Without a hook (zombie modes) players are never hit.
export type PlayerHitHook = (
	shooter: Player,
	victim: Player,
	def: any,
	distance: number,
	partName: string,
	hitPos: Vector3
) -> string?
local playerHitHook: PlayerHitHook? = nil
function DamageService.setPlayerHitHook(fn: PlayerHitHook?)
	playerHitHook = fn
end

-- Headshot stagger hook (set by Main: ZombieAIService.stagger with the ZombieFxConfig values). Kept as a hook so
-- DamageService does not depend on ZombieAIService.
local staggerHook: ((zombieId: number) -> ())? = nil
function DamageService.setStaggerHook(hook: ((zombieId: number) -> ())?)
	staggerHook = hook
end

-- D-043: (player, zombieId, damage) -> damage. Used for Deathtouch (insta-kill). nil = unchanged.
local damageModifier: ((player: Player, zombieId: number, damage: number) -> number)? = nil
function DamageService.setDamageModifier(fn: ((player: Player, zombieId: number, damage: number) -> number)?)
	damageModifier = fn
end

-- Called by WeaponService.init once it has created the remotes.
local chainFx: RemoteEvent? = nil
function DamageService.bindRemotes(
	confirm: RemoteEvent,
	fx: UnreliableRemoteEvent,
	explosion: RemoteEvent?,
	chain: RemoteEvent?
)
	hitConfirm = confirm
	weaponFx = fx
	explosionFx = explosion
	chainFx = chain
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

-- Applies `damage` to one zombie and publishes everything that follows a hit. D-020 / run item 8: the last hit's
-- direction / distance / location / class go on the model BEFORE the damage so a kill's Dead attribute arrives after them
-- (cosmetic only: the kill is decided by NPCService). Returns (applied damage, killed, HitConfirm kind).
local function applyHit(
	player: Player,
	def: any,
	model: Model?,
	zombieId: number,
	location: string,
	damage: number,
	hitPos: Vector3,
	dir: Vector3,
	distance: number,
	partName: string,
	shotId: number,
	damageType: string,
	hitClass: string
): (number, boolean, string)
	if model then
		model:SetAttribute("HitDir", dir)
		model:SetAttribute("HitHead", location == "head")
		model:SetAttribute("HitLoc", location) -- run item 8: "legs" -> limp; class -> stagger / knockback
		model:SetAttribute("HitPos", hitPos) -- run item 8: exact blood spray point
		model:SetAttribute("HitPart", partName) -- which hitbox (limp picks the leg)
		model:SetAttribute("HitClass", hitClass)
		model:SetAttribute("HitDist", distance)
		model:SetAttribute("HitCount", ((model:GetAttribute("HitCount") :: number?) or 0) + 1)
		model:SetAttribute("HitCamo", CamoStyle.mastery(player, def.id)) -- 2026-12-06 camo kill burst (CamoKillFx)
	end
	if damageModifier then
		local modified = damageModifier(player, zombieId, damage)
		if type(modified) == "number" and modified == modified and modified >= 0 then
			damage = modified
		end
	end
	local healthBefore = NPCService.getHealth(zombieId)
	local applied = if healthBefore then math.min(damage, healthBefore) else damage
	local killed = NPCService.damage(zombieId, damage, player)
	if not killed and location == "head" and staggerHook then
		staggerHook(zombieId)
	end
	DamageService.ZombieDamaged.fire({
		attacker = player,
		zombieId = zombieId,
		weaponId = def.id,
		shotId = shotId,
		amount = applied,
		hitLocation = location,
		damageType = damageType,
		killed = killed,
		position = hitPos,
		distance = distance,
	} :: DamageInfo)
	return applied, killed, WeaponMath.hitKind(location, killed)
end

-- One ray of a shot (a bullet or one pellet). `quiet` = a pellet after the first few: no FX relay, no HitConfirm (the
-- caller sends one combined confirm). Returns the result and the HitConfirm kind ("hit"/"head"/"kill"/"headkill" or nil).
local lastZombieModel: Model? = nil -- the zombie model the last resolveRay hit (Punch Rounds skips it on the next cast)

local function resolveRay(
	player: Player,
	def: any,
	origin: Vector3,
	dir: Vector3,
	shotId: number,
	confirmNow: boolean,
	relay: boolean,
	travelled: number?, -- Punch Rounds: distance already flown before `origin` (falloff and range)
	scale: number? -- Punch Rounds: damage multiplier for a zombie behind the first
): (ShotResult, string?)
	local before = travelled or 0
	lastZombieModel = nil
	local result = Workspace:Raycast(origin, dir * math.max(0, def.MAX_RANGE - before), rayParams)
	-- D-135 PvP: no body in the way right now? Try where the shooter saw everyone.
	local seen = playerHitHook
	if seen then
		local unit = dir.Unit
		local hitsBody = result ~= nil
			and result.Instance:FindFirstAncestorWhichIsA("Model") ~= nil
			and Players:GetPlayerFromCharacter(result.Instance:FindFirstAncestorWhichIsA("Model")) ~= nil
		if not hitsBody then
			local reach = if result then result.Distance else def.MAX_RANGE - before
			local victim, partName, dist = HitRewind.test(player, origin, unit, reach)
			if victim then
				local at = origin + unit * dist
				local kind = seen(player, victim, def, before + dist, partName, at)
				if kind then
					if hitConfirm and confirmNow then
						hitConfirm:FireClient(player, shotId, kind)
					end
					if relay then
						relayFx(player, def, origin, at, SURFACE_ZOMBIE)
					end
					return {
						kind = "player",
						position = at,
						distance = dist,
						zombieId = nil,
						location = WeaponMath.locationOf(partName),
						damage = 0,
						killed = kind == "kill" or kind == "headkill",
					},
						kind
				end
			end
		end
	end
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
	local pvp = playerHitHook
	if zombieId == nil and pvp then
		-- D-102: the owning character, not the nearest Model (a held gun is a Model inside the character), and an
		-- accessory (hat, hair) counts as the body part it is attached to (its part is named "Handle").
		local victim: Player? = nil
		local node: Instance? = result.Instance.Parent
		while node and node ~= Workspace do
			local owner = if node:IsA("Model") then Players:GetPlayerFromCharacter(node) else nil
			if owner then
				victim = owner
				break
			end
			node = node.Parent
		end
		local partName = result.Instance.Name
		local accessory = result.Instance:FindFirstAncestorOfClass("Accessory")
		if accessory then
			local weld = result.Instance:FindFirstChildWhichIsA("JointInstance")
			local j = weld :: JointInstance?
			local attached = if j then (if j.Part1 ~= result.Instance then j.Part1 else j.Part0) else nil
			partName = if attached then attached.Name else "Head"
		end
		if victim and victim ~= player then
			local kind = pvp(player, victim, def, result.Distance, partName, result.Position)
			local confirm = hitConfirm
			if kind and confirm and confirmNow then
				confirm:FireClient(player, shotId, kind)
			end
			if relay then
				relayFx(player, def, origin, result.Position, if kind then SURFACE_ZOMBIE else SURFACE_WORLD)
			end
			return {
				kind = "player",
				position = result.Position,
				distance = result.Distance,
				zombieId = nil,
				location = WeaponMath.locationOf(partName),
				damage = 0,
				killed = kind == "kill" or kind == "headkill",
			},
				kind
		end
	end
	if zombieId == nil then
		if relay then
			relayFx(player, def, origin, result.Position, SURFACE_WORLD)
		end
		local worldHook = worldHitHook
		if worldHook then
			task.spawn(worldHook, player, result.Instance, result.Position)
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
	local damage = WeaponMath.damageAt(def, before + result.Distance, location)
	if scale then
		damage = math.max(1, math.floor(damage * scale + 0.5))
	end
	local model = result.Instance:FindFirstAncestorOfClass("Model")
	lastZombieModel = model
	local applied, killed, kind = applyHit(
		player,
		def,
		model,
		zombieId,
		location,
		damage,
		result.Position,
		dir,
		result.Distance,
		result.Instance.Name,
		shotId,
		if def.ATTACK == "beam" then "beam" else "bullet",
		def.CLASS or "rifle"
	)
	local confirm = hitConfirm
	if confirm and confirmNow then
		confirm:FireClient(player, shotId, kind)
	end
	if relay then
		relayFx(player, def, origin, result.Position, SURFACE_ZOMBIE)
	end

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

local function noneResult(pos: Vector3, distance: number): ShotResult
	return {
		kind = "none",
		position = pos,
		distance = distance,
		zombieId = nil,
		location = nil,
		damage = 0,
		killed = false,
	}
end

local function sendCombined(player: Player, shotId: number, kinds: { string })
	local combined = WeaponMath.bestHitKind(kinds)
	local confirm = hitConfirm
	if confirm and combined then
		confirm:FireClient(player, shotId, combined)
	end
end

-- 2026-12-07 Punch Rounds (#4, research/weapons/attachments.md row 18): a bullet with PIERCE > 1 goes through up to
-- PIERCE zombies; each zombie behind the first takes PIERCE_DAMAGE_STEP times the one before ([ROBLOX] HYPOTHESIS).
-- A wall or a player stops it; one combined hit confirm per shot.
local PIERCE_DAMAGE_STEP = 0.75

local function resolvePiercing(player: Player, def: any, origin: Vector3, dir: Vector3, shotId: number): ShotResult
	local filter = rayParams.FilterDescendantsInstances
	local kinds: { string } = {}
	local first: ShotResult? = nil
	local from, travelled, scale = origin, 0, 1
	for _ = 1, math.max(1, math.floor(def.PIERCE)) do
		local r, kind = resolveRay(player, def, from, dir, shotId, false, true, travelled, scale)
		if kind then
			table.insert(kinds, kind)
		end
		if first == nil then
			first = r
		end
		local model = lastZombieModel
		if r.kind ~= "zombie" or model == nil then
			break
		end
		table.insert(filter, model)
		rayParams.FilterDescendantsInstances = filter
		travelled = r.distance
		from = r.position
		scale *= PIERCE_DAMAGE_STEP
	end
	sendCombined(player, shotId, kinds)
	return first :: ShotResult
end

-- World-only line of sight (characters, zombies and corpses never block).
local function clearLine(from: Vector3, to: Vector3): boolean
	local ignore = characters()
	for _, name in { "Zombies", "LocalZombieFx" } do
		local f = Workspace:FindFirstChild(name)
		if f then
			table.insert(ignore, f)
		end
	end
	losParams.FilterDescendantsInstances = ignore
	losParams.CollisionGroup = RAY_GROUP
	return Workspace:Raycast(from, to - from, losParams) == nil
end

-- D-039 beam: the ray keeps going through up to PIERCE zombies (each one hit once); a wall stops it.
local function resolveBeam(player: Player, def: any, origin: Vector3, dir: Vector3, shotId: number): ShotResult
	local ignore = characters()
	local from = origin
	local travelled = 0
	local kinds: { string } = {}
	local best: ShotResult? = nil
	local last = origin + dir * math.min(def.MAX_RANGE, def.FX_MAX_DIST)
	for _ = 1, math.max(1, def.PIERCE) do
		rayParams.FilterDescendantsInstances = ignore
		local remaining = def.MAX_RANGE - travelled
		if remaining <= 0 then
			break
		end
		local result = Workspace:Raycast(from, dir * remaining, rayParams)
		if result == nil then
			break
		end
		local zombieId = zombieOf(result.Instance)
		last = result.Position
		if zombieId == nil then
			break -- wall
		end
		local model = result.Instance:FindFirstAncestorOfClass("Model")
		local location = WeaponMath.locationOf(result.Instance.Name)
		local distance = travelled + result.Distance
		local damage = WeaponMath.damageAt(def, distance, location)
		local applied, killed, kind = applyHit(
			player,
			def,
			model,
			zombieId,
			location,
			damage,
			result.Position,
			dir,
			distance,
			result.Instance.Name,
			shotId,
			"beam",
			def.CLASS or "energy"
		)
		table.insert(kinds, kind)
		if best == nil then
			best = {
				kind = "zombie",
				position = result.Position,
				distance = distance,
				zombieId = zombieId,
				location = location,
				damage = applied,
				killed = killed,
			}
		end
		if model then
			table.insert(ignore, model)
		end
		travelled = distance
		from = result.Position
	end
	relayFx(player, def, origin, last, if best then SURFACE_ZOMBIE else SURFACE_WORLD)
	sendCombined(player, shotId, kinds)
	return best or noneResult(last, (last - origin).Magnitude)
end

-- D-039 melee: every living zombie whose root is inside the swing cone, nearest first, up to MELEE_MAX_TARGETS.
local function resolveMelee(player: Player, def: any, origin: Vector3, dir: Vector3, shotId: number): ShotResult
	local eye = { x = origin.X, y = origin.Y, z = origin.Z }
	local look = { x = dir.X, y = dir.Y, z = dir.Z }
	local candidates: { { handle: any, dist: number } } = {}
	for _, handle in NPCService.getAlive() do
		local pos = handle.root.Position
		if WeaponMath.inMeleeArc(def, eye, look, { x = pos.X, y = pos.Y, z = pos.Z }) then
			table.insert(candidates, { handle = handle, dist = (pos - origin).Magnitude })
		end
	end
	table.sort(candidates, function(a, b)
		return a.dist < b.dist
	end)
	local kinds: { string } = {}
	local best: ShotResult? = nil
	local hits = 0
	for _, c in candidates do
		if hits >= def.MELEE_MAX_TARGETS then
			break
		end
		local pos = c.handle.root.Position
		if not clearLine(origin, pos) then
			continue
		end
		hits += 1
		local swing = (pos - origin)
		local swingDir = if swing.Magnitude > 1e-3 then swing.Unit else dir
		local applied, killed, kind = applyHit(
			player,
			def,
			c.handle.model,
			c.handle.id,
			"torso_upper",
			def.DAMAGE,
			pos,
			swingDir,
			c.dist,
			"Hitbox_Torso",
			shotId,
			"melee",
			"melee"
		)
		table.insert(kinds, kind)
		if best == nil then
			best = {
				kind = "zombie",
				position = pos,
				distance = c.dist,
				zombieId = c.handle.id,
				location = "torso_upper",
				damage = applied,
				killed = killed,
			}
		end
	end
	sendCombined(player, shotId, kinds)
	return best or noneResult(origin + dir * def.MELEE_RANGE, def.MELEE_RANGE)
end

-- D-039 explosion at `center`: damage falls off with distance; zombies behind walls are safe. Players are never hurt.
-- Public so other systems (boss, traps) can reuse it with their own def-like table.
-- Gap step 22 (2026-12-05): told about every blast hit on a zombie (Main wires CrawlerService): id, blast centre,
-- damage dealt and the zombie's health before the hit.
type BlastHook = (id: number, center: Vector3, damage: number, healthBefore: number) -> ()
local blastHook: BlastHook? = nil
function DamageService.setBlastHook(fn: BlastHook?)
	blastHook = fn
end

function DamageService.explode(player: Player?, def: any, center: Vector3, shotId: number): { string }
	local kinds: { string } = {}
	for _, handle in NPCService.getAlive() do
		local pos = handle.root.Position
		local dist = (pos - center).Magnitude
		local damage = WeaponMath.explosionDamage(def, dist)
		if damage <= 0 or not clearLine(center + Vector3.new(0, 0.5, 0), pos) then
			continue
		end
		local push = pos - center
		local pushDir = if push.Magnitude > 1e-3 then push.Unit else Vector3.yAxis
		local healthBefore = NPCService.getHealth(handle.id) or 0
		local hook = blastHook
		if hook then
			task.defer(hook, handle.id, center, damage, healthBefore)
		end
		if player and player.Parent then
			local _, _, kind = applyHit(
				player,
				def,
				handle.model,
				handle.id,
				"torso_upper",
				damage,
				pos,
				pushDir,
				-- knockback distance: scaled so the blast edge = no shove (HitReactionLogic.KNOCK_RANGE)
				dist / math.max(1, def.EXPLOSION_RADIUS) * 8,
				"Hitbox_Torso",
				shotId,
				"explosive",
				"explosive"
			)
			table.insert(kinds, kind)
		else
			NPCService.damage(handle.id, damage, nil)
		end
	end
	return kinds
end

-- Tells every client to draw a rocket flying origin -> impact for `flight` seconds and then the blast.
function DamageService.broadcastExplosion(
	shooter: Player?,
	origin: Vector3,
	impact: Vector3,
	flight: number,
	radius: number
)
	local remote = explosionFx
	if remote then
		remote:FireAllClients(shooter, origin, impact, flight, radius)
	end
end

-- D-045 chain: one bullet ray, then the arc jumps on from the victim. HitConfirm carries the best kind of the whole bolt.
local function resolveChain(player: Player, def: any, origin: Vector3, dir: Vector3, shotId: number): ShotResult
	local first, firstKind = resolveRay(player, def, origin, dir, shotId, false, true)
	local points: { Vector3 } = { first.position }
	local kinds: { string } = {}
	if firstKind then
		table.insert(kinds, firstKind)
	end
	if first.kind == "zombie" and first.zombieId then
		local startHandle = NPCService.getHandle(first.zombieId)
		local start = if startHandle then startHandle.root.Position else first.position
		local candidates: { WeaponMath.ChainCandidate } = {}
		local byId: { [number]: any } = {}
		for _, handle in NPCService.getAlive() do
			if handle.id ~= first.zombieId then
				local p = handle.root.Position
				table.insert(candidates, { id = handle.id, pos = { x = p.X, y = p.Y, z = p.Z } })
				byId[handle.id] = handle
			end
		end
		local order = WeaponMath.chainTargets(
			{ x = start.X, y = start.Y, z = start.Z },
			candidates,
			def.CHAIN_RADIUS,
			def.CHAIN_JUMPS
		)
		local from = start
		for k, id in order do
			local handle = byId[id]
			local pos = handle.root.Position
			if not clearLine(from, pos) then
				break -- a wall stops the arc
			end
			local step = pos - from
			local _, _, kind = applyHit(
				player,
				def,
				handle.model,
				id,
				"torso_upper",
				WeaponMath.chainDamage(def, k),
				pos,
				if step.Magnitude > 1e-3 then step.Unit else dir,
				first.distance + (pos - start).Magnitude,
				"Hitbox_Torso",
				shotId,
				"chain",
				"energy"
			)
			table.insert(kinds, kind)
			table.insert(points, pos)
			from = pos
		end
	end
	sendCombined(player, shotId, kinds)
	local remote = chainFx
	if remote and first.kind ~= "none" then
		remote:FireAllClients(player, origin, points)
	end
	return first
end

-- D-039 explosive: ray to the impact (zombies stop the rocket too), then the blast after the flight time.
local function resolveExplosive(player: Player, def: any, origin: Vector3, dir: Vector3, shotId: number): ShotResult
	local result = Workspace:Raycast(origin, dir * def.MAX_RANGE, rayParams)
	local impact = if result then result.Position else origin + dir * def.MAX_RANGE
	local distance = (impact - origin).Magnitude
	local worldHook = worldHitHook
	if result and worldHook and zombieOf(result.Instance) == nil then
		task.spawn(worldHook, player, result.Instance, result.Position)
	end
	local flight = WeaponMath.rocketFlightTime(def, distance)
	-- back off a little from the wall so the line-of-sight checks start in open air
	local center = if result then impact + result.Normal * 0.6 else impact
	DamageService.broadcastExplosion(player, origin, center, flight, def.EXPLOSION_RADIUS)
	task.delay(flight, function()
		if not player.Parent then
			return
		end
		sendCombined(player, shotId, DamageService.explode(player, def, center, shotId))
	end)
	return noneResult(impact, distance)
end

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
	if playerHitHook then
		rayParams.FilterDescendantsInstances = if player.Character then { player.Character } else {}
	else
		rayParams.FilterDescendantsInstances = characters()
	end
	local attack = def.ATTACK or "bullet"
	if attack == "melee" then
		return resolveMelee(player, def, origin, dir, shotId)
	elseif attack == "beam" then
		return resolveBeam(player, def, origin, dir, shotId)
	elseif attack == "explosive" then
		return resolveExplosive(player, def, origin, dir, shotId)
	elseif attack == "chain" then
		return resolveChain(player, def, origin, dir, shotId)
	end
	local pellets = math.max(1, math.floor(def.PELLETS or 1))
	if pellets == 1 then
		if (def.PIERCE or 1) > 1 and playerHitHook == nil then
			return resolvePiercing(player, def, origin, dir, shotId) -- Punch Rounds (zombies only, not PvP)
		end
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
	sendCombined(player, shotId, kinds)
	return best :: ShotResult
end

return DamageService
