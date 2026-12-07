--!strict
-- MovementController (client): player movement (architecture/movement.md, D-014 APPROVED). Binds input, reads sensors, runs the
-- pure MovementStateMachine every frame and pushes the result into the character through CharacterAdapter.
-- Client-authoritative by design (zero input lag); the server's MovementGuard only corrects impossible movement.
--
-- Public API (spec section 3): start(), getState(), isSprinting(), getFeel(), StateChanged.
-- Extras: Landed signal, getStamina(), setSprintBlocked() (WeaponController fire/ADS hook), setSprintMode().
-- Sprint mode ("Hold" | "Toggle" | "Auto", default MovementConfig.SPRINT_MODE) follows the Settings panel (MenuState).
-- Tactical sprint: double-tap sprint, or (Toggle / Auto) one press while already sprinting.
-- Server-written Player attributes read here: MoveSpeedMult, MoveStaminaMult (default 1), LifeState (nil = alive).
--
-- Frame order: BindToRenderStep at Input + 1, i.e. after the default ControlModule has written Humanoid:Move, so ours wins
-- (Humanoid docs: default control scripts overwrite Move() every frame).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("MovementConfig"))
local LastStandConfig = require(Shared:WaitForChild("LastStandConfig"))
local MovementMath = require(Shared:WaitForChild("MovementMath"))
local MovementStateMachine = require(Shared:WaitForChild("MovementStateMachine"))
local Signal = require(Shared:WaitForChild("Signal"))
local ZombieBodyConfig = require(Shared:WaitForChild("ZombieBodyConfig"))
local ZombieBodyLogic = require(Shared:WaitForChild("ZombieBodyLogic"))
local CharacterAdapter = require(script.Parent:WaitForChild("CharacterAdapter"))
local MenuState = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("MenuState"))

export type FeelState = {
	state: string,
	speed01: number,
	bobPhase: number,
	tiltDeg: number,
	landingImpulse: number,
	lookDelta: Vector2,
	tacSprint: boolean,
	speed: number, -- horizontal speed the machine is driving (studs/s)
	strafe: number, -- -1..1 sideways move input (viewmodel tilt)
}

local mm = MovementMath.new(Config)
local machine = MovementStateMachine.new(Config, mm)

local player = Players.LocalPlayer
local ZERO = Vector3.zero
local RENDER_STEP_NAME = "SoB_Movement"
local MAX_FRAME_DT = 0.1 -- a long hitch must not become a giant physics step
local TOUCH_JUMP_HOLD = 0.25 -- s: a touch jump press counts as "held" this long (mantle from the air)

local MovementController = {}
MovementController.StateChanged = Signal.new() -- (newMode: string, oldMode: string)
MovementController.Landed = Signal.new() -- (impactSpeed: number)

local started = false
local state: MovementStateMachine.State = machine.initial()
local rig: CharacterAdapter.Rig? = nil
local controls: any = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

-- input
local sprintHeld = false
local sprintToggled = false
local jumpKeyHeld = false
local touchJumpUntil = 0
local pressSprint, pressCrouch, pressJump, pressTac = false, false, false, false
local lastSprintPressAt = -10
local sprintBlocked = false
local sprintMode: string = Config.SPRINT_MODE
local leanSpeedMult = 1 -- D-049: set by CameraFeelController while peeking
local aimSpeedMult = 1 -- set by WeaponController while aiming down sights (gun ADS_MOVE_MULT, Glide Stock)
local refillPending = false -- refillStamina(): applied next frame with the then-current MoveStaminaMult

-- movement bookkeeping
local lastDir = Vector3.new(0, 0, -1)
local slideDir = Vector3.new(0, 0, -1)
local airDir = Vector3.new(0, 0, -1)
local feetOffset = 3 -- root centre height above the feet; re-measured while grounded (R6 and R15 differ)
local lastAirFall = 0
local mantleStart = ZERO
local mantleTarget = ZERO
local mantleForward = ZERO
local pendingLedge: Vector3? = nil
local jumpSignal: RBXScriptConnection? = nil

