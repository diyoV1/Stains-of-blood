--!strict
-- WeaponController (client): the first gun's input, aiming, spread, recoil, viewmodel, reload animation, ammo prediction, hit
-- feedback and other players' effects (architecture/weapons.md sections 3 and 6, D-015 APPROVED). The server is authoritative:
-- the client only sends INTENT (origin, direction, shotId, claim) through FireWeapon / Reload and predicts everything cosmetic.
--
-- Public API (spec section 2): start(), isAiming(), getAdsAlpha(), getSpreadDeg().
-- Start it after the main menu closed (Main.client does, same MenuOpen pattern as movement). The weapon is equipped while the
-- server-written Player attribute WeaponId is set; AmmoMag / AmmoReserve / Reloading are server truth, the local mag is only a
-- prediction that is reset to the attribute whenever no shot is in flight.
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

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MovementConfig = require(Shared:WaitForChild("MovementConfig"))
local WeaponAnim = require(Shared:WaitForChild("WeaponAnim"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local WeaponMath = require(Shared:WaitForChild("WeaponMath"))
local ClientRoot = script.Parent.Parent
local CameraFeelController = require(ClientRoot:WaitForChild("Movement"):WaitForChild("CameraFeelController"))
local MovementController = require(ClientRoot:WaitForChild("Movement"):WaitForChild("MovementController"))
local HudController = require(ClientRoot:WaitForChild("Hud"):WaitForChild("HudController"))
local RecoilAdapter = require(script.Parent:WaitForChild("RecoilAdapter"))
local Viewmodel = require(script.Parent:WaitForChild("Viewmodel"))
local Fx = require(script.Parent:WaitForChild("WeaponFxClient"))

type WeaponDef = WeaponConfig.WeaponDef

local player = Players.LocalPlayer
local random = Random.new()
local function rng(): number
	return random:NextNumber()
end

local FRAME_NAME = "SoB_Weapon"
local VIEW_NAME = "SoB_WeaponView"
local GUN_MODEL_TP = "TestRifle_TP" -- ThirdPersonGun.MODEL_NAME (server)
local MAX_FRAME_DT = 0.1
local RECONCILE_IDLE = 0.3 -- s without a shot before the predicted ammo is reset to the server's
local RELOAD_REJECT_CHECK = 0.5 -- s after which a reload the server never confirmed is cancelled
local DRY_FIRE_RETRY = 0.25 -- s between dry-fire clicks
local TRACER_FAR = 300 -- studs: tracer length when the local ray hits nothing
local BLOCKED_STATES: { [string]: boolean } = { Sprint = true, Slide = true, Mantle = true, Locked = true }
local LOWERED_STATES: { [string]: boolean } = { Sprint = true, Slide = true, Mantle = true }
local BOB_STATES: { [string]: boolean } = { Walk = true, Sprint = true, Crouch = true }
local BLOOD = Color3.fromRGB(110, 14, 14)
local STONE = Color3.fromRGB(150, 150, 150)

local WeaponController = {}

local started = false
local active = false
local def: WeaponDef? = nil
local vm: Viewmodel.VM? = nil
local fireRemote: RemoteEvent? = nil
local reloadRemote: RemoteEvent? = nil

-- input
local fireHeld = false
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
local baseSensitivity = 1

-- viewmodel springs
local swayYaw, swayYawVel = 0, 0
local swayPitch, swayPitchVel = 0, 0
local punchZ, punchZVel = 0, 0
local punchPitch, punchPitchVel = 0, 0
local bobAmp = 0
local sprintAlpha = 0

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
	local life = player:GetAttribute("LifeState")
	if life ~= nil and life ~= "Alive" then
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
	reloadDuration = if reloadWasEmpty then d.RELOAD_EMPTY_TIME else d.RELOAD_TIME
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
	local result = Workspace:Raycast(origin, dir * d.MAX_RANGE, rayParams)

	local claim: number? = nil
	local hitZombie = false
	local isHead = false
	if result then
		claim = zombieIdOf(result.Instance)
		hitZombie = claim ~= nil
		isHead = hitZombie and result.Instance.Name == "Head"
	end

	mag -= 1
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
	Fx.playSlot("FIRE")
	Fx.playSlot("FIRE_TAIL")
	local handleCF = currentVm.handle.CFrame
	local r = rng()
	Fx.shell(
		currentVm.ejection.WorldCFrame,
		handleCF:VectorToWorldSpace(Vector3.new(6 + r * 3, 3 + rng() * 2, (rng() - 0.5) * 3)),
		Vector3.new(rng() * 30 - 15, rng() * 30 - 15, rng() * 30 - 15),
		now
	)
	if d.TRACER_EVERY > 0 and shotsFired % d.TRACER_EVERY == 0 then
		local hitPos = if result then result.Position else origin + dir * TRACER_FAR
		Fx.tracer(currentVm.muzzle.WorldPosition, hitPos, now)
	end
	if result then
		if hitZombie then
			Fx.impact(result.Position, result.Normal, BLOOD, "zombie")
		else
			local part = result.Instance
			local color = if part:IsA("Terrain") then STONE else (part :: BasePart).Color
			Fx.impact(result.Position, result.Normal, color, "world")
			if part:IsA("BasePart") and part.Anchored and not part:IsA("Terrain") then
				Fx.hole(result.Position, result.Normal)
			end
		end
	end

	-- recoil, bloom and the viewmodel punch
	local kickPitch, kickYaw
	recoil, kickPitch, kickYaw = WeaponMath.recoilStep(recoil, d, adsAlpha > 0.5, rng)
	pendingPitch += kickPitch
	pendingYaw += kickYaw
	bloom = WeaponMath.bloomStep(bloom, d)
	punchZ = math.min(0.16, punchZ + 0.07)
	punchPitch = math.min(3, punchPitch + 1.1)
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

	-- the player's own view change since last frame: pulling down counts toward recoil recovery
	local playerPitch = RecoilAdapter.measure(camera)
	if playerPitch < 0 then
		recoil = WeaponMath.recoilCompensate(recoil, -playerPitch)
	end

	-- gates (spec section 6): no fire / ADS while sprinting, sliding, mantling, locked, in the menu or equipping
	local wantFire = fireHeld and alive and not menuOpen
	local wantAds = (adsHeld or adsToggled) and alive and not menuOpen
	if (wantFire or wantAds) and moveState == "Sprint" then
		sprintOutUntil = now + d.SPRINT_OUT_TIME -- movement ends the sprint (setSprintBlocked), then we wait SPRINT_OUT_TIME
	end
	local blockSprint = wantFire or wantAds
	if blockSprint ~= sprintBlockSent then
		sprintBlockSent = blockSprint
		MovementController.setSprintBlocked(blockSprint)
	end
	local equipping = now < equipStart + d.EQUIP_TIME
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
		Fx.playSlot(if adsWanted then "ADS_IN" else "ADS_OUT")
	end
	CameraFeelController.setZoom(d.ADS_FOV, adsAlpha)
	local scale = WeaponMath.adsSensitivityScale(MovementConfig.FOV_BASE, d.ADS_FOV)
	UserInputService.MouseDeltaSensitivity = baseSensitivity * (1 + (scale - 1) * adsAlpha)

	-- fire
	if not wantFire then
		emptyHandled = false
	elseif canAct and not reloading and now >= nextFireAt then
		if mag <= 0 then
			if not emptyHandled then
				emptyHandled = true
				Fx.playSlot("DRY")
				beginReload(now)
			end
			nextFireAt = now + DRY_FIRE_RETRY
		else
			local interval = 60 / d.RPM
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
	if needReconcile and now - lastShotAt > RECONCILE_IDLE and not reloading then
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
	punchZ, punchZVel = WeaponMath.springStep(punchZ, punchZVel, 0, 14, 0.55, dt)
	punchPitch, punchPitchVel = WeaponMath.springStep(punchPitch, punchPitchVel, 0, 14, 0.55, dt)

	-- bob (figure-8 from the movement bob phase), quieter in ADS
	local bobTarget = if BOB_STATES[moveState] then feel.speed01 else 0
	bobAmp += (bobTarget - bobAmp) * (1 - math.exp(-dt / 0.1))
	local bobScale = d.VM_BOB_SCALE * bobAmp * (1 - (1 - d.VM_BOB_ADS_MULT) * adsAlpha)
	local bobX = math.sin(feel.bobPhase * 2 * math.pi) * d.VM_BOB_AMP_X * bobScale
	local bobY = math.sin(feel.bobPhase * 4 * math.pi) * d.VM_BOB_AMP_Y * bobScale
	local dip = feel.landingImpulse * 0.8

	-- lowered pose while sprinting / sliding / mantling
	local sprintTarget = if LOWERED_STATES[moveState] then 1 else 0
	sprintAlpha = WeaponMath.approachAlpha(sprintAlpha, sprintTarget == 1, dt, 0.2)
	local sprintPose = WeaponAnim.scaleMotion(WeaponAnim.fromKey(d.POSE_SPRINT), sprintAlpha)

	-- equip / reload animation
	local action = WeaponAnim.identity()
	if reloading then
		local u = (now - reloadStart) / math.max(reloadDuration, 0.01)
		local timeline = if reloadWasEmpty then d.TIMELINE_RELOAD_EMPTY else d.TIMELINE_RELOAD
		action = WeaponAnim.sample(timeline, u)
		local magOutAt, magInAt = if reloadWasEmpty then 0.24 else 0.30, if reloadWasEmpty then 0.46 else 0.56
		if reloadSoundStage < 1 and u >= magOutAt then
			reloadSoundStage = 1
			Fx.playSlot("MAG_OUT")
		elseif reloadSoundStage < 2 and u >= magInAt then
			reloadSoundStage = 2
			Fx.playSlot("MAG_IN")
		elseif reloadSoundStage < 3 and reloadWasEmpty and u >= 0.88 then
			reloadSoundStage = 3
			Fx.playSlot("BOLT")
		end
	elseif now < equipStart + d.EQUIP_TIME then
		action = WeaponAnim.sample(d.TIMELINE_EQUIP, (now - equipStart) / d.EQUIP_TIME)
	end

	-- hip -> ADS: AimPoint ends up centred, VM_ADS_DEPTH in front of the camera
	local h = d.VM_HIP_OFFSET
	local hip = CFrame.new(h.x, h.y, h.z)
	local ads = CFrame.new(0, 0, -d.VM_ADS_DEPTH) * CFrame.new(-currentVm.aimLocal)
	local eased = adsAlpha * adsAlpha * (3 - 2 * adsAlpha)
	local gunLocal = hip:Lerp(ads, eased)
		* CFrame.new(bobX, bobY - dip, 0)
		* CFrame.Angles(math.rad(swayPitch + punchPitch), math.rad(swayYaw), math.rad(feel.tiltDeg * 0.6))
		* poseCFrame(sprintPose)
		* poseCFrame(action)
		* CFrame.new(0, 0, punchZ)

	Viewmodel.update(currentVm, camera.CFrame, camera.CFrame * gunLocal, action, now)
end

---------------------------------------------------------------------------------------------------- equip / unequip

local function unequip()
	if not active then
		return
	end
	active = false
	def = nil
	fireHeld, adsHeld, adsToggled, reloadRequested = false, false, false, false
	reloading = false
	if vm then
		Viewmodel.destroy(vm)
		vm = nil
	end
	Fx.stop()
	CameraFeelController.setZoom(nil, 0)
	UserInputService.MouseDeltaSensitivity = baseSensitivity
	if sprintBlockSent then
		sprintBlockSent = false
		MovementController.setSprintBlocked(false)
	end
	RecoilAdapter.reset()
	hiddenGun = nil
	table.clear(hiddenParts)
end

local function equip(weaponId: string)
	local newDef = WeaponConfig.get(weaponId)
	local camera = Workspace.CurrentCamera
	if newDef == nil or camera == nil then
		return
	end
	if active then
		unequip()
	end
	def = newDef
	active = true
	local now = os.clock()
	vm = Viewmodel.create(camera)
	Fx.start(newDef.SHELL_MAX, newDef.IMPACT_HOLE_MAX, newDef.SOUNDS)
	RecoilAdapter.setMode(newDef.RECOIL_APPLY_MODE)
	magMax = attrNumber("AmmoMagMax") or newDef.MAG_SIZE
	mag = attrNumber("AmmoMag") or magMax
	reserve = attrNumber("AmmoReserve") or newDef.RESERVE_MAX
	reloading = false
	adsAlpha, adsWasOn, bloom = 0, false, 0
	recoil = WeaponMath.newRecoil()
	pendingPitch, pendingYaw = 0, 0
	swayYaw, swayYawVel, swayPitch, swayPitchVel = 0, 0, 0, 0
	punchZ, punchZVel, punchPitch, punchPitchVel = 0, 0, 0, 0
	bobAmp, sprintAlpha = 0, 0
	nextFireAt, lastShotAt, sprintOutUntil = 0, -10, 0
	equipStart = now
	needReconcile = false
	baseSensitivity = UserInputService.MouseDeltaSensitivity
end

local function onWeaponAttribute()
	local id = player:GetAttribute("WeaponId")
	if type(id) == "string" and id ~= "" then
		if not active or (def and def.id ~= id) then
			equip(id)
		end
	else
		unequip()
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

local function bindInputs()
	local priority = Enum.ContextActionPriority.High.Value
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
	ContextActionService:BindActionAtPriority(
		"SoB_Reload",
		onReloadAction,
		true,
		priority,
		Enum.KeyCode.R,
		Enum.KeyCode.ButtonX
	)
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
				Fx.playSlot("KILL")
				HudController.showHitMarker(kind == "headkill")
			elseif not wasPredicted and (kind == "hit" or kind == "head") then
				showHitFeedback(kind == "head")
			end
		end)
	end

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
			Fx.tracer(from, hitPos, now)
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
	player:GetAttributeChangedSignal("WeaponId"):Connect(onWeaponAttribute)
	RunService:BindToRenderStep(FRAME_NAME, Enum.RenderPriority.Camera.Value + 1, onFrame)
	RunService:BindToRenderStep(VIEW_NAME, Enum.RenderPriority.Camera.Value + 2, onView)
	onWeaponAttribute()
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

return WeaponController
