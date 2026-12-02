--!strict
-- WeaponService (server): per-player gun state, the FireWeapon / Reload remotes, ammo, reload timing, replicated attributes
-- and the third-person gun (architecture/weapons.md sections 2-5, 7; D-015 APPROVED). Dependency order: NPCService ->
-- DamageService -> WeaponService.
--
-- Remotes (ReplicatedStorage.WeaponRemotes, created in init):
--   FireWeapon  C->S reliable   (origin: Vector3, direction: Vector3, shotId: number, claim: number?)
--   Reload      C->S reliable   ()
--   HitConfirm  S->C reliable   (shotId: number, kind: string)         sent by DamageService
--   WeaponFx    S->C unreliable (shooter: Player, origin, hitPos, surface: number)   sent by DamageService
-- FireWeapon validation runs in the order of the spec table; the first failure rejects (counted and logged, never a kick).
-- Ammo is consumed once steps 1-9 passed, even if the origin / line-of-sight checks (10-11) fail, so a bad origin is no free retry.
--
-- Lag compensation v1 = measure only: when the client sent a claim (the zombie id its local ray hit) and the server ray did
-- not hit that zombie, a "claim miss" is counted. Stats are printed every STATS_INTERVAL seconds and available through
-- getClaimStats(). If the miss rate stays above LAGCOMP_TRIGGER_RATE at real-world ping, build the rewind (spec section 5).
--
-- Server-authoritative state is published as Player attributes: WeaponId, WeaponName, AmmoMag, AmmoMagMax, AmmoReserve,
-- Reloading. Client writes to attributes never replicate, so they cannot change the server state.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared:WaitForChild("Signal"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local WeaponMath = require(Shared:WaitForChild("WeaponMath"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local ThirdPersonGun = require(script.Parent:WaitForChild("ThirdPersonGun"))

type WeaponDef = WeaponConfig.WeaponDef

type State = {
	def: WeaponDef,
	mag: number,
	reserve: number,
	reloading: boolean,
	reloadEndsAt: number,
	reloadToken: number,
	bucket: WeaponMath.Bucket,
	lastShotId: number,
	lastReloadRequest: number,
	attached: ThirdPersonGun.Attached?,
}

type RejectInfo = { count: number, reasons: { [string]: number }, lastWarn: number }

local RELOAD_MIN_INTERVAL = 0.2 -- s between Reload requests (spec section 4)
local REJECT_WARN_INTERVAL = 5 -- s between reject warnings per player
local STATS_INTERVAL = 30 -- s between claim-miss summaries
local STATS_MIN_CLAIMS = 20 -- claims needed before the rate is judged
local ATTACH_WAIT = 5 -- s to wait for the character's arm when giving a gun on spawn

local WeaponService = {}
-- Fired as (player: Player, weaponId: string) after a gun was given / taken.
WeaponService.Given = Signal.new()
WeaponService.Taken = Signal.new()

local initialised = false
local started = false
local states: { [Player]: State } = {}
local lastShotIds: { [Player]: number } = {} -- survives take / give: the client's shot ids never restart
local rejects: { [Player]: RejectInfo } = {}
local connections: { RBXScriptConnection } = {}
local claims = 0
local claimMisses = 0
local lastStatsLog = 0
local fireRemote: RemoteEvent
local reloadRemote: RemoteEvent

---------------------------------------------------------------------------------------------------- helpers

local function recordReject(player: Player, reason: string)
	local info = rejects[player]
	if info == nil then
		info = { count = 0, reasons = {}, lastWarn = -math.huge }
		rejects[player] = info
	end
	local r = info :: RejectInfo
	r.count += 1
	r.reasons[reason] = (r.reasons[reason] or 0) + 1
	local now = os.clock()
	if now - r.lastWarn >= REJECT_WARN_INTERVAL then
		r.lastWarn = now
		local parts = {}
		for name, n in r.reasons do
			table.insert(parts, name .. "=" .. n)
		end
		table.sort(parts)
		warn(
			string.format(
				"[WeaponService] rejected %d shots/reloads from %s (%s)",
				r.count,
				player.Name,
				table.concat(parts, ", ")
			)
		)
	end
end

local function isAlive(player: Player): (boolean, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return false, nil
	end
	local life = player:GetAttribute("LifeState")
	if life ~= nil and life ~= "Alive" then
		return false, nil
	end
	return true, humanoid
end

local function publish(player: Player, state: State?)
	if state == nil then
		for _, name in { "WeaponId", "WeaponName", "AmmoMag", "AmmoMagMax", "AmmoReserve", "Reloading" } do
			player:SetAttribute(name, nil)
		end
		return
	end
	player:SetAttribute("WeaponId", state.def.id)
	player:SetAttribute("WeaponName", state.def.displayName)
	player:SetAttribute("AmmoMagMax", state.def.MAG_SIZE)
	player:SetAttribute("AmmoMag", state.mag)
	player:SetAttribute("AmmoReserve", state.reserve)
	player:SetAttribute("Reloading", state.reloading)
end

local function serverHead(character: Model): Vector3?
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head.Position
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position + Vector3.new(0, 1.5, 0)
	end
	return nil
end

---------------------------------------------------------------------------------------------------- give / take

-- Removes the player's gun (state, attributes, third-person model). Safe when they have none.
function WeaponService.take(player: Player)
	local state = states[player]
	if state == nil then
		return
	end
	states[player] = nil
	lastShotIds[player] = state.lastShotId
	state.reloadToken += 1 -- cancels a pending reload
	if state.attached then
		ThirdPersonGun.detach(state.attached)
		state.attached = nil
	end
	if player.Parent then
		publish(player, nil)
	end
	WeaponService.Taken.fire(player, state.def.id)
end

-- Gives a weapon with a full magazine and full reserve, replacing any current one. Returns false for an unknown id.
-- The third-person model is added when the character has its arm (waits up to ATTACH_WAIT seconds, does not block the caller).
function WeaponService.give(player: Player, weaponId: string): boolean
	local def = WeaponConfig.get(weaponId)
	if def == nil then
		warn("[WeaponService] give: unknown weapon id " .. tostring(weaponId))
		return false
	end
	WeaponService.take(player)
	local now = os.clock()
	local state: State = {
		def = def,
		mag = def.MAG_SIZE,
		reserve = def.RESERVE_MAX,
		reloading = false,
		reloadEndsAt = 0,
		reloadToken = 0,
		bucket = WeaponMath.newBucket(def, now),
		lastShotId = lastShotIds[player] or 0,
		lastReloadRequest = -math.huge,
		attached = nil,
	}
	states[player] = state
	publish(player, state)

	local character = player.Character
	if character then
		task.spawn(function()
			local arm = character:WaitForChild("Right Arm", ATTACH_WAIT) or character:WaitForChild("RightHand", 0.1)
			if arm == nil or states[player] ~= state or player.Character ~= character then
				return
			end
			if state.attached == nil then
				state.attached = ThirdPersonGun.attach(character, def.ARM_RAISE_DEG)
			end
		end)
	end
	WeaponService.Given.fire(player, def.id)
	return true
end

function WeaponService.hasWeapon(player: Player): boolean
	return states[player] ~= nil
end

-- Read-only snapshot of a player's gun state (diagnostics / tests), or nil.
function WeaponService.getState(player: Player): { weaponId: string, mag: number, reserve: number, reloading: boolean }?
	local state = states[player]
	if state == nil then
		return nil
	end
	return { weaponId = state.def.id, mag = state.mag, reserve = state.reserve, reloading = state.reloading }
end

-- (claims, misses): client-claimed zombie hits and how many of them the server ray did not confirm.
function WeaponService.getClaimStats(): (number, number)
	return claims, claimMisses
end

-- TEMPORARY (until wall-buys exist): give weaponId to every player on every spawn, including players already in the game.
function WeaponService.giveOnSpawn(weaponId: string)
	local function track(player: Player)
		local function onCharacter(character: Model)
			task.spawn(function()
				local humanoid = character:WaitForChild("Humanoid", 10)
				if humanoid == nil or not humanoid:IsA("Humanoid") or player.Character ~= character then
					return
				end
				WeaponService.give(player, weaponId)
				humanoid.Died:Connect(function()
					if states[player] and player.Character == character then
						WeaponService.take(player)
					end
				end)
			end)
		end
		table.insert(connections, player.CharacterAdded:Connect(onCharacter))
		table.insert(
			connections,
			player.CharacterRemoving:Connect(function()
				WeaponService.take(player)
			end)
		)
		if player.Character then
			onCharacter(player.Character)
		end
	end
	table.insert(connections, Players.PlayerAdded:Connect(track))
	for _, player in Players:GetPlayers() do
		track(player)
	end
end

---------------------------------------------------------------------------------------------------- remotes

local function onReload(player: Player, ...: any)
	if select("#", ...) ~= 0 then
		return recordReject(player, "reload_args")
	end
	local state = states[player]
	local now = os.clock()
	if state == nil then
		return recordReject(player, "reload_no_weapon")
	end
	if now - state.lastReloadRequest < RELOAD_MIN_INTERVAL then
		return recordReject(player, "reload_rate")
	end
	state.lastReloadRequest = now
	if not (isAlive(player)) then
		return recordReject(player, "reload_dead")
	end
	if state.reloading then
		return recordReject(player, "reload_busy")
	end
	if state.mag >= state.def.MAG_SIZE then
		return recordReject(player, "reload_full")
	end
	if state.reserve <= 0 then
		return recordReject(player, "reload_no_reserve")
	end

	local duration = if state.mag == 0 then state.def.RELOAD_EMPTY_TIME else state.def.RELOAD_TIME
	state.reloading = true
	state.reloadEndsAt = now + duration
	state.reloadToken += 1
	local token = state.reloadToken
	player:SetAttribute("Reloading", true)
	task.delay(duration, function()
		if states[player] ~= state or state.reloadToken ~= token or not state.reloading then
			return -- taken, died or replaced meanwhile
		end
		state.mag, state.reserve = WeaponMath.reloadResult(state.mag, state.reserve, state.def.MAG_SIZE)
		state.reloading = false
		publish(player, state)
	end)
end

local function onFire(player: Player, ...: any)
	-- 1. exact types and argument count
	local count = select("#", ...)
	if count < 3 or count > 4 then
		return recordReject(player, "arg_count")
	end
	local origin, direction, shotId, claim = ...
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or type(shotId) ~= "number" then
		return recordReject(player, "arg_type")
	end
	if claim ~= nil and type(claim) ~= "number" then
		return recordReject(player, "arg_type")
	end

	-- 1-4. finite components, unit direction, shot id window, claim shape
	local state = states[player]
	local limits: WeaponDef = if state then state.def else WeaponConfig.get(WeaponConfig.DEFAULT_WEAPON_ID) :: WeaponDef
	local ok, reason = WeaponMath.validateFireArgs(
		{ x = origin.X, y = origin.Y, z = origin.Z },
		{ x = direction.X, y = direction.Y, z = direction.Z },
		shotId,
		if state then state.lastShotId else 0,
		limits,
		claim
	)
	if not ok then
		return recordReject(player, reason)
	end

	-- 6. has weapon (checked before 5 only because the state holds the replay window)
	if state == nil then
		return recordReject(player, "no_weapon")
	end
	state.lastShotId = shotId

	-- 5. alive
	if not (isAlive(player)) then
		return recordReject(player, "dead")
	end
	local def = state.def
	local now = os.clock()
	-- 7. not reloading
	if state.reloading and now < state.reloadEndsAt - def.RELOAD_EARLY_TOLERANCE then
		return recordReject(player, "reloading")
	end
	-- 8. ammo
	if state.mag <= 0 then
		return recordReject(player, "no_ammo")
	end
	-- 9. rate (token bucket)
	local bucket, allowed = WeaponMath.fireBucket(state.bucket, now, def)
	state.bucket = bucket
	if not allowed then
		return recordReject(player, "rate")
	end

	-- accepted: the round is spent from here on
	state.mag -= 1
	player:SetAttribute("AmmoMag", state.mag)

	-- 10. origin close to the server head (movement is client-authoritative, so allow for ping x speed)
	local character = player.Character :: Model
	local head = serverHead(character)
	if head == nil then
		return recordReject(player, "no_head")
	end
	local allowance = WeaponMath.originAllowance(def, player:GetNetworkPing())
	if (origin - head).Magnitude > allowance then
		return recordReject(player, "origin_far")
	end
	-- 11. line of sight head -> origin (world only; characters and zombies do not block)
	local losParams = RaycastParams.new()
	losParams.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { character }
	local zombies = Workspace:FindFirstChild("Zombies")
	if zombies then
		table.insert(ignore, zombies)
	end
	losParams.FilterDescendantsInstances = ignore
	if Workspace:Raycast(head, origin - head, losParams) ~= nil then
		return recordReject(player, "origin_blocked")
	end

	local result = DamageService.resolveShot(player, def, origin, direction, shotId, claim)

	-- lag-compensation measurement (claim is never used for damage)
	if claim ~= nil then
		claims += 1
		if result.zombieId ~= claim then
			claimMisses += 1
		end
	end
end

local function logClaimStats()
	if claims == 0 then
		return
	end
	local rate = claimMisses / claims
	local message =
		string.format("[WeaponService] claimed hits %d, server missed %d (%.1f%%)", claims, claimMisses, rate * 100)
	local def = WeaponConfig.get(WeaponConfig.DEFAULT_WEAPON_ID)
	if def and claims >= STATS_MIN_CLAIMS and rate > def.LAGCOMP_TRIGGER_RATE then
		warn(message .. " - above the lag-compensation trigger rate, consider building rewind (weapons.md section 5)")
	else
		print(message)
	end
end

---------------------------------------------------------------------------------------------------- lifecycle

local function makeRemote(parent: Instance, className: string, name: string): Instance
	local existing = parent:FindFirstChild(name)
	if existing then
		existing:Destroy()
	end
	local remote = Instance.new(className)
	remote.Name = name
	remote.Parent = parent
	return remote
end

-- Creates the remotes. Does not yield.
function WeaponService.init()
	if initialised then
		return
	end
	initialised = true
	local f = ReplicatedStorage:FindFirstChild(WeaponConfig.REMOTES_FOLDER)
	if f == nil then
		local created = Instance.new("Folder")
		created.Name = WeaponConfig.REMOTES_FOLDER
		created.Parent = ReplicatedStorage
		f = created
	end
	fireRemote = makeRemote(f, "RemoteEvent", "FireWeapon") :: RemoteEvent
	reloadRemote = makeRemote(f, "RemoteEvent", "Reload") :: RemoteEvent
	local confirm = makeRemote(f, "RemoteEvent", "HitConfirm") :: RemoteEvent
	local fx = makeRemote(f, "UnreliableRemoteEvent", "WeaponFx") :: UnreliableRemoteEvent
	DamageService.bindRemotes(confirm, fx)
end

-- Disconnects every listener (teardown / tests). Guns already given stay until take().
function WeaponService.stop()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	started = false
end

function WeaponService.start()
	assert(initialised, "[WeaponService] start() called before init()")
	if started then
		return
	end
	started = true
	table.insert(connections, fireRemote.OnServerEvent:Connect(onFire))
	table.insert(connections, reloadRemote.OnServerEvent:Connect(onReload))
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			WeaponService.take(player)
			rejects[player] = nil
			lastShotIds[player] = nil
		end)
	)
	lastStatsLog = os.clock()
	task.spawn(function()
		while true do
			task.wait(STATS_INTERVAL)
			if os.clock() - lastStatsLog >= STATS_INTERVAL - 1 then
				lastStatsLog = os.clock()
				logClaimStats()
			end
		end
	end)
end

return WeaponService