-- feel
local bobPhase = 0
local landingDip = 0
local tiltDeg = 0
local lastYaw, lastPitch = 0, 0
local feel: FeelState = {
	state = "Idle",
	speed01 = 0,
	bobPhase = 0,
	tiltDeg = 0,
	landingImpulse = 0,
	lookDelta = Vector2.zero,
	tacSprint = false,
	speed = 0,
	strafe = 0,
}

-- debug HUD (Config.DEBUG_MOVEMENT_HUD)
local hudLabel: TextLabel? = nil
local lastEventText = "-"
local lastEventAt = 0
local lastLedgeText = "-"
local lastErrorAt = -10

local BOB_MODES: { [string]: boolean } = { Walk = true, Sprint = true, Crouch = true }

---------------------------------------------------------------------------------------------------- helpers

local function flatten(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude < 1e-3 then
		return ZERO
	end
	return f.Unit
end

local function numberAttribute(name: string, default: number): number
	local v = player:GetAttribute(name)
	if type(v) == "number" and v == v and v > 0 then
		return v
	end
	return default
end

-- PlayerStateService does not exist yet: a missing LifeState attribute counts as alive.
local function isLocked(humanoid: Humanoid): boolean
	local life = player:GetAttribute("LifeState")
	if life ~= nil and life ~= "Alive" then
		return true
	end
	return humanoid.Health <= 0
end

local function isSolid(hit: RaycastResult?): boolean
	if hit == nil then
		return false
	end
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	return model == nil or model:FindFirstChildOfClass("Humanoid") == nil -- zombies and players are not ledges
end

---------------------------------------------------------------------------------------------------- character handling

local function refreshRig(): CharacterAdapter.Rig?
	local character = player.Character
	if character == nil then
		rig = nil
		return nil
	end
	if rig and rig.character == character and character.Parent ~= nil then
		return rig
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or root == nil or not root:IsA("BasePart") then
		return nil -- still loading; try again next frame
	end
	local newRig: CharacterAdapter.Rig = { character = character, humanoid = humanoid, root = root }
	CharacterAdapter.prepare(newRig)
	-- run item 2: movement probes (floor, mantle, headroom) ignore zombies, so a zombie is never a ledge to mantle onto
	local ignore: { Instance } = { character }
	for _, name in { "Zombies", "LocalZombieFx" } do
		local f = Workspace:FindFirstChild(name)
		if f then
			table.insert(ignore, f)
		end
	end
	rayParams.FilterDescendantsInstances = ignore
	state = machine.initial()
	bobPhase, landingDip, tiltDeg, lastAirFall = 0, 0, 0, 0
	if jumpSignal then
		jumpSignal:Disconnect()
	end
	-- Mobile: the default jump button sets Humanoid.Jump; turn it into our own jump press.
	jumpSignal = humanoid:GetPropertyChangedSignal("Jump"):Connect(function()
		if humanoid.Jump then
			humanoid.Jump = false
			if UserInputService:GetLastInputType() == Enum.UserInputType.Touch then
				pressJump = true
				touchJumpUntil = os.clock() + TOUCH_JUMP_HOLD
			end
		end
	end)
	rig = newRig
	return newRig
end

---------------------------------------------------------------------------------------------------- sensors

-- Ledge probe (spec section 4, Mantle): wall at low height, free above the maximum, standable top, room on top.
-- Returns the ledge height above the feet, whether there is room to stand, and the root target position.
local function probeLedge(r: CharacterAdapter.Rig, forward: Vector3): (number?, boolean, Vector3?)
	local pos = r.root.Position
	local feetY = pos.Y - feetOffset
	local reach = Config.MANTLE_REACH + 1 -- from the root centre; the root is about 1 stud from the wall when touching it

	local lowOrigin = Vector3.new(pos.X, feetY + Config.MANTLE_MIN_HEIGHT - 0.3, pos.Z)
	local wall = Workspace:Raycast(lowOrigin, forward * reach, rayParams)
	if not isSolid(wall) then
		return nil, false, nil
	end
	local wallHit = wall :: RaycastResult

	local topY = feetY + Config.MANTLE_MAX_HEIGHT + 0.5
	local blocked = Workspace:Raycast(Vector3.new(pos.X, topY, pos.Z), forward * (wallHit.Distance + 0.6), rayParams)
	if isSolid(blocked) then
		return nil, false, nil -- wall is taller than the mantle limit
	end

	local down = Workspace:Raycast(
		Vector3.new(wallHit.Position.X, topY, wallHit.Position.Z) + forward * 1.0,
		Vector3.new(0, -(Config.MANTLE_MAX_HEIGHT + 0.5 + 1), 0),
		rayParams
	)
	if not isSolid(down) or (down :: RaycastResult).Normal.Y < 0.7 then
		return nil, false, nil
	end
	local top = down :: RaycastResult
	local height = top.Position.Y - feetY
	local ceiling =
		Workspace:Raycast(top.Position + Vector3.new(0, 0.1, 0), Vector3.new(0, Config.MANTLE_CLEARANCE, 0), rayParams)
	local target = Vector3.new(top.Position.X, top.Position.Y + feetOffset, top.Position.Z)
	return height, ceiling == nil, target
end

---------------------------------------------------------------------------------------------------- debug HUD

local function buildHud()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MovementDebugHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1000
	local label = Instance.new("TextLabel")
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.BackgroundTransparency = 0.4
	label.Position = UDim2.fromOffset(8, 8)
	label.Size = UDim2.fromOffset(360, 190)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.Code
	label.TextSize = 14
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Text = ""
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	hudLabel = label
end

local function updateHud(r: CharacterAdapter.Rig, grounded: boolean)
	local label = hudLabel
	if label == nil then
		return
	end
	local v = r.root.AssemblyLinearVelocity
	local recent = if os.clock() - lastEventAt < 2 then lastEventText else "-"
	label.Text = string.format(
		"state   %s (%.2fs)\nspeed   target %.1f | actual %.1f\nvert    vy %.1f  floor %s\ngrounded %s  stamina %.2f / %.2f\nsprint  %s held %s toggled %s\ntac     %.2fs  recharge %.2fs\nevent   %s\nledge   %s",
		state.mode,
		state.modeTime,
		state.speed,
		Vector3.new(v.X, 0, v.Z).Magnitude,
		v.Y,
		r.humanoid.FloorMaterial.Name,
		tostring(grounded),
		state.stamina.value,
		mm.staminaMax((numberAttribute("MoveStaminaMult", 1) * numberAttribute("PerkStaminaMult", 1))),
		sprintMode,
		tostring(sprintHeld),
		tostring(sprintToggled),
		state.tacTime,
		state.tacCooldown,
		recent,
		lastLedgeText
	)
end

---------------------------------------------------------------------------------------------------- frame

local function handleEvents(r: CharacterAdapter.Rig, events: { string }, mag: number, dir: Vector3, flatLook: Vector3)
	for _, e in events do
		lastEventText, lastEventAt = e, os.clock()
		if e == "Jump" or e == "CoyoteJump" or e == "SlideJump" then
			local carry = if mag > 0.01 then dir elseif e == "SlideJump" then slideDir else lastDir
			airDir = if carry.Magnitude > 0.01 then carry else flatLook
			CharacterAdapter.launch(r, airDir, state.speed, mm.jumpVelocity(Workspace.Gravity))
		elseif e == "SlideStart" then
			local v = r.root.AssemblyLinearVelocity
			local travel = flatten(Vector3.new(v.X, 0, v.Z))
			local d = if travel ~= ZERO then travel elseif lastDir ~= ZERO then lastDir else flatLook
			slideDir = d
		elseif e == "MantleStart" then
			mantleStart = r.root.Position
			mantleTarget = pendingLedge or (mantleStart + Vector3.new(0, 3, 0))
			mantleForward = if mag > 0.01 then dir else flatLook
			CharacterAdapter.beginMantle(r)
		elseif e == "MantleEnd" then
			CharacterAdapter.setMantlePose(r, mantleTarget)
			CharacterAdapter.endMantle(r, mantleForward, state.speed)
		elseif e == "Land" then
			landingDip = math.max(landingDip, mm.landingDip(state.landImpact))
			MovementController.Landed.fire(state.landImpact)
		end
	end
end

-- Run item 2: "no standing on zombies". If the ground right under the player is a living zombie (its hitboxes), slide the
-- player off it (velocity away from the zombie + a small hop) and ignore jump / crouch presses for a moment, so players can
-- neither camp on heads nor hop / crouch on them. Heads are already non-collidable with players (collision groups); this
-- covers the shoulders. Client side because the player's own character is client-simulated. UNVERIFIED in Studio.
local zombieParams = RaycastParams.new()
zombieParams.FilterType = Enum.RaycastFilterType.Include
local lastPush = 0
local zombieJumpBlockUntil = 0

local function zombieUnderFeet(r: CharacterAdapter.Rig): BasePart?
	local zombies = Workspace:FindFirstChild("Zombies")
	if zombies == nil then
		return nil
	end
	zombieParams.FilterDescendantsInstances = { zombies }
	local reach = r.humanoid.HipHeight + r.root.Size.Y / 2 + ZombieBodyConfig.PUSH_RAY_EXTRA
	local hit = Workspace:Raycast(r.root.Position, Vector3.new(0, -reach, 0), zombieParams)
	if hit == nil then
		return nil
	end
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	if model == nil or model:GetAttribute("Dead") == true then
		return nil
	end
	local zroot = model:FindFirstChild("HumanoidRootPart")
	return if zroot and zroot:IsA("BasePart") then zroot else nil
end

-- Returns true while jump / crouch input must be ignored (on a zombie, or just pushed off one).
local function pushOffZombies(r: CharacterAdapter.Rig, flatLook: Vector3): boolean
	local now = os.clock()
	if now - lastPush < ZombieBodyConfig.PUSH_COOLDOWN then
		return now < zombieJumpBlockUntil
	end
	local zroot = zombieUnderFeet(r)
	if zroot == nil then
		return now < zombieJumpBlockUntil
	end
	lastPush = now
	zombieJumpBlockUntil = now + ZombieBodyConfig.PUSH_BLOCK_JUMP
	local p, z = r.root.Position, zroot.Position
	local vx, vy, vz = ZombieBodyLogic.pushVelocity(
		p.X,
		p.Z,
		z.X,
		z.Z,
		ZombieBodyConfig.PUSH_SPEED,
		ZombieBodyConfig.PUSH_UP,
		flatLook.X,
		flatLook.Z
	)
	local v = r.root.AssemblyLinearVelocity
	r.root.AssemblyLinearVelocity = Vector3.new(vx, math.max(v.Y, vy), vz)
	r.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	return true
end

local function onFrame(dtRaw: number)
	local dt = math.min(dtRaw, MAX_FRAME_DT)
	local r = refreshRig()
	local camera = Workspace.CurrentCamera
	if r == nil or camera == nil then
		pressSprint, pressCrouch, pressJump, pressTac = false, false, false, false
		return
	end

	-- ---- inputs
	local camCF = camera.CFrame
	local flatLook = flatten(camCF.LookVector)
	if flatLook == ZERO then
		flatLook = lastDir
	end
	local flatRight = flatten(camCF.RightVector)
	local mv = if controls then controls:GetMoveVector() :: Vector3 else ZERO
	local world = flatRight * mv.X + flatLook * -mv.Z
	local mag = math.min(1, Vector3.new(mv.X, 0, mv.Z).Magnitude)
	local dir = if mag > 0.01 and world.Magnitude > 1e-3 then world.Unit else ZERO
	-- Sprint cone: measured against the character's facing as well as the camera, whichever is closer, so a fast mouse turn
	-- (camera snaps, body follows a frame later) never pushes the move direction out of the cone.
	local facing = flatten(r.root.CFrame.LookVector)
	local forwardDot = 0
	if dir ~= ZERO then
		forwardDot = dir:Dot(flatLook)
		if facing ~= ZERO then
			forwardDot = math.max(forwardDot, dir:Dot(facing))
		end
	end

	if sprintToggled and state.mode ~= "Slide" and state.mode ~= "Air" and (mag <= 0.01 or sprintBlocked) then
		sprintToggled = false -- a toggled sprint ends when the player stops, aims or fires
	end
	local jumpHeld = jumpKeyHeld or os.clock() < touchJumpUntil
	local inputs: MovementStateMachine.Inputs = {
		moveMag = mag,
		forwardDot = forwardDot,
		sprintWanted = sprintMode == "Auto" or sprintHeld or sprintToggled,
		sprintPressed = pressSprint,
		tacPressed = pressTac,
		crouchPressed = pressCrouch,
		jumpPressed = pressJump,
		jumpHeld = jumpHeld,
		locked = isLocked(r.humanoid),
		sprintBlocked = sprintBlocked,
		speedMult = numberAttribute("MoveSpeedMult", 1)
			* numberAttribute("PerkSpeedMult", 1)
			* numberAttribute("StoryCarryMult", 1) -- D-128 story carry step
			* leanSpeedMult
			* aimSpeedMult,
		staminaMult = (numberAttribute("MoveStaminaMult", 1) * numberAttribute("PerkStaminaMult", 1)),
	}
	if pushOffZombies(r, flatLook) then
		inputs.jumpPressed = false
		inputs.jumpHeld = false
		inputs.crouchPressed = false
		pressJump = false
	end
	local wantedLedge = pressJump or mm.bufferOpen(state.sincePress) or (state.mode == "Air" and jumpHeld)
	pressSprint, pressCrouch, pressJump, pressTac = false, false, false, false

	-- ---- sensors
	local grounded = r.humanoid.FloorMaterial ~= Enum.Material.Air
	local floorHit = Workspace:Raycast(r.root.Position, Vector3.new(0, -Config.GROUND_RAY_LENGTH, 0), rayParams)
	if grounded and floorHit then
		feetOffset = r.root.Position.Y - floorHit.Position.Y
	end
	local headroomClear = true
	if state.mode == "Crouch" or state.mode == "Slide" then
		headroomClear = Workspace:Raycast(r.root.Position, Vector3.new(0, Config.HEADROOM_CHECK, 0), rayParams) == nil
	end
	local slopeSin = 0
	if state.mode == "Slide" and floorHit then
		local n = floorHit.Normal
		slopeSin = mm.slopeSinDownhill(n.X, n.Y, n.Z, slideDir.X, slideDir.Z)
	end
	local ledgeHeight: number? = nil
	local ledgeClear = false
	pendingLedge = nil
	if
		wantedLedge
		and state.mode ~= "Locked"
		and state.mode ~= "Mantle"
		and state.mode ~= "Slide"
		and state.mode ~= "Crouch"
	then
		local forward = if dir ~= ZERO then dir else flatLook
		ledgeHeight, ledgeClear, pendingLedge = probeLedge(r, forward)
		lastLedgeText = if ledgeHeight
			then string.format("%.1f studs, clear=%s", ledgeHeight, tostring(ledgeClear))
			else "none"
	end
	local sensors: MovementStateMachine.Sensors = {
		grounded = grounded,
		slopeSin = slopeSin,
		headroomClear = headroomClear,
		ledgeHeight = ledgeHeight,
		ledgeClear = ledgeClear,
		fallSpeed = lastAirFall,
		horizontalSpeed = Vector3.new(r.root.AssemblyLinearVelocity.X, 0, r.root.AssemblyLinearVelocity.Z).Magnitude,
	}

	-- ---- state machine
	if refillPending then
		refillPending = false
		local filled = table.clone(state)
		filled.stamina = mm.newStamina(inputs.staminaMult)
		state = filled
	end
	local previous = state
	local ok, result = pcall(machine.step, state, inputs, sensors, dt)
	if not ok then
		if os.clock() - lastErrorAt > 2 then
			warn("[MovementController] state machine error, resetting: " .. tostring(result))
			lastErrorAt = os.clock()
		end
		state = machine.initial()
		return
	end
	state = result :: MovementStateMachine.State
	if state.mode ~= previous.mode then
		MovementController.StateChanged.fire(state.mode, previous.mode)
	end
	if previous.mode == "Mantle" and state.mode ~= "Mantle" and table.find(state.events, "MantleEnd") == nil then
		CharacterAdapter.endMantle(r, ZERO, 0) -- interrupted (locked): give the Humanoid back
	end
	handleEvents(r, state.events, mag, dir, flatLook)

	-- ---- apply to the character
	local mode = state.mode
	if mode == "Locked" then
		-- gap step 5 (2026-12-05): a downed player crawls slowly
		if player:GetAttribute("LifeState") == "Downed" and dir ~= ZERO and LastStandConfig.CRAWL_SPEED > 0 then
			CharacterAdapter.drive(r, dir, LastStandConfig.CRAWL_SPEED)
		else
			CharacterAdapter.halt(r)
		end
	elseif mode == "Mantle" then
		local alpha = mm.mantleAlpha(state.modeTime)
		local up = math.min(1, alpha * 1.6) -- rise first, then move over the edge
		local over = math.max(0, (alpha - 0.3) / 0.7)
		local y = mantleStart.Y + (mantleTarget.Y - mantleStart.Y) * up
		local x = mantleStart.X + (mantleTarget.X - mantleStart.X) * over
		local z = mantleStart.Z + (mantleTarget.Z - mantleStart.Z) * over
		CharacterAdapter.setMantlePose(r, Vector3.new(x, y, z))
	elseif mode == "Slide" then
		CharacterAdapter.setHorizontalVelocity(r, slideDir, state.speed)
		CharacterAdapter.drive(r, slideDir, state.speed)
	elseif mode == "Air" then
		local d = if dir ~= ZERO then dir else airDir
		airDir = d
		CharacterAdapter.setHorizontalVelocity(r, d, state.speed)
		CharacterAdapter.drive(r, d, state.speed)
		lastAirFall = math.max(0, -r.root.AssemblyLinearVelocity.Y)
	else
		if dir ~= ZERO then
			lastDir = dir
			CharacterAdapter.drive(r, dir, state.speed)
		elseif state.speed > 0.5 then
			CharacterAdapter.drive(r, lastDir, state.speed) -- short skid so stopping follows the decel curve
		else
			CharacterAdapter.drive(r, ZERO, 0)
		end
	end

	-- ---- feel values (read by CameraFeelController and, later, the viewmodel)
	local velocity = r.root.AssemblyLinearVelocity
	local horizontal = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	if BOB_MODES[mode] and grounded then
		-- driven by the machine's smooth speed; the measured velocity only limits it (walking into a wall), never adds noise
		bobPhase += math.min(state.speed, horizontal + 2) * dt / Config.BOB_STRIDE
	end
	landingDip = mm.recoverDip(landingDip, dt)
	local tiltTarget = if mode == "Slide" then Config.SLIDE_TILT_DEG * Config.FEEL_SCALE else 0
	tiltDeg += (tiltTarget - tiltDeg) * mm.lerpFactor(dt, Config.TILT_TAU)
	local look = camCF.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local pitch = math.asin(math.clamp(look.Y, -1, 1))
	local dYaw = (yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi
	local dPitch = pitch - lastPitch
	lastYaw, lastPitch = yaw, pitch
	feel.state = mode
	feel.speed01 = math.clamp(state.speed / Config.SPRINT_SPEED, 0, 1)
	feel.bobPhase = bobPhase
	feel.tiltDeg = tiltDeg
	feel.landingImpulse = landingDip
	feel.lookDelta = Vector2.new(dYaw, dPitch) -- radians moved this frame (viewmodel sway)
	feel.tacSprint = state.tacTime > 0
	feel.speed = state.speed
	feel.strafe = math.clamp(mv.X, -1, 1)

	if hudLabel then
		updateHud(r, grounded)
	end
end

---------------------------------------------------------------------------------------------------- input binding

local function keycodes(names: { string }): { Enum.KeyCode }
	local out: { Enum.KeyCode } = {}
	for _, name in names do
		local item = (Enum.KeyCode :: any)[name]
		if item then
			table.insert(out, item)
		end
	end
	return out
end

local function concat(a: { Enum.KeyCode }, b: { Enum.KeyCode }): { any }
	local out: { any } = {}
	for _, v in a do
		table.insert(out, v)
	end
	for _, v in b do
		table.insert(out, v)
	end
	return out
end

local function onSprintAction(
	_name: string,
	inputState: Enum.UserInputState,
	input: InputObject
): Enum.ContextActionResult
	local isKeyboard = input.UserInputType == Enum.UserInputType.Keyboard
	local hold = isKeyboard and sprintMode == "Hold"
	if inputState == Enum.UserInputState.Begin then
		pressSprint = true
		local now = os.clock()
		-- tactical sprint: a double tap in any mode; in Toggle / Auto (and gamepad / touch) one press while already sprinting
		if now - lastSprintPressAt <= Config.TAC_DOUBLE_TAP_WINDOW or (not hold and state.mode == "Sprint") then
			pressTac = true
		end
		lastSprintPressAt = now
		if hold then
			sprintHeld = true
		else
			sprintToggled = true -- Toggle: a press starts sprint; it ends when you stop moving, aim or fire
		end
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		sprintHeld = false
	end
	return Enum.ContextActionResult.Sink
end

local function onCrouchAction(
	_name: string,
	inputState: Enum.UserInputState,
	_input: InputObject
): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		pressCrouch = true
	end
	return Enum.ContextActionResult.Sink
end

local function onJumpAction(
	_name: string,
	inputState: Enum.UserInputState,
	_input: InputObject
): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		pressJump = true
		jumpKeyHeld = true
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		jumpKeyHeld = false
	end
	return Enum.ContextActionResult.Sink
end

local function bindInputs()
	local b = Config.BINDINGS
	local priority = Enum.ContextActionPriority.High.Value -- above the default controls so Shift etc. are ours
	-- 2026-12-05: the keyboard key comes from SETTINGS > KEY BINDS (KeyBind); gamepad buttons stay fixed
	KeyBind.bind("SoB_Sprint", "sprint", onSprintAction, true, keycodes(b.SPRINT_GAMEPAD), priority, function()
		ContextActionService:SetTitle("SoB_Sprint", b.MOBILE_SPRINT_TITLE)
	end)
	KeyBind.bind("SoB_Crouch", "crouch", onCrouchAction, true, keycodes(b.CROUCH_GAMEPAD), priority)
	-- Gap step 25 (2026-12-05): no CAS touch button, but TouchLayout draws a Jump button that calls this action — the
	-- default mobile jump button stays hidden with our rig (Device Simulator: phone players could not jump or mantle).
	ContextActionService:BindActionAtPriority(
		"SoB_Jump",
		onJumpAction,
		false,
		priority,
		table.unpack(concat(keycodes(b.JUMP_KEYS), keycodes(b.JUMP_GAMEPAD)))
	)
	KeyBind.register("SoB_Jump", onJumpAction) -- gap step 25: TouchLayout's Jump button
	-- Touch button labels / placement (best effort; created only on touch devices). UNVERIFIED layout.
	ContextActionService:SetTitle("SoB_Sprint", b.MOBILE_SPRINT_TITLE)
	ContextActionService:SetTitle("SoB_Crouch", b.MOBILE_CROUCH_TITLE)
	ContextActionService:SetPosition("SoB_Sprint", UDim2.new(1, -95, 1, -250))
	ContextActionService:SetPosition("SoB_Crouch", UDim2.new(1, -180, 1, -170))
end

---------------------------------------------------------------------------------------------------- public API

-- Starts movement. Call only after the main menu has closed (Main.client does): it takes over the controls, the camera
-- mode and the Humanoid.
function MovementController.start()
	if started then
		return
	end
	started = true
	pcall(function()
		player.CameraMode = Enum.CameraMode.LockFirstPerson -- spec: first-person camera
	end)
	task.spawn(function()
		local ok = pcall(function()
			local scripts = player:WaitForChild("PlayerScripts", 10)
			local module = scripts and scripts:WaitForChild("PlayerModule", 10)
			if module then
				controls = (require(module :: ModuleScript) :: any):GetControls()
			end
		end)
		if not ok or controls == nil then
			warn("[MovementController] PlayerModule controls not found: move input unavailable")
		end
	end)
	bindInputs()
	MovementController.setSprintMode(MenuState.get().sprintMode)
	MenuState.changed.connect(function()
		local wanted = MenuState.get().sprintMode
		if wanted ~= sprintMode then
			MovementController.setSprintMode(wanted)
		end
	end)
	-- 2026-12-05: never on touch-only devices — it covers the left touch buttons (Device Simulator check)
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if Config.DEBUG_MOVEMENT_HUD and not touchOnly then
		buildHud()
	end
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Input.Value + 1, onFrame)
end

function MovementController.getState(): string
	return state.mode
end

function MovementController.isSprinting(): boolean
	return state.mode == "Sprint"
end

-- Viewmodel / camera hook. The same table is updated in place every frame; copy what you need.
function MovementController.getFeel(): FeelState
	return feel
end

-- Current stamina and its maximum (seconds of sprint).
function MovementController.getStamina(): (number, number)
	return state.stamina.value,
		mm.staminaMax((numberAttribute("MoveStaminaMult", 1) * numberAttribute("PerkStaminaMult", 1)))
end

-- Refills stamina to the maximum on the next frame (Adrenaline Shot boost, D-021). Uses MoveStaminaMult as it is then.
function MovementController.refillStamina()
	refillPending = true
end

-- CameraFeelController hook (D-049): extra speed multiplier while leaning (1 = none, client-side slowdown only).
function MovementController.setLeanSpeedMult(mult: number)
	leanSpeedMult = if mult == mult then math.clamp(mult, 0.1, 1) else 1
end

-- WeaponController hook: walk-speed multiplier while aiming down sights (1 = none, client-side slowdown only).
function MovementController.setAimSpeedMult(mult: number)
	aimSpeedMult = if mult == mult then math.clamp(mult, 0.1, 1) else 1
end

-- WeaponController hook: true while firing / aiming down sights (sprint is refused).
function MovementController.setSprintBlocked(blocked: boolean)
	sprintBlocked = blocked
end

-- Sprint mode: "Hold" | "Toggle" | "Auto" (anything else = MovementConfig.SPRINT_MODE). Normally set from Settings.
function MovementController.setSprintMode(mode: string)
	if mode ~= "Hold" and mode ~= "Toggle" and mode ~= "Auto" then
		mode = Config.SPRINT_MODE
	end
	sprintMode = mode
	sprintHeld, sprintToggled = false, false
end

return MovementController
