--!strict
-- WeaponService (server): per-player two-slot loadout, the FireWeapon / Reload / SwitchWeapon remotes, ammo per slot, reload
-- timing, replicated attributes and the third-person gun (architecture/weapons.md sections 2-5, 7; D-015 APPROVED; two slots and
-- switching D-019). Dependency order: NPCService -> DamageService -> WeaponService.
--
-- Remotes (ReplicatedStorage.WeaponRemotes, created in init):
--   FireWeapon   C->S reliable   (origin: Vector3, direction: Vector3, shotId: number, claim: number?)  uses the EQUIPPED slot
--   Reload       C->S reliable   ()                                                                    reloads the equipped slot
--   SwitchWeapon C->S reliable   (slot: number)   integer 1..SLOT_COUNT, slot must hold a gun, rate limited; cancels a reload;
--                                                 the new gun may not fire for SWITCH_RAISE_TIME - SWITCH_FIRE_TOLERANCE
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
-- Reloading (all for the EQUIPPED gun), WeaponSlot (equipped slot), Slot1Id / Slot2Id (loadout). Client writes to attributes
-- never replicate, so they cannot change the server state.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared:WaitForChild("Signal"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local WeaponFeelConfig = require(Shared:WaitForChild("WeaponFeelConfig"))
local WeaponMath = require(Shared:WaitForChild("WeaponMath"))
local WeaponKits = require(Shared:WaitForChild("WeaponKits")) -- D-110 weapon kits
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local ThirdPersonGun = require(script.Parent:WaitForChild("ThirdPersonGun"))

type WeaponDef = WeaponConfig.WeaponDef

-- One gun in a slot.
type State = {
	def: WeaponDef,
	mag: number,
	reserve: number,
	reloading: boolean,
	reloadEndsAt: number,
	reloadToken: number,
	bucket: WeaponMath.Bucket,
	lastReloadRequest: number,
}

-- A player's loadout. lastShotId is shared by every slot (the client's shot ids never restart).
type Loadout = {
	slots: { [number]: State },
	equipped: number,
	lastShotId: number,
	switchReadyAt: number,
	lastSwitchAt: number,
	attached: ThirdPersonGun.Attached?,
	attachToken: number,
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
local loadouts: { [Player]: Loadout } = {}
local lastShotIds: { [Player]: number } = {} -- survives take / give: the client's shot ids never restart
local rejects: { [Player]: RejectInfo } = {}
local connections: { RBXScriptConnection } = {}
local claims = 0
local claimMisses = 0
local lastStatsLog = 0
local fireRemote: RemoteEvent
local reloadRemote: RemoteEvent
local switchRemote: RemoteEvent
local SLOT_ATTRS = { "Slot1Id", "Slot2Id", "Slot3Id" }
local BASE_SLOTS = 2 -- guns carried without the Spare Holster perk (BO3 weapon limit 2, 3 with the perk) — [DECOMP]

-- How many guns the player may carry now (Player attribute SlotLimit, written by PerkService).
local function slotLimit(player: Player): number
	local v = player:GetAttribute("SlotLimit")
	if type(v) == "number" and v % 1 == 0 then
		return math.clamp(v, 1, WeaponFeelConfig.SLOT_COUNT)
	end
	return BASE_SLOTS
end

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
	local turned = player:GetAttribute("Turned")
	if turned == "husk" or turned == "boss" then -- D-139: claws, not guns
		return false, nil
	end
	local life = player:GetAttribute("LifeState")
	if life ~= nil and life ~= "Alive" and life ~= "Downed" then -- 2026-12-05: downed players shoot their pistol
		return false, nil
	end
	return true, humanoid
end

local function equippedState(loadout: Loadout): State?
	return loadout.slots[loadout.equipped]
end

local function publish(player: Player, loadout: Loadout?)
	local state = if loadout then equippedState(loadout) else nil
	if loadout == nil or state == nil then
		for _, name in { "WeaponId", "WeaponName", "AmmoMag", "AmmoMagMax", "AmmoReserve", "Reloading", "WeaponSlot" } do
			player:SetAttribute(name, nil)
		end
		for _, name in SLOT_ATTRS do
			player:SetAttribute(name, nil)
		end
		return
	end
	-- WeaponSlot first: the client rebuilds its loadout when a Slot*Id changes and reads WeaponSlot right then (D-025).
	player:SetAttribute("WeaponSlot", loadout.equipped)
	for i, name in SLOT_ATTRS do
		local slotState = loadout.slots[i]
		player:SetAttribute(name, if slotState then slotState.def.id else nil)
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

-- D-110: the gun's numbers come with the player's weapon kit applied (WeaponKits.defFor; the client does the same).
local function newSlotState(player: Player, base: WeaponDef, now: number): State
	local def = (WeaponKits.defFor(player, base.id) or base) :: WeaponDef
	return {
		def = def,
		mag = def.MAG_SIZE,
		reserve = def.RESERVE_MAX,
		reloading = false,
		reloadEndsAt = 0,
		reloadToken = 0,
		bucket = WeaponMath.newBucket(def, now),
		lastReloadRequest = -math.huge,
	}
end

-- Swaps the third-person model to the equipped gun (waits up to ATTACH_WAIT for the arm; does not block the caller).
local function refreshThirdPerson(player: Player, loadout: Loadout)
	if loadout.attached then
		ThirdPersonGun.detach(loadout.attached)
		loadout.attached = nil
	end
	loadout.attachToken += 1
	local token = loadout.attachToken
	local state = equippedState(loadout)
	local character = player.Character
	if state == nil or character == nil then
		return
	end
	local def = state.def
	task.spawn(function()
		local arm = character:FindFirstChild("Right Arm")
			or character:WaitForChild("Right Arm", ATTACH_WAIT)
			or character:FindFirstChild("RightHand")
		if
			arm == nil
			or loadouts[player] ~= loadout
			or loadout.attachToken ~= token
			or player.Character ~= character
		then
			return
		end
		loadout.attached = ThirdPersonGun.attach(character, def.ARM_RAISE_DEG, def.id)
	end)
end

-- Removes every gun of the player (loadout, attributes, third-person model). Safe when they have none.
function WeaponService.take(player: Player)
	local loadout = loadouts[player]
	if loadout == nil then
		return
	end
	loadouts[player] = nil
	lastShotIds[player] = loadout.lastShotId
	for _, state in loadout.slots do
		state.reloadToken += 1 -- cancels a pending reload
	end
	loadout.attachToken += 1
	if loadout.attached then
		ThirdPersonGun.detach(loadout.attached)
		loadout.attached = nil
	end
	if player.Parent then
		publish(player, nil)
	end
	local first = loadout.slots[1] or loadout.slots[2]
	WeaponService.Taken.fire(player, if first then first.def.id else "")
end

-- Gives a loadout (slot i = weaponIds[i], at most SLOT_COUNT) with full ammo, replacing any current one; slot 1 is equipped.
-- Returns false (and gives nothing) when any id is unknown or the list is empty.
function WeaponService.giveLoadout(player: Player, weaponIds: { string }): boolean
	if #weaponIds == 0 or #weaponIds > WeaponFeelConfig.SLOT_COUNT then
		warn("[WeaponService] giveLoadout: bad slot count " .. #weaponIds)
		return false
	end
	local defs: { WeaponDef } = {}
	for _, id in weaponIds do
		local def = WeaponConfig.get(id)
		if def == nil then
			warn("[WeaponService] giveLoadout: unknown weapon id " .. tostring(id))
			return false
		end
		table.insert(defs, def)
	end
	WeaponService.take(player)
	local now = os.clock()
	local loadout: Loadout = {
		slots = {},
		equipped = 1,
		lastShotId = lastShotIds[player] or 0,
		switchReadyAt = 0,
		lastSwitchAt = -math.huge,
		attached = nil,
		attachToken = 0,
	}
	for i, def in defs do
		loadout.slots[i] = newSlotState(player, def, now)
	end
	loadouts[player] = loadout
	publish(player, loadout)
	refreshThirdPerson(player, loadout)
	for _, def in defs do
		WeaponService.Given.fire(player, def.id)
	end
	return true
end

-- Last stand (gap step 5, `_zm_laststand.gsc :: laststand_give_pistol` [DECOMP] STRONGLY SUPPORTED): the player's guns
-- are put aside and they get their best pistol (a pistol they own, else `fallbackId`) with full ammo; exitLastStand
-- gives the guns back as they were (a death just drops them: a new character gets the start loadout).
local saved: { [Player]: Loadout } = {}

-- Gap step 12: lends `weaponId` (Grinder power-up) for `seconds`; the player's guns come back after it. Going down
-- ends the loan first (enterLastStand), so the last-stand pistol logic sees the real guns.
local lent: { [Player]: { loadout: Loadout, token: number } } = {}
local lendToken = 0

local function endLoan(player: Player)
	local loan = lent[player]
	if loan == nil then
		return
	end
	lent[player] = nil
	local current = loadouts[player]
	if current then
		WeaponService.take(player)
	end
	local old = loan.loadout
	old.lastShotId = math.max(old.lastShotId, lastShotIds[player] or 0)
	old.switchReadyAt = 0
	loadouts[player] = old
	publish(player, old)
	refreshThirdPerson(player, old)
end

function WeaponService.giveTemporary(player: Player, weaponId: string, seconds: number)
	local loadout = loadouts[player]
	if loadout == nil or WeaponConfig.get(weaponId) == nil then
		return
	end
	if lent[player] then
		endLoan(player) -- a second Grinder restarts the loan
		loadout = loadouts[player] :: Loadout
	end
	lendToken += 1
	local token = lendToken
	loadouts[player] = nil
	loadout.attachToken += 1
	if loadout.attached then
		ThirdPersonGun.detach(loadout.attached)
		loadout.attached = nil
	end
	for _, state in loadout.slots do
		state.reloadToken += 1
		state.reloading = false
	end
	-- Keep the shot-id window: the lent gun must start from the real last id, or a stale one rejects every shot as
	-- "shot_id_gap" and the window never catches up (owner bug 2026-12-06: no gun damage after the Grinder).
	lastShotIds[player] = loadout.lastShotId
	lent[player] = { loadout = loadout, token = token }
	WeaponService.giveLoadout(player, { weaponId })
	player:SetAttribute("LoanEnd", workspace:GetServerTimeNow() + seconds)
	task.delay(seconds, function()
		local loan = lent[player]
		if loan and loan.token == token and player.Parent then
			endLoan(player)
			player:SetAttribute("LoanEnd", nil)
		end
	end)
end

function WeaponService.enterLastStand(player: Player, fallbackId: string)
	endLoan(player)
	player:SetAttribute("LoanEnd", nil)
	local loadout = loadouts[player]
	local pistolId = fallbackId
	if loadout then
		for _, state in loadout.slots do
			if (state.def :: any).CLASS == "pistol" then
				pistolId = state.def.id
				break
			end
		end
	end
	if loadout then
		loadouts[player] = nil -- keep the states (ammo, mags) untouched for the revive
		lastShotIds[player] = loadout.lastShotId -- same shot-id window fix as giveTemporary
		saved[player] = loadout
		loadout.attachToken += 1
		if loadout.attached then
			ThirdPersonGun.detach(loadout.attached)
			loadout.attached = nil
		end
	end
	WeaponService.giveLoadout(player, { pistolId })
end

function WeaponService.exitLastStand(player: Player, restore: boolean)
	local old = saved[player]
	saved[player] = nil
	if old == nil or not restore then
		return
	end
	WeaponService.take(player)
	local current = loadouts[player]
	old.lastShotId = math.max(old.lastShotId, lastShotIds[player] or 0, if current then current.lastShotId else 0)
	old.switchReadyAt = 0
	for _, state in old.slots do
		state.reloading = false
		state.reloadToken += 1
	end
	loadouts[player] = old
	publish(player, old)
	refreshThirdPerson(player, old)
end

-- Gives a single gun in slot 1 (compatibility with the one-gun API).
function WeaponService.give(player: Player, weaponId: string): boolean
	return WeaponService.giveLoadout(player, { weaponId })
end

-- Wall guns (D-025) ---------------------------------------------------------------------------------------------

-- Slot index holding `weaponId`, or nil.
function WeaponService.slotOf(player: Player, weaponId: string): number?
	local loadout = loadouts[player]
	if loadout == nil then
		return nil
	end
	for i, state in loadout.slots do
		if state.def.id == weaponId then
			return i
		end
	end
	return nil
end

-- True when the gun is owned and its mag + reserve are already full (an ammo purchase would be wasted).
function WeaponService.isAmmoFull(player: Player, weaponId: string): boolean
	local loadout = loadouts[player]
	local i = WeaponService.slotOf(player, weaponId)
	if loadout == nil or i == nil then
		return false
	end
	local state = loadout.slots[i :: number]
	return state.mag >= state.def.MAG_SIZE and state.reserve >= state.def.RESERVE_MAX
end

-- Refills the owned gun's reserve (and mag, unless it is reloading). Returns false when not owned.
function WeaponService.refillAmmo(player: Player, weaponId: string): boolean
	local loadout = loadouts[player]
	local i = WeaponService.slotOf(player, weaponId)
	if loadout == nil or i == nil then
		return false
	end
	local state = loadout.slots[i :: number]
	state.reserve = state.def.RESERVE_MAX
	if not state.reloading then
		state.mag = state.def.MAG_SIZE
	end
	publish(player, loadout)
	return true
end

-- D-043 Resupply: every owned gun's reserve back to max; magazines untouched (BO3 givemaxammo = stock only).
function WeaponService.refillAllReserves(player: Player): boolean
	local loadout = loadouts[player]
	if loadout == nil then
		return false
	end
	for _, state in loadout.slots do
		state.reserve = state.def.RESERVE_MAX
	end
	publish(player, loadout)
	return true
end

-- D-137 Grave Robber: `share` of the equipped gun's full reserve goes back into its reserve (at least 1 round).
function WeaponService.addReserve(player: Player, share: number)
	local loadout = loadouts[player]
	local state = if loadout then equippedState(loadout) else nil
	if loadout == nil or state == nil then
		return
	end
	local max = state.def.RESERVE_MAX
	state.reserve = math.min(max, state.reserve + math.max(1, math.floor(max * share)))
	publish(player, loadout)
end

-- Puts a new gun in the first empty slot, otherwise in place of the EQUIPPED gun, and equips it (full ammo).
-- Returns false for an unknown id, a gun already owned or a player without a loadout.
function WeaponService.giveWeapon(player: Player, weaponId: string): boolean
	local def = WeaponConfig.get(weaponId)
	local loadout = loadouts[player]
	if def == nil or loadout == nil or WeaponService.slotOf(player, weaponId) ~= nil or lent[player] then
		return false -- (gap step 12: no buying while the Grinder is lent)
	end
	local slot = loadout.equipped
	for i = 1, slotLimit(player) do
		if loadout.slots[i] == nil then
			slot = i
			break
		end
	end
	local old = loadout.slots[slot]
	if old then
		old.reloadToken += 1 -- cancels its pending reload
	end
	loadout.slots[slot] = newSlotState(player, def :: WeaponDef, os.clock())
	loadout.equipped = slot
	publish(player, loadout)
	refreshThirdPerson(player, loadout)
	WeaponService.Given.fire(player, weaponId)
	return true
end

-- Gap step 9 (2026-12-05): sets how many guns the player may carry (Spare Holster perk: 3). Lowering it drops the guns
-- in the slots above the limit (BO3: losing the perk loses the third gun), equipping slot 1 if needed.
local function trimToLimit(player: Player, loadout: Loadout): boolean
	local limit = slotLimit(player)
	local dropped = false
	for i = WeaponFeelConfig.SLOT_COUNT, limit + 1, -1 do
		local state = loadout.slots[i]
		if state then
			state.reloadToken += 1
			loadout.slots[i] = nil
			dropped = true
		end
	end
	if loadout.slots[loadout.equipped] == nil then
		loadout.equipped = 1
	end
	return dropped
end

function WeaponService.setSlotLimit(player: Player, limit: number)
	player:SetAttribute("SlotLimit", limit)
	local loadout = loadouts[player]
	if loadout and trimToLimit(player, loadout) then
		publish(player, loadout)
		refreshThirdPerson(player, loadout)
	end
	local old = saved[player]
	if old then
		trimToLimit(player, old)
	end
end

-- D-041: every weapon id the player holds (set), for the Reliquary's "never roll what you own" rule.
function WeaponService.ownedIds(player: Player): { [string]: boolean }
	local out: { [string]: boolean } = {}
	local loadout = loadouts[player]
	if loadout then
		for _, state in loadout.slots do
			out[state.def.id] = true
		end
	end
	return out
end

-- D-041: id of the equipped weapon, or nil.
function WeaponService.equippedId(player: Player): string?
	local loadout = loadouts[player]
	local state = if loadout then equippedState(loadout) else nil
	return if state then state.def.id else nil
end

-- D-041 Blood Forge: swaps the held `oldId` for `newId` in the same slot with full ammo (re-equips if it was equipped).
-- Returns false when the player does not hold oldId or newId is unknown.
function WeaponService.replaceWeapon(player: Player, oldId: string, newId: string): boolean
	local def = WeaponConfig.get(newId)
	local loadout = loadouts[player]
	local slot = WeaponService.slotOf(player, oldId)
	if def == nil or loadout == nil or slot == nil then
		return false
	end
	local old = loadout.slots[slot :: number]
	old.reloadToken += 1
	loadout.slots[slot :: number] = newSlotState(player, def :: WeaponDef, os.clock())
	publish(player, loadout)
	refreshThirdPerson(player, loadout)
	WeaponService.Given.fire(player, newId)
	return true
end

function WeaponService.hasWeapon(player: Player): boolean
	return loadouts[player] ~= nil
end

-- Read-only snapshot of the EQUIPPED gun (diagnostics / tests), or nil.
function WeaponService.getState(
	player: Player
): { weaponId: string, mag: number, reserve: number, reloading: boolean, slot: number }?
	local loadout = loadouts[player]
	local state = if loadout then equippedState(loadout) else nil
	if loadout == nil or state == nil then
		return nil
	end
	return {
		weaponId = state.def.id,
		mag = state.mag,
		reserve = state.reserve,
		reloading = state.reloading,
		slot = loadout.equipped,
	}
end

-- (claims, misses): client-claimed zombie hits and how many of them the server ray did not confirm.
function WeaponService.getClaimStats(): (number, number)
	return claims, claimMisses
end

-- TEMPORARY (until wall-buys exist): give a loadout (one id or a list of ids, slot order) to every player on every spawn,
-- including players already in the game.
function WeaponService.giveOnSpawn(weaponIds: string | { string })
	local ids: { string } = if type(weaponIds) == "string" then { weaponIds } else weaponIds
	local function track(player: Player)
		local function onCharacter(character: Model)
			task.spawn(function()
				local humanoid = character:WaitForChild("Humanoid", 10)
				if humanoid == nil or not humanoid:IsA("Humanoid") or player.Character ~= character then
					return
				end
				saved[player] = nil -- a new character never gets an old last-stand loadout back
				lent[player] = nil
				WeaponService.giveLoadout(player, ids)
				humanoid.Died:Connect(function()
					if loadouts[player] and player.Character == character then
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

-- D-087: told when a reload starts (Static Coil): mag before the reload and the mag size.
local reloadHook: ((player: Player, mag: number, magMax: number) -> ())? = nil
function WeaponService.setReloadHook(fn: ((player: Player, mag: number, magMax: number) -> ())?)
	reloadHook = fn
end

local function onReload(player: Player, ...: any)
	if select("#", ...) ~= 0 then
		return recordReject(player, "reload_args")
	end
	local loadout = loadouts[player]
	local state = if loadout then equippedState(loadout) else nil
	local now = os.clock()
	if loadout == nil or state == nil then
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

	local reloadAttr = player:GetAttribute("ReloadMult") -- server-written by PerkService (D-028)
	local reloadMult = if type(reloadAttr) == "number" and reloadAttr > 0 then reloadAttr else 1
	local duration = (if state.mag == 0 then state.def.RELOAD_EMPTY_TIME else state.def.RELOAD_TIME) * reloadMult
	state.reloading = true
	state.reloadEndsAt = now + duration
	state.reloadToken += 1
	local token = state.reloadToken
	player:SetAttribute("Reloading", true)
	local hook = reloadHook
	if hook then
		task.spawn(hook, player, state.mag, state.def.MAG_SIZE)
	end
	task.delay(duration, function()
		if loadouts[player] ~= loadout or state.reloadToken ~= token or not state.reloading then
			return -- taken, died, replaced or switched away meanwhile
		end
		state.mag, state.reserve = WeaponMath.reloadResult(state.mag, state.reserve, state.def.MAG_SIZE)
		state.reloading = false
		if equippedState(loadout) == state then
			publish(player, loadout)
		end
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
	local loadout = loadouts[player]
	local state = if loadout then equippedState(loadout) else nil
	local limits: WeaponDef = if state then state.def else WeaponConfig.get(WeaponConfig.DEFAULT_WEAPON_ID) :: WeaponDef
	local ok, reason = WeaponMath.validateFireArgs(
		{ x = origin.X, y = origin.Y, z = origin.Z },
		{ x = direction.X, y = direction.Y, z = direction.Z },
		shotId,
		if loadout then loadout.lastShotId else 0,
		limits,
		claim
	)
	if not ok then
		return recordReject(player, reason)
	end

	-- 6. has weapon (checked before 5 only because the state holds the replay window)
	if loadout == nil or state == nil then
		return recordReject(player, "no_weapon")
	end
	loadout.lastShotId = shotId

	-- 5. alive
	if not (isAlive(player)) then
		return recordReject(player, "dead")
	end
	local def = state.def
	local now = os.clock()
	-- 6b. the gun just switched to is still being raised (D-019)
	if now < loadout.switchReadyAt then
		return recordReject(player, "switching")
	end
	-- 6c. injecting an Adrenaline Shot (D-021; the attribute is server-written by AdrenalineService)
	if player:GetAttribute("AdrenalinePhase") == "Inject" then
		return recordReject(player, "injecting")
	end
	-- 7. not reloading
	if state.reloading and now < state.reloadEndsAt - def.RELOAD_EARLY_TOLERANCE then
		return recordReject(player, "reloading")
	end
	-- 8. ammo
	if state.mag <= 0 then
		return recordReject(player, "no_ammo")
	end
	-- 9. rate (token bucket)
	local rateAttr = player:GetAttribute("FireRateMult") -- server-written by PerkService (D-028)
	local rateMult = if type(rateAttr) == "number" and rateAttr > 0 then rateAttr else 1
	local bucket, allowed = WeaponMath.fireBucket(state.bucket, now, def, rateMult)
	state.bucket = bucket
	if not allowed then
		return recordReject(player, "rate")
	end

	-- accepted: the round is spent from here on (D-039: melee weapons never spend)
	if not def.INFINITE_AMMO then
		state.mag -= 1
		player:SetAttribute("AmmoMag", state.mag)
	end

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

local function onSwitch(player: Player, ...: any)
	if select("#", ...) ~= 1 then
		return recordReject(player, "switch_args")
	end
	local slot = ...
	if type(slot) ~= "number" or slot ~= slot or slot % 1 ~= 0 or slot < 1 or slot > WeaponFeelConfig.SLOT_COUNT then
		return recordReject(player, "switch_slot")
	end
	local loadout = loadouts[player]
	if loadout == nil then
		return recordReject(player, "switch_no_weapon")
	end
	local target = loadout.slots[slot]
	if target == nil then
		return recordReject(player, "switch_empty_slot")
	end
	local now = os.clock()
	if now - loadout.lastSwitchAt < WeaponFeelConfig.SWITCH_MIN_INTERVAL then
		return recordReject(player, "switch_rate")
	end
	if not (isAlive(player)) then
		return recordReject(player, "switch_dead")
	end
	loadout.lastSwitchAt = now
	if slot == loadout.equipped then
		player:SetAttribute("WeaponSlot", slot) -- resync request: nothing changes
		return
	end
	local current = equippedState(loadout)
	if current and current.reloading then
		current.reloading = false -- switching cancels a reload (the timer callback sees the new token)
		current.reloadToken += 1
	end
	loadout.equipped = slot
	loadout.switchReadyAt = now + WeaponFeelConfig.SWITCH_RAISE_TIME - WeaponFeelConfig.SWITCH_FIRE_TOLERANCE
	publish(player, loadout)
	refreshThirdPerson(player, loadout)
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
	switchRemote = makeRemote(f, "RemoteEvent", "SwitchWeapon") :: RemoteEvent
	local confirm = makeRemote(f, "RemoteEvent", "HitConfirm") :: RemoteEvent
	local fx = makeRemote(f, "UnreliableRemoteEvent", "WeaponFx") :: UnreliableRemoteEvent
	local explosion = makeRemote(f, "RemoteEvent", "ExplosionFx") :: RemoteEvent -- D-039 rockets
	local chain = makeRemote(f, "RemoteEvent", "ChainFx") :: RemoteEvent -- D-045 Arc Caster arcs
	DamageService.bindRemotes(confirm, fx, explosion, chain)
end

-- Disconnects every listener (teardown / tests). Loadouts already given stay until take().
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
	table.insert(connections, switchRemote.OnServerEvent:Connect(onSwitch))
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			WeaponService.take(player)
			saved[player] = nil
			lent[player] = nil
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
