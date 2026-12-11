--!strict
-- WeaponController (client): input, aiming, spread, recoil, viewmodel, reload animation, ammo prediction, hit feedback and other
-- players' effects (architecture/weapons.md sections 3 and 6, D-015 APPROVED), plus the two-slot loadout and switching (D-019).
-- The server is authoritative: the client only sends INTENT (origin, direction, shotId, claim / reload / slot) through
-- FireWeapon / Reload / SwitchWeapon and predicts everything cosmetic.
--
-- Switching (keys 1 / 2, mouse wheel, gamepad Y): the pure WeaponSwitch machine lowers the gun on a spring, swaps the model at
-- SWITCH_SWAP_AT (that is when SwitchWeapon is sent), raises the new gun and only then allows firing. A switch request while
-- raising swaps instantly with a whip flick, so spamming never queues a long animation. Feel numbers: WeaponFeelConfig.
--
-- Public API (spec section 2): start(), isAiming(), getAdsAlpha(), getSpreadDeg().
-- Start it after the main menu closed (Main.client does, same MenuOpen pattern as movement). The loadout comes from the
-- server-written Player attributes Slot1Id / Slot2Id; WeaponSlot is the server's equipped slot. AmmoMag / AmmoReserve / Reloading
-- are server truth for the equipped gun; the local mag is a per-slot prediction that is reset to the attributes whenever no shot
-- is in flight AND the server's WeaponSlot matches the gun shown.
--
-- Frame order (RenderStep): SoB_Weapon at Camera + 1 (after the default camera: measures the player's pull-down, fires, applies
-- recoil through RecoilAdapter, sets the zoom), SoB_WeaponView at Camera + 2 (after CameraFeelController at +1: places the viewmodel).
-- Uncertain-in-Studio parts live in adapters: RecoilAdapter (camera recoil), ThirdPersonGun on the server (arm pose).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MovementConfig = require(Shared:WaitForChild("MovementConfig"))
local WeaponAnim = require(Shared:WaitForChild("WeaponAnim"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local WeaponKits = require(Shared:WaitForChild("WeaponKits")) -- D-110
local AttachmentConfig = require(Shared:WaitForChild("AttachmentConfig")) -- D-122 attachment effects
local ThermalSight = require(script.Parent:WaitForChild("ThermalSight")) -- D-122 Cold Eye
local WeaponFeelConfig = require(Shared:WaitForChild("WeaponFeelConfig"))
local WeaponMath = require(Shared:WaitForChild("WeaponMath"))
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local FxSettings = require(Shared:WaitForChild("FxSettings"))
-- run item 5: look sensitivity setting (multiplies the engine's mouse delta; ADS scaling stays on top)
local MenuState = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("MenuState"))
local WeaponSwitch = require(Shared:WaitForChild("WeaponSwitch"))
local ClientRoot = script.Parent.Parent
local CameraFeelController = require(ClientRoot:WaitForChild("Movement"):WaitForChild("CameraFeelController"))
local MovementController = require(ClientRoot:WaitForChild("Movement"):WaitForChild("MovementController"))
local HudController = require(ClientRoot:WaitForChild("Hud"):WaitForChild("HudController"))
local RecoilAdapter = require(script.Parent:WaitForChild("RecoilAdapter"))
local Viewmodel = require(script.Parent:WaitForChild("Viewmodel"))
local Fx = require(script.Parent:WaitForChild("WeaponFxClient"))
local CamoStyle = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CamoStyle")) -- camo tracers

type WeaponDef = WeaponConfig.WeaponDef
local F = WeaponFeelConfig
local switcher = WeaponSwitch.new(WeaponFeelConfig)

local player = Players.LocalPlayer
local random = Random.new()
local function rng(): number
	return random:NextNumber()
end

local FRAME_NAME = "SoB_Weapon"
local VIEW_NAME = "SoB_WeaponView"
local GUN_MODEL_TP = "Gun_TP" -- ThirdPersonGun.MODEL_NAME (server)
local SLOT_ATTRS = { "Slot1Id", "Slot2Id", "Slot3Id" } -- slot 3: Spare Holster perk (wheel / Y)
local MAX_FRAME_DT = 0.1
local RECONCILE_IDLE = 0.3 -- s without a shot before the predicted ammo is reset to the server's
local RELOAD_REJECT_CHECK = 0.5 -- s after which a reload the server never confirmed is cancelled
local DRY_FIRE_RETRY = 0.25 -- s between dry-fire clicks
local TRACER_FAR = 300 -- studs: tracer length when the local ray hits nothing
local BLOCKED_STATES: { [string]: boolean } = { Sprint = true, Slide = true, Mantle = true, Locked = true }
local BOB_STATES: { [string]: boolean } = { Walk = true, Sprint = true, Crouch = true }
local BLOOD = Color3.fromRGB(110, 14, 14)
local KILL_HITSTOP = 0.045 -- s the viewmodel freezes on a headshot kill (Settings > Kill hit-stop) — [ROBLOX] HYPOTHESIS
local KILL_KICK_DEG = 0.6 -- deg camera kick on a headshot kill — [ROBLOX] HYPOTHESIS
local hitStopUntil = 0
local PELLET_TRACERS = 4 -- shotgun: tracers drawn per shot (run item 4)
local SPIN_RELEASE_GRACE = 0.3 -- s the rotary keeps spinning after the trigger is released
local INDOOR_CHECK_EVERY = 0.5 -- s between "is there a roof above me" checks (fire tail choice, run item 8)
local spinStart = 0 -- os.clock when the trigger started spinning the rotary (0 = not spinning)
local lastTriggerAt = 0
local indoor = false
local lastIndoorCheck = 0
local STONE = Color3.fromRGB(150, 150, 150)

local WeaponController = {}

local started = false
local active = false
local def: WeaponDef? = nil -- the gun shown (switch.shown)
-- D-122: the effects of the shown gun's kit (thermal / swap / bipod ...), cached per def table (defs are cached per kit)
local fxCache: { [any]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local sightAlt = false -- Ironwork / Flip Glass: aiming through the second sight
local function kitFx(d: any): { [string]: boolean }
	local hit = fxCache[d]
	if hit == nil then
		hit = {}
		for _, id in WeaponKits.kitOf(Players.LocalPlayer, d.id) do
			local a = AttachmentConfig.logic.get(id)
			if a and a.fx then
				hit[a.fx] = true
			end
		end
		fxCache[d] = hit
	end
	return hit
end
local vm: Viewmodel.VM? = nil
local fireRemote: RemoteEvent? = nil
local reloadRemote: RemoteEvent? = nil
local switchRemote: RemoteEvent? = nil

-- loadout (D-019)
type SlotAmmo = { mag: number, reserve: number }
local loadoutIds: { string } = {}
local slotDefs: { [number]: WeaponDef } = {}
local slotVms: { [number]: Viewmodel.VM } = {}
local slotAmmo: { [number]: SlotAmmo } = {}
local switch: WeaponSwitch.State = switcher.initial(1)
local pendingSlots: { number } = {}
local lastSwitchSentAt = -10
local holstered = false -- setHolstered (Adrenaline Shot inject, D-021): gun lowered, no fire / ADS / reload
local holsterAlpha = 0

-- input
local fireHeld = false
local semiArmed = false -- semi-auto: one shot per press
local adsHeld = false
local adsToggled = false
local reloadRequested = false
local sprintBlockSent = false
local emptyHandled = false

-- weapon state (predicted; server attributes are truth)
local mag, reserve = 0, 0
local magMax = 0
local reloading = false
local reloadStart, reloadDuration = 0, 0
local reloadWasEmpty = false
local reloadSoundStage = 0
local equipStart = 0
local nextFireAt = 0
local lastShotAt = -10
local needReconcile = false
local shotId = 0 -- never reset: the server keeps its last accepted id per player across guns and respawns
local shotsFired = 0
local sprintOutUntil = 0
local adsAlpha = 0
local adsWasOn = false
local bloom = 0
local spreadNow = 0
local recoil = WeaponMath.newRecoil()
local pendingPitch, pendingYaw = 0, 0
local predicted: { [number]: boolean } = {}
local predictedCount = 0
local baseSensitivity = MenuState.get().sensitivity
MenuState.changed.connect(function()
	baseSensitivity = MenuState.get().sensitivity
end)

-- viewmodel springs
local swayYaw, swayYawVel = 0, 0
local swayPitch, swayPitchVel = 0, 0
local punchZ, punchZVel = 0, 0
local punchPitch, punchPitchVel = 0, 0
local bobAmp = 0
local sprintAlpha, tacAlpha, slideAlpha = 0, 0, 0
local strafeRoll, strafeRollVel = 0, 0

-- own third-person gun hiding
local hiddenGun: Instance? = nil
local hiddenParts: { BasePart } = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
pcall(function()
	rayParams.CollisionGroup = "WeaponRay" -- registered by DamageService; not collidable with corpses
end)

---------------------------------------------------------------------------------------------------- helpers

local function attrNumber(name: string): number?
	local v = player:GetAttribute(name)
	if type(v) == "number" and v == v then
		return v
	end
	return nil
end

local function isAlive(): boolean
	local turned = player:GetAttribute("Turned")
	if turned == "husk" or turned == "boss" then -- D-139: claws, not guns
		return false
	end
	local life = player:GetAttribute("LifeState")
	if life ~= nil and life ~= "Alive" and life ~= "Downed" then -- 2026-12-05: downed players shoot their pistol
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- Living zombie id for a ray-hit part, or nil.
local function zombieIdOf(part: Instance): number?
	local model = part:FindFirstAncestorOfClass("Model")
	if model == nil then
		return nil
	end
	local id = model:GetAttribute("ZombieId")
	if type(id) == "number" and model:GetAttribute("Dead") ~= true then
		return id
	end
	return nil
end

local function poseCFrame(p: WeaponAnim.Pose): CFrame
	return CFrame.new(p.px, p.py, p.pz) * CFrame.Angles(math.rad(p.rx), math.rad(p.ry), math.rad(p.rz))
end

-- The local player's own third-person gun and arms must not show in first person (the viewmodel replaces them).
local function hideOwnBody(character: Model?)
	if character == nil then
		return
	end
	local gun = character:FindFirstChild(GUN_MODEL_TP)
	if gun ~= hiddenGun then
		hiddenGun = gun
		table.clear(hiddenParts)
		if gun then
			for _, d in gun:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(hiddenParts, d)
				end
			end
		end
	end
	for _, part in hiddenParts do
		part.LocalTransparencyModifier = 1
	end
	if hiddenGun then
		for _, name in { "Right Arm", "Left Arm" } do
			local arm = character:FindFirstChild(name)
			if arm and arm:IsA("BasePart") then
				arm.LocalTransparencyModifier = 1
			end
		end
	end
end

local function showHitFeedback(isHead: boolean)
	HudController.showHitMarker(isHead)
	Fx.playSlot(if isHead then "HEADSHOT" else "HIT")
end

---------------------------------------------------------------------------------------------------- reload

local function beginReload(now: number)
	local d = def
	if d == nil or reloading or mag >= magMax or reserve <= 0 then
		return
	end
	reloading = true
	reloadStart = now
	reloadWasEmpty = mag == 0
	local reloadAttr = player:GetAttribute("ReloadMult") -- reload perk (D-028), server written
	reloadDuration = (if reloadWasEmpty then d.RELOAD_EMPTY_TIME else d.RELOAD_TIME)
		* (if type(reloadAttr) == "number" and reloadAttr > 0 then reloadAttr else 1)
	reloadSoundStage = 0
	if reloadRemote then
		reloadRemote:FireServer()
	end
end

local function finishReload()
	reloading = false
	mag, reserve = WeaponMath.reloadResult(mag, reserve, magMax)
	needReconcile = true
end

---------------------------------------------------------------------------------------------------- firing

local function fire(d: WeaponDef, camera: Camera, now: number, moveState: string, speed01: number)
	local currentVm = vm
	if currentVm == nil then
		return
	end
	shotId += 1
	shotsFired += 1

	spreadNow = WeaponMath.spreadDeg(d, {
		adsAlpha = adsAlpha,
		bloom = bloom,
		speed01 = speed01,
		airborne = moveState == "Air",
		crouched = moveState == "Crouch" or moveState == "Slide",
	})
	local cf = camera.CFrame
	local look = cf.LookVector
	local sample = WeaponMath.sampleCone({ x = look.X, y = look.Y, z = look.Z }, spreadNow, rng)
	local dir = Vector3.new(sample.x, sample.y, sample.z)
	local origin = cf.Position

	local filter: { Instance } = { camera }
	if player.Character then
		table.insert(filter, player.Character)
	end
	rayParams.FilterDescendantsInstances = filter
	local attack = d.ATTACK
	-- D-039 melee: no rays at all; the server finds the zombies in the swing cone and confirms the hits.
	if attack == "melee" then
		lastShotAt = now
		if fireRemote then
			fireRemote:FireServer(origin, look, shotId, nil)
		end
		Fx.playFire(false) -- melee set: FIRE = blade swing
		punchZ = F.KICK_BACK_MAX
		punchPitch = F.KICK_PITCH_MAX
		pendingYaw += (if shotsFired % 2 == 0 then 1 else -1) * 1.5 -- alternate the swing side a little
		return
	end
	-- run item 4: one ray per pellet (shotguns), same deterministic pattern the server uses
	local dirs = WeaponMath.pelletDirs({ x = dir.X, y = dir.Y, z = dir.Z }, d, shotId)
	local results: { RaycastResult? } = {}
	local claim: number? = nil
	local hitZombie = false
	local isHead = false
	for i, pd in dirs do
		local v = Vector3.new(pd.x, pd.y, pd.z)
		local r = Workspace:Raycast(origin, v * d.MAX_RANGE, rayParams)
		results[i] = r
		if r then
			local id = zombieIdOf(r.Instance)
			if id then
				claim = claim or id
				hitZombie = true
				-- run item 2: rays hit the hitboxes, so the location comes from the hitbox name
				isHead = isHead or WeaponMath.locationOf(r.Instance.Name) == "head"
			end
		end
	end

	if not d.INFINITE_AMMO then
		mag -= 1
	end
	lastShotAt = now
	if fireRemote then
		fireRemote:FireServer(origin, dir, shotId, claim)
	end

	-- predicted feedback (decision 3: instant hit marker); the server confirms or corrects through HitConfirm
	if hitZombie then
		if predictedCount > 64 then
			table.clear(predicted)
			predictedCount = 0
		end
		predicted[shotId] = true
		predictedCount += 1
		showHitFeedback(isHead)
	end

	-- muzzle flash, smoke, shell, tracer, impact
	Viewmodel.fireEffects(currentVm, now, rng())
	if now - lastIndoorCheck >= INDOOR_CHECK_EVERY then
		lastIndoorCheck = now
		indoor = Workspace:Raycast(origin, Vector3.new(0, SoundConfig.INDOOR_ROOF_CHECK, 0), rayParams) ~= nil
	end
	Fx.playFire(indoor)
	if attack == "bullet" then
		Fx.playSlot("SHELL") -- casing hitting the floor (delayed by its mix)
		local handleCF = currentVm.handle.CFrame
		local r0 = rng()
		Fx.shell(
			currentVm.ejection.WorldCFrame,
			handleCF:VectorToWorldSpace(Vector3.new(6 + r0 * 3, 3 + rng() * 2, (rng() - 0.5) * 3)),
			Vector3.new(rng() * 30 - 15, rng() * 30 - 15, rng() * 30 - 15),
			now
		)
	end
	if d.CLASS == "shotgun" then
		task.delay(0.35, Fx.playSlot, "BOLT") -- pump
	end
	-- D-039: rockets are drawn when the server's ExplosionFx arrives (everyone sees the same flight); beams are tinted
	local tint = if #d.TRACER_COLOR == 3
		then Color3.fromRGB(d.TRACER_COLOR[1], d.TRACER_COLOR[2], d.TRACER_COLOR[3])
		else nil
	for i, pd in dirs do
		local result = results[i]
		if attack == "explosive" then
			break
		end
		if i <= PELLET_TRACERS and d.TRACER_EVERY > 0 and shotsFired % d.TRACER_EVERY == 0 then
			local hitPos = if result then result.Position else origin + Vector3.new(pd.x, pd.y, pd.z) * TRACER_FAR
			Fx.tracer(
				currentVm.muzzle.WorldPosition,
				hitPos,
				now,
				tint,
				attack == "beam",
				CamoStyle.forPlayer(player, d.id)
			)
		end
		if result then
			if zombieIdOf(result.Instance) then
				Fx.impact(result.Position, result.Normal, BLOOD, "zombie")
			else
				local part = result.Instance
				local color = if part:IsA("Terrain") then STONE else (part :: BasePart).Color
				Fx.impact(result.Position, result.Normal, color, "world", result.Material.Name)
				if part:IsA("BasePart") and part.Anchored and not part:IsA("Terrain") then
					Fx.hole(result.Position, result.Normal)
				end
			end
		end
	end

	-- recoil, bloom and the viewmodel punch
	local kickPitch, kickYaw
	recoil, kickPitch, kickYaw = WeaponMath.recoilStep(recoil, d, adsAlpha > 0.5, rng)
	if (moveState == "Crouch" or moveState == "Slide") and kitFx(d).bipod then
		-- D-122 Gravestand: braced on the bipod
		kickPitch *= AttachmentConfig.config.BIPOD_RECOIL
		kickYaw *= AttachmentConfig.config.BIPOD_RECOIL
	end
	pendingPitch += kickPitch
	pendingYaw += kickYaw
	bloom = WeaponMath.bloomStep(bloom, d)
	local kickScale = 1 - (1 - F.KICK_ADS_MULT) * adsAlpha
	punchZ = math.min(F.KICK_BACK_MAX, punchZ + F.KICK_BACK * kickScale)
	punchPitch = math.min(F.KICK_PITCH_MAX, punchPitch + F.KICK_PITCH_DEG * kickScale)
end

---------------------------------------------------------------------------------------------------- switching

local function sendSlot(slot: number, now: number)
	lastSwitchSentAt = now
	if switchRemote then
		switchRemote:FireServer(slot)
	end
end

-- The visible gun changes to `slot` (WeaponSwitch "Swap"): keep the old slot's predicted ammo, cancel its reload, show the new
-- model, restore the new slot's ammo and tell the server.
local function applySwap(slot: number, now: number)
	local newDef = slotDefs[slot]
	local newVm = slotVms[slot]
	local camera = Workspace.CurrentCamera
	if newDef == nil or newVm == nil or camera == nil then
		return
	end
	for i, other in slotVms do
		Viewmodel.setVisible(other, i == slot, camera)
	end
	local cache = slotAmmo[slot]
	def, vm = newDef, newVm
	sightAlt = false
	reloading = false
	magMax = newDef.MAG_SIZE
	mag = if cache then cache.mag else newDef.MAG_SIZE
	reserve = if cache then cache.reserve else newDef.RESERVE_MAX
	bloom = 0
	recoil = WeaponMath.newRecoil()
	semiArmed = false
	emptyHandled = false
	nextFireAt = 0
	RecoilAdapter.setMode(newDef.RECOIL_APPLY_MODE)
	-- run item 4: each gun its own sound set; play the raise / switch sound
	Fx.setSounds(SoundConfig.weaponSounds(newDef.SOUND_SET))
	Fx.playSlot("RAISE")
	-- D-051: "catch" kick, the new gun's weight lands in the hands (reuses the fire-kick springs)
	punchZ = math.min(F.KICK_BACK_MAX, punchZ + F.SWITCH_CATCH_KICK_Z)
	punchPitch += F.SWITCH_CATCH_KICK_PITCH
	spinStart = 0
	needReconcile = true
	sendSlot(slot, now)
end

-- Next filled slot after `from` in direction dir (+1 / -1), or `from` when it is the only one.
local function cycleSlot(from: number, dir: number): number
	local count = WeaponFeelConfig.SLOT_COUNT
	local slot = from
	for _ = 1, count do
		slot = ((slot - 1 + dir) % count) + 1
		if slotDefs[slot] then
			return slot
		end
	end
	return from
end

local function processSwitch(dt: number, now: number, alive: boolean)
	for _, slot in pendingSlots do
		if alive and slotDefs[slot] then
			local events
			local before = switch.shown
			switch, events = switcher.request(switch, slot, now)
			if table.find(events, "Swap") then
				slotAmmo[before] = { mag = mag, reserve = reserve }
				applySwap(switch.shown, now)
			end
		end
	end
	table.clear(pendingSlots)
	local before = switch.shown
	local events
	switch, events = switcher.step(switch, dt, now)
	if table.find(events, "Swap") then
		slotAmmo[before] = { mag = mag, reserve = reserve }
		applySwap(switch.shown, now)
	end
	-- the server rejected or lost a switch: re-send our slot
	local serverSlot = player:GetAttribute("WeaponSlot")
	if
		type(serverSlot) == "number"
		and serverSlot ~= switch.shown
		and now - lastSwitchSentAt > WeaponFeelConfig.SWITCH_RESYNC_AFTER
	then
		sendSlot(switch.shown, now)
	end
end

---------------------------------------------------------------------------------------------------- frame

local function onFrame(dtRaw: number)
	local d = def
	local camera = Workspace.CurrentCamera
	if not active or d == nil or camera == nil then
		return
	end
	local dt = math.min(dtRaw, MAX_FRAME_DT)
	local now = os.clock()
	local menuOpen = player:GetAttribute("MenuOpen") == true
	local alive = isAlive()
	local moveState = MovementController.getState()
	local feel = MovementController.getFeel()
	hideOwnBody(player.Character)
	processSwitch(dt, now, alive)
	d = def :: WeaponDef -- a swap this frame changes the gun
	local fx = kitFx(d)
	if sightAlt and fx.swap then
		d = WeaponKits.defFor(player, d.id, true) :: WeaponDef -- D-122 the second sight's aim numbers
	end

	-- the player's own view change since last frame: pulling down counts toward recoil recovery
	local playerPitch = RecoilAdapter.measure(camera)
	if playerPitch < 0 then
		recoil = WeaponMath.recoilCompensate(recoil, -playerPitch)
	end

	-- gates (spec section 6): no fire / ADS while sprinting, sliding, mantling, locked, in the menu or equipping
	local wantFire = fireHeld and alive and not menuOpen
	local wantAds = (adsHeld or adsToggled) and alive and not menuOpen and (d :: any).NO_ADS ~= true -- D-137 twin pistols
	if (wantFire or wantAds) and moveState == "Sprint" then
		sprintOutUntil = now + d.SPRINT_OUT_TIME -- movement ends the sprint (setSprintBlocked), then we wait SPRINT_OUT_TIME
	end
	local blockSprint = wantFire or wantAds
	if blockSprint ~= sprintBlockSent then
		sprintBlockSent = blockSprint
		MovementController.setSprintBlocked(blockSprint)
	end
	local equipping = now < equipStart + d.EQUIP_TIME or not switcher.canFire(switch) or holstered or holsterAlpha > 0.1
	local canAct = alive and not menuOpen and not BLOCKED_STATES[moveState] and now >= sprintOutUntil and not equipping

	-- reload
	if reloadRequested then
		reloadRequested = false
		if alive and not menuOpen and not equipping and not BLOCKED_STATES[moveState] then
			beginReload(now)
		end
	end
	if reloading then
		local elapsed = now - reloadStart
		if elapsed >= reloadDuration then
			finishReload()
		elseif elapsed > RELOAD_REJECT_CHECK and player:GetAttribute("Reloading") ~= true then
			reloading = false -- the server never started it: cancel the animation
		end
	end

	-- aim down sights
	local adsWanted = wantAds and canAct and not reloading
	adsAlpha = WeaponMath.approachAlpha(adsAlpha, adsWanted, dt, d.ADS_TIME)
	if adsWanted ~= adsWasOn then
		adsWasOn = adsWanted
		player:SetAttribute("Aiming", adsWanted) -- local only (Hunter Sight glow)
		Fx.playSlot(if adsWanted then "ADS_IN" else "ADS_OUT")
	end
	CameraFeelController.setZoom(d.ADS_FOV, adsAlpha)
	ThermalSight.update(fx.thermal == true and adsAlpha > 0.55 and alive)
	MovementController.setAimSpeedMult(WeaponMath.adsMoveMult(d.ADS_MOVE_MULT or 1, adsAlpha))
	local scale = WeaponMath.adsSensitivityScale(MovementConfig.FOV_BASE, d.ADS_FOV)
	UserInputService.MouseDeltaSensitivity = baseSensitivity * (1 + (scale - 1) * adsAlpha)

	-- fire
	local semiBlocked = d.FIRE_MODE == "semi" and not semiArmed
	-- run item 4: rotary spin-up. Holding the trigger spins the barrels; shots start after SPINUP_TIME and the spin survives
	-- short releases. Client-side feel only (the server's rate limit still applies).
	local spinBlocked = false
	if d.SPINUP_TIME > 0 then
		if wantFire and canAct and not reloading then
			if spinStart == 0 or now - lastTriggerAt > SPIN_RELEASE_GRACE then
				if spinStart == 0 then
					Fx.playSlot("RAISE") -- heavy set: motor spin-up
				end
				spinStart = if now - lastTriggerAt > SPIN_RELEASE_GRACE then now else spinStart
			end
			lastTriggerAt = now
			spinBlocked = now - spinStart < d.SPINUP_TIME
		elseif now - lastTriggerAt > SPIN_RELEASE_GRACE then
			spinStart = 0
		end
	end
	if not wantFire then
		emptyHandled = false
	elseif canAct and not reloading and now >= nextFireAt and not semiBlocked and not spinBlocked then
		semiArmed = false
		if mag <= 0 then
			if not emptyHandled then
				emptyHandled = true
				Fx.playSlot("DRY")
				beginReload(now)
			end
			nextFireAt = now + DRY_FIRE_RETRY
		else
			local rateAttr = player:GetAttribute("FireRateMult") -- fire-rate perk (D-028), server written
			local interval = 60 / (d.RPM * (if type(rateAttr) == "number" and rateAttr > 0 then rateAttr else 1))
			if now - nextFireAt > interval then
				nextFireAt = now -- first shot after a pause is immediate
			end
			nextFireAt += interval
			fire(d, camera, now, moveState, feel.speed01)
		end
	end

	-- spread shown to the player / used by the next shot
	spreadNow = WeaponMath.spreadDeg(d, {
		adsAlpha = adsAlpha,
		bloom = bloom,
		speed01 = feel.speed01,
		airborne = moveState == "Air",
		crouched = moveState == "Crouch" or moveState == "Slide",
	})

	-- recoil recovery + bloom decay, then hand the net kick to the camera
	local recovered
	recoil, recovered = WeaponMath.recoilRecover(recoil, d, dt)
	bloom = WeaponMath.bloomDecay(bloom, d, dt)
	RecoilAdapter.apply(camera, pendingPitch - recovered, pendingYaw, dt)
	pendingPitch, pendingYaw = 0, 0

	-- ammo: reset the prediction to the server's value once no shot is in flight
	if
		needReconcile
		and now - lastShotAt > RECONCILE_IDLE
		and not reloading
		and player:GetAttribute("WeaponSlot") == switch.shown
		and player:GetAttribute("WeaponId") == d.id
	then
		needReconcile = false
		mag = attrNumber("AmmoMag") or mag
		reserve = attrNumber("AmmoReserve") or reserve
	end

	Fx.step(now)
end

local function onView(dtRaw: number)
	local d = def
	local currentVm = vm
	local camera = Workspace.CurrentCamera
	if not active or d == nil or currentVm == nil or camera == nil then
		return
	end
	local dt = math.min(dtRaw, MAX_FRAME_DT)
	local now = os.clock()
	local feel = MovementController.getFeel()
	local moveState = feel.state

	-- sway: the gun lags behind quick looking, spring-damped and clamped
	local yawRate = math.deg(feel.lookDelta.X) / math.max(dt, 1e-3)
	local pitchRate = math.deg(feel.lookDelta.Y) / math.max(dt, 1e-3)
	local yawTarget = math.clamp(-yawRate * d.VM_SWAY_GAIN, -d.VM_SWAY_MAX, d.VM_SWAY_MAX)
	local pitchTarget = math.clamp(-pitchRate * d.VM_SWAY_GAIN, -d.VM_SWAY_MAX, d.VM_SWAY_MAX)
	swayYaw, swayYawVel = WeaponMath.springStep(swayYaw, swayYawVel, yawTarget, d.VM_SWAY_FREQ, d.VM_SWAY_DAMP, dt)
	swayPitch, swayPitchVel =
		WeaponMath.springStep(swayPitch, swayPitchVel, pitchTarget, d.VM_SWAY_FREQ, d.VM_SWAY_DAMP, dt)
	punchZ, punchZVel = WeaponMath.springStep(punchZ, punchZVel, 0, F.KICK_FREQ, F.KICK_DAMPING, dt)
	punchPitch, punchPitchVel = WeaponMath.springStep(punchPitch, punchPitchVel, 0, F.KICK_FREQ, F.KICK_DAMPING, dt)

	-- strafe tilt: the gun rolls into sideways movement, much less in ADS
	local strafeTarget = -feel.strafe * F.STRAFE_TILT_DEG * (1 - (1 - F.STRAFE_TILT_ADS_MULT) * adsAlpha)
	if moveState == "Air" or moveState == "Slide" then
		strafeTarget *= 0.5
	end
	strafeRoll, strafeRollVel =
		WeaponMath.springStep(strafeRoll, strafeRollVel, strafeTarget, F.STRAFE_TILT_FREQ, F.STRAFE_TILT_DAMPING, dt)

	-- bob (figure-8 from the movement bob phase): amplitude follows the actual speed, quieter in ADS
	local bobTarget = if BOB_STATES[moveState] then math.clamp(feel.speed / F.BOB_SPEED_REF, 0, F.BOB_MAX_MULT) else 0
	bobAmp += (bobTarget - bobAmp) * (1 - math.exp(-dt / F.BOB_FADE_TAU))
	local sprintBob = if moveState == "Sprint" then F.VM_BOB_SPRINT_MULT else 1
	local bobScale = d.VM_BOB_SCALE * bobAmp * sprintBob * (1 - (1 - d.VM_BOB_ADS_MULT) * adsAlpha)
	local gunPhase = feel.bobPhase * F.VM_BOB_PHASE_MULT -- slower than the footsteps (owner feedback 2026-12-04)
	local bobX = math.sin(gunPhase * 2 * math.pi) * d.VM_BOB_AMP_X * bobScale
	local bobY = math.sin(gunPhase * 4 * math.pi) * d.VM_BOB_AMP_Y * bobScale
	local dip = feel.landingImpulse * F.LAND_DIP_SCALE

	-- movement poses: lowered while sprinting / mantling, swung further on a tactical sprint, tucked in a slide
	local tac = moveState == "Sprint" and feel.tacSprint
	sprintAlpha = WeaponMath.approachAlpha(
		sprintAlpha,
		(moveState == "Sprint" and not tac) or moveState == "Mantle",
		dt,
		F.POSE_LOWER_TIME
	)
	tacAlpha = WeaponMath.approachAlpha(tacAlpha, tac, dt, F.POSE_LOWER_TIME)
	slideAlpha = WeaponMath.approachAlpha(slideAlpha, moveState == "Slide", dt, F.POSE_LOWER_TIME * 0.6)
	local sprintPose = WeaponAnim.scaleMotion(WeaponAnim.fromKey(d.POSE_SPRINT), sprintAlpha)
	local tacPose = WeaponAnim.scaleMotion(WeaponAnim.fromKey(F.POSE_TAC_SPRINT :: any), tacAlpha)
	local slidePose = WeaponAnim.scaleMotion(WeaponAnim.fromKey(F.POSE_SLIDE :: any), slideAlpha)

	-- switch: lowered amount h and the whip flick (WeaponSwitch)
	holsterAlpha = WeaponMath.approachAlpha(holsterAlpha, holstered, dt, 0.12)
	local lowered = math.max(switch.h, holsterAlpha * 0.9)
	local whip = switch.whip
	-- D-051: the old gun leaves down-right, the new one rises from down-left rolling the other way (cross-over swap)
	local entering = switch.phase == "Raising" and switch.swapAt > -math.huge and holsterAlpha < 0.1
	local side = if entering then F.SWITCH_ENTER_SIDE else F.SWITCH_SIDE
	local roll = if entering then F.SWITCH_ENTER_ROLL_DEG else F.SWITCH_ROLL_DEG
	local switchCF = CFrame.new(side * lowered, -F.SWITCH_DROP * lowered, 0)
		* CFrame.Angles(
			math.rad(-F.SWITCH_PITCH_DEG * lowered),
			math.rad(whip),
			math.rad(roll * lowered + whip * F.WHIP_ROLL_RATIO)
		)

	-- equip / reload animation
	local action = WeaponAnim.identity()
	if reloading then
		local u = (now - reloadStart) / math.max(reloadDuration, 0.01)
		local timeline = if reloadWasEmpty then d.TIMELINE_RELOAD_EMPTY else d.TIMELINE_RELOAD
		action = WeaponAnim.sample(timeline, u)
		local magOutAt, magInAt = if reloadWasEmpty then 0.24 else 0.30, if reloadWasEmpty then 0.46 else 0.56
		local cues = if reloadWasEmpty then d.RELOAD_EMPTY_SOUNDS else d.RELOAD_SOUNDS
		if cues then
			-- gun animations pass: per-weapon cues (shell by shell, break-open, rocket); stage = cues already played
			local nextCue = cues[reloadSoundStage + 1]
			if nextCue and u >= nextCue.t then
				reloadSoundStage += 1
				Fx.playSlot(nextCue.slot)
			end
		elseif reloadSoundStage < 1 and u >= magOutAt then
			reloadSoundStage = 1
			Fx.playSlot("MAG_OUT")
		elseif reloadSoundStage < 2 and u >= magInAt then
			reloadSoundStage = 2
			Fx.playSlot("MAG_IN")
		elseif reloadSoundStage < 3 and reloadWasEmpty and u >= 0.88 then
			reloadSoundStage = 3
			Fx.playSlot("BOLT")
		end
	elseif now < equipStart + d.EQUIP_TIME and switch.swapAt < equipStart then
		action = WeaponAnim.sample(d.TIMELINE_EQUIP, (now - equipStart) / d.EQUIP_TIME)
	elseif d.TIMELINE_FIRE and d.FIRE_ANIM_TIME and now - lastShotAt < d.FIRE_ANIM_TIME then
		-- gun animations pass: pump after each shot, katana slash
		action = WeaponAnim.sample(d.TIMELINE_FIRE, (now - lastShotAt) / d.FIRE_ANIM_TIME)
	end

	-- hip -> ADS: AimPoint ends up centred, VM_ADS_DEPTH in front of the camera
	local h = d.VM_HIP_OFFSET
	local hip = CFrame.new(h.x, h.y, h.z)
	local ads = CFrame.new(0, 0, -d.VM_ADS_DEPTH) * CFrame.new(-currentVm.aimLocal)
	local eased = adsAlpha * adsAlpha * (3 - 2 * adsAlpha)
	local gunLocal = hip:Lerp(ads, eased)
		* switchCF
		* CFrame.new(bobX, bobY - dip, 0)
		* CFrame.Angles(
			math.rad(swayPitch + punchPitch),
			math.rad(swayYaw),
			math.rad(feel.tiltDeg * F.SLIDE_ROLL_SCALE + strafeRoll)
		)
		* poseCFrame(sprintPose)
		* poseCFrame(tacPose)
		* poseCFrame(slidePose)
		* poseCFrame(action)
		* CFrame.new(0, 0, punchZ)

	if now >= hitStopUntil then -- run item 8: the gun holds still for a few frames on a headshot kill
		Viewmodel.update(currentVm, camera.CFrame, camera.CFrame * gunLocal, action, now)
	end
end

---------------------------------------------------------------------------------------------------- equip / unequip

local function unequip()
	if not active then
		return
	end
	active = false
	def = nil
	vm = nil
	sightAlt = false
	ThermalSight.update(false)
	fireHeld, adsHeld, adsToggled, reloadRequested, semiArmed = false, false, false, false, false
	reloading = false
	for _, v in slotVms do
		Viewmodel.destroy(v)
	end
	table.clear(slotVms)
	table.clear(slotDefs)
	table.clear(slotAmmo)
	table.clear(pendingSlots)
	loadoutIds = {}
	Fx.stop()
	CameraFeelController.setZoom(nil, 0)
	MovementController.setAimSpeedMult(1)
	UserInputService.MouseDeltaSensitivity = baseSensitivity
	if sprintBlockSent then
		sprintBlockSent = false
		MovementController.setSprintBlocked(false)
	end
	RecoilAdapter.reset()
	hiddenGun = nil
	table.clear(hiddenParts)
end

-- Builds every slot's viewmodel and shows `slot`. Ammo predictions start full; the equipped slot reads the server's attributes.
local function equipLoadout(ids: { string }, slot: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	if active then
		unequip()
	end
	local first: WeaponDef? = nil
	for i, id in ids do
		local d = WeaponKits.defFor(player, id) :: WeaponDef? -- D-110: same kit numbers as the server
		if d then
			slotDefs[i] = d
			slotVms[i] = Viewmodel.create(camera, id)
			Viewmodel.setVisible(slotVms[i], false, camera)
			slotAmmo[i] = { mag = d.MAG_SIZE, reserve = d.RESERVE_MAX }
			first = first or d
		end
	end
	if first == nil then
		return
	end
	if slotDefs[slot] == nil then
		slot = cycleSlot(slot, 1)
	end
	loadoutIds = table.clone(ids)
	local newDef = slotDefs[slot]
	def, vm = newDef, slotVms[slot]
	sightAlt = false
	Viewmodel.setVisible(slotVms[slot], true, camera)
	active = true
	local now = os.clock()
	switch = switcher.initial(slot)
	Fx.start(newDef.SHELL_MAX, newDef.IMPACT_HOLE_MAX, SoundConfig.weaponSounds(newDef.SOUND_SET))
	Fx.setSounds(SoundConfig.weaponSounds(newDef.SOUND_SET))
	Fx.playSlot("RAISE")
	RecoilAdapter.setMode(newDef.RECOIL_APPLY_MODE)
	magMax = newDef.MAG_SIZE
	if player:GetAttribute("WeaponSlot") == slot then
		mag = attrNumber("AmmoMag") or magMax
		reserve = attrNumber("AmmoReserve") or newDef.RESERVE_MAX
	else
		mag, reserve = magMax, newDef.RESERVE_MAX
		sendSlot(slot, now)
	end
	reloading = false
	adsAlpha, adsWasOn, bloom = 0, false, 0
	recoil = WeaponMath.newRecoil()
	pendingPitch, pendingYaw = 0, 0
	swayYaw, swayYawVel, swayPitch, swayPitchVel = 0, 0, 0, 0
	punchZ, punchZVel, punchPitch, punchPitchVel = 0, 0, 0, 0
	strafeRoll, strafeRollVel = 0, 0
	bobAmp, sprintAlpha, tacAlpha, slideAlpha = 0, 0, 0, 0
	nextFireAt, lastShotAt, sprintOutUntil = 0, -10, 0
	equipStart = now
	needReconcile = false
	baseSensitivity = MenuState.get().sensitivity
end

local function onLoadoutAttribute()
	local ids: { string } = {}
	local any = false
	for i, name in SLOT_ATTRS do
		local id = player:GetAttribute(name)
		if type(id) == "string" and id ~= "" then
			ids[i] = id
			any = true
		end
	end
	if not any then
		unequip()
		return
	end
	local same = active
	for i = 1, #SLOT_ATTRS do
		if ids[i] ~= loadoutIds[i] then
			same = false
		end
	end
	if not same then
		local slot = player:GetAttribute("WeaponSlot")
		equipLoadout(ids, if type(slot) == "number" then slot else 1)
	end
end

-- Queues a switch to `slot` (processed in the next frame, in order: spamming is fine).
local function requestSlot(slot: number)
	if active and slotDefs[slot] then
		table.insert(pendingSlots, slot)
	end
end

---------------------------------------------------------------------------------------------------- input

local function onFireAction(
	_name: string,
	inputState: Enum.UserInputState,
	_input: InputObject
): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		fireHeld = true
		semiArmed = true
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		fireHeld = false
	end
	return Enum.ContextActionResult.Sink
end

local function onAimAction(_name: string, inputState: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if input.UserInputType == Enum.UserInputType.Touch then
		if inputState == Enum.UserInputState.Begin then
			adsToggled = not adsToggled -- touch: toggle (decision 5 only fixes KBM as hold)
		end
	elseif inputState == Enum.UserInputState.Begin then
		adsHeld = true
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		adsHeld = false
	end
	return Enum.ContextActionResult.Sink
end

local function onReloadAction(
	_name: string,
	inputState: Enum.UserInputState,
	_input: InputObject
): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		reloadRequested = true
	end
	return Enum.ContextActionResult.Sink
end

-- D-122: switch between the two sights of an Ironwork / Flip Glass kit (N / D-pad left)
local function onSightSwapAction(
	_name: string,
	inputState: Enum.UserInputState,
	_input: InputObject
): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	local d = def
	if not active or d == nil or not kitFx(d).swap then
		return Enum.ContextActionResult.Pass
	end
	sightAlt = not sightAlt
	Fx.playSlot("ADS_IN")
	local toast = script.Parent.Parent:FindFirstChild("Hud") and script.Parent.Parent.Hud:FindFirstChild("NoticeToast")
	if toast and toast:IsA("ModuleScript") then
		(require(toast) :: any).show(if sightAlt then "Second sight" else "Main sight")
	end
	return Enum.ContextActionResult.Sink
end

-- D-104: gamepad Y is shared with the tracker phone: a TAP swaps (on release), a hold of padHoldTime s runs the hook.
local padHoldHook: (() -> ())? = nil
local padHoldTime = 0.35
local padYPress = 0
local padYDown = false
local padYUsed = false

function WeaponController.setPadHoldY(fn: (() -> ())?, holdTime: number?)
	padHoldHook = fn
	padHoldTime = holdTime or padHoldTime
end

local function onSlotAction(name: string, inputState: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if input and input.KeyCode == Enum.KeyCode.ButtonY and padHoldHook then
		if inputState == Enum.UserInputState.Begin then
			padYPress += 1
			local my = padYPress
			padYDown, padYUsed = true, false
			task.delay(padHoldTime, function()
				local hook = padHoldHook
				if my == padYPress and padYDown and hook then
					padYUsed = true
					hook()
				end
			end)
		elseif inputState == Enum.UserInputState.End then
			padYDown = false
			if not padYUsed then
				requestSlot(cycleSlot(switch.wanted, 1))
			end
		else
			padYDown = false
		end
		return Enum.ContextActionResult.Sink
	end
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Sink
	end
	if name == "SoB_Slot1" then
		requestSlot(1)
	elseif name == "SoB_Slot2" then
		requestSlot(2)
	elseif input.KeyCode == Enum.KeyCode.ButtonY or name == "SoB_SlotNext" then
		requestSlot(cycleSlot(switch.wanted, 1))
	end
	return Enum.ContextActionResult.Sink
end

local function bindInputs()
	local priority = Enum.ContextActionPriority.High.Value
	ContextActionService:BindActionAtPriority("SoB_Slot1", onSlotAction, false, priority, Enum.KeyCode.One)
	ContextActionService:BindActionAtPriority("SoB_Slot2", onSlotAction, false, priority, Enum.KeyCode.Two)
	ContextActionService:BindActionAtPriority("SoB_SlotNext", onSlotAction, true, priority, Enum.KeyCode.ButtonY)
	ContextActionService:SetTitle("SoB_SlotNext", "Swap")
	ContextActionService:SetPosition("SoB_SlotNext", UDim2.new(1, -250, 1, -230))
	-- mouse wheel: up = previous slot, down = next (with two slots both simply swap)
	UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if processed or input.UserInputType ~= Enum.UserInputType.MouseWheel or not active then
			return
		end
		if player:GetAttribute("MenuOpen") == true then
			return
		end
		requestSlot(cycleSlot(switch.wanted, if input.Position.Z > 0 then -1 else 1))
	end)
	ContextActionService:BindActionAtPriority(
		"SoB_Fire",
		onFireAction,
		true,
		priority,
		Enum.UserInputType.MouseButton1,
		Enum.KeyCode.ButtonR2
	)
	ContextActionService:BindActionAtPriority(
		"SoB_Aim",
		onAimAction,
		true,
		priority,
		Enum.UserInputType.MouseButton2,
		Enum.KeyCode.ButtonL2
	)
	KeyBind.bind("SoB_Reload", "reload", onReloadAction, true, { Enum.KeyCode.ButtonX }, priority, function()
		ContextActionService:SetTitle("SoB_Reload", "Reload")
	end)
	KeyBind.bind("SoB_SightSwap", "sightSwap", onSightSwapAction, false, { Enum.KeyCode.DPadLeft }, priority)
	-- gap step 25: our touch buttons (TouchLayout) run these through KeyBind's registry
	KeyBind.register("SoB_Fire", onFireAction)
	KeyBind.register("SoB_Aim", onAimAction)
	KeyBind.register("SoB_SlotNext", onSlotAction)
	ContextActionService:SetTitle("SoB_Fire", "Fire")
	ContextActionService:SetTitle("SoB_Aim", "Aim")
	ContextActionService:SetTitle("SoB_Reload", "Reload")
	-- Touch button placement (best effort, UNVERIFIED layout)
	ContextActionService:SetPosition("SoB_Fire", UDim2.new(1, -90, 1, -150))
	ContextActionService:SetPosition("SoB_Aim", UDim2.new(1, -170, 1, -230))
	ContextActionService:SetPosition("SoB_Reload", UDim2.new(1, -250, 1, -150))
end

---------------------------------------------------------------------------------------------------- remotes

local function connectRemotes()
	local folder = ReplicatedStorage:WaitForChild(WeaponConfig.REMOTES_FOLDER, 15)
	if folder == nil then
		warn("[WeaponController] weapon remotes not found: shooting unavailable")
		return
	end
	fireRemote = folder:WaitForChild("FireWeapon", 5) :: RemoteEvent?
	reloadRemote = folder:WaitForChild("Reload", 5) :: RemoteEvent?
	switchRemote = folder:WaitForChild("SwitchWeapon", 5) :: RemoteEvent?
	local confirm = folder:WaitForChild("HitConfirm", 5)
	local fx = folder:WaitForChild("WeaponFx", 5)

	if confirm and confirm:IsA("RemoteEvent") then
		confirm.OnClientEvent:Connect(function(id: any, kind: any)
			if type(id) ~= "number" or type(kind) ~= "string" then
				return
			end
			local wasPredicted = predicted[id]
			if wasPredicted then
				predicted[id] = nil
				predictedCount -= 1
			end
			if kind == "kill" or kind == "headkill" then
				-- run item 8: soft thump on every kill; a distinct wet crack + tiny hit-stop / camera kick on headshot kills
				Fx.playSlot("KILL")
				if kind == "headkill" then
					Fx.playSlot("HEADSHOT_KILL")
					if FxSettings.hitStop() then
						hitStopUntil = os.clock() + KILL_HITSTOP
						pendingPitch += KILL_KICK_DEG
					end
				end
				HudController.showHitMarker(kind == "headkill")
			elseif not wasPredicted and (kind == "hit" or kind == "head") then
				showHitFeedback(kind == "head")
			end
		end)
	end

	-- D-039 rockets: every client draws the flight and the blast (the shooter too, from its own muzzle)
	local explosion = folder:WaitForChild("ExplosionFx", 5)
	if explosion and explosion:IsA("RemoteEvent") then
		explosion.OnClientEvent:Connect(function(shooter: any, origin: any, impact: any, flight: any, radius: any)
			if typeof(origin) ~= "Vector3" or typeof(impact) ~= "Vector3" then
				return
			end
			if type(flight) ~= "number" or type(radius) ~= "number" or flight ~= flight or radius ~= radius then
				return
			end
			local from = origin
			if shooter == player and vm then
				from = (vm :: any).muzzle.WorldPosition
			elseif typeof(shooter) == "Instance" and shooter:IsA("Player") then
				local gun = shooter.Character and shooter.Character:FindFirstChild(GUN_MODEL_TP)
				local muzzle = gun and gun:FindFirstChild("Muzzle", true)
				if muzzle and muzzle:IsA("Attachment") then
					from = muzzle.WorldPosition
				end
			end
			Fx.rocket(from, impact, math.clamp(flight, 0, 5), math.clamp(radius, 0, 60), os.clock())
		end)
	end
	-- D-045 Arc Caster: the server sends the bolt's points (first hit, then each jump); every client draws jagged arcs
	local chain = folder:WaitForChild("ChainFx", 5)
	if chain and chain:IsA("RemoteEvent") then
		local ARC_COLOR = Color3.fromRGB(140, 210, 255)
		local ARC_SEGMENTS = 4
		local ARC_JITTER = 0.6 -- studs
		local function arc(a: Vector3, b: Vector3, now: number)
			local prev = a
			for i = 1, ARC_SEGMENTS do
				local t = i / ARC_SEGMENTS
				local p = a:Lerp(b, t)
				if i < ARC_SEGMENTS then
					p += Vector3.new(
						(math.random() - 0.5) * 2 * ARC_JITTER,
						(math.random() - 0.5) * 2 * ARC_JITTER,
						(math.random() - 0.5) * 2 * ARC_JITTER
					)
				end
				Fx.tracer(prev, p, now, ARC_COLOR, true)
				prev = p
			end
		end
		chain.OnClientEvent:Connect(function(shooter: any, origin: any, points: any)
			if typeof(origin) ~= "Vector3" or type(points) ~= "table" or #points > 16 then
				return
			end
			local from = origin
			if shooter == player and vm then
				from = (vm :: any).muzzle.WorldPosition
			end
			local now = os.clock()
			for _, p in points do
				if typeof(p) ~= "Vector3" then
					return
				end
				arc(from, p, now)
				from = p
			end
		end)
	end
	-- camera shake from nearby blasts (any source: rockets, the boss slam)
	Fx.setBlastHook(function(pos: Vector3, radius: number)
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local dist = (camera.CFrame.Position - pos).Magnitude
		local strength = math.clamp(1 - dist / math.max(1, radius * 4), 0, 1)
		if strength > 0 then
			pendingPitch += strength * 2.5
			pendingYaw += (rng() - 0.5) * strength * 3
		end
	end)

	if fx and fx:IsA("UnreliableRemoteEvent") then
		local maxDist = (WeaponConfig.get(WeaponConfig.DEFAULT_WEAPON_ID) :: WeaponDef).FX_MAX_DIST
		fx.OnClientEvent:Connect(function(shooter: any, origin: any, hitPos: any, surface: any)
			if typeof(shooter) ~= "Instance" or not shooter:IsA("Player") or shooter == player then
				return
			end
			if typeof(origin) ~= "Vector3" or typeof(hitPos) ~= "Vector3" or type(surface) ~= "number" then
				return
			end
			local camera = Workspace.CurrentCamera
			if camera == nil or not active or (origin - camera.CFrame.Position).Magnitude > maxDist then
				return
			end
			local now = os.clock()
			local from = origin
			local gun = shooter.Character and shooter.Character:FindFirstChild(GUN_MODEL_TP)
			local muzzle = gun and gun:FindFirstChild("Muzzle", true)
			if muzzle and muzzle:IsA("Attachment") then
				from = muzzle.WorldPosition
			end
			Fx.otherFlash(from, now)
			Fx.tracer(from, hitPos, now, nil, nil, CamoStyle.forPlayer(shooter))
			local back = from - hitPos
			if surface == 0 then
				Fx.impact(hitPos, back, STONE, "world")
			elseif surface == 1 then
				Fx.impact(hitPos, back, BLOOD, "zombie")
			end
		end)
	end
end

---------------------------------------------------------------------------------------------------- public API

-- Starts the weapon system. Call only after the main menu has closed (Main.client does).
function WeaponController.start()
	if started then
		return
	end
	started = true
	bindInputs()
	task.spawn(connectRemotes)
	for _, name in { "AmmoMag", "AmmoReserve" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			needReconcile = true
		end)
	end
	for _, name in SLOT_ATTRS do
		player:GetAttributeChangedSignal(name):Connect(onLoadoutAttribute)
	end
	RunService:BindToRenderStep(FRAME_NAME, Enum.RenderPriority.Camera.Value + 1, onFrame)
	RunService:BindToRenderStep(VIEW_NAME, Enum.RenderPriority.Camera.Value + 2, onView)
	onLoadoutAttribute()
end

function WeaponController.isAiming(): boolean
	return active and adsAlpha > 0.5
end

function WeaponController.getAdsAlpha(): number
	return adsAlpha
end

-- Current spread half-angle in degrees (0 with no weapon).
function WeaponController.getSpreadDeg(): number
	return if active then spreadNow else 0
end

-- Lowers the gun and blocks firing / aiming / reloading while true (Adrenaline Shot inject, D-021). D-104: several
-- things may lower it at once (the inject, the tracker phone), so each passes its own reason; the gun comes back up
-- when no reason is left. No reason = "adrenaline" (the original caller).
local holsterReasons: { [string]: boolean } = {}
function WeaponController.setHolstered(on: boolean, reason: string?)
	holsterReasons[reason or "adrenaline"] = if on then true else nil
	holstered = next(holsterReasons) ~= nil
end

-- Equipped slot (the gun shown) and whether a switch is in progress.
function WeaponController.getSlot(): (number, boolean)
	return switch.shown, not switcher.canFire(switch)
end

return WeaponController
