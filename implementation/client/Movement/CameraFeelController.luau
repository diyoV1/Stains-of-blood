--!strict
-- CameraFeelController (client): first-person movement feel (architecture/movement.md section 5) - sprint / slide FOV kick,
-- head bob, slide tilt, crouch / slide camera lowering, landing dip. Presentation only; all numbers are in MovementConfig and
-- the formulas in MovementMath. Runs at RenderPriority.Camera + 1, i.e. after the default camera has placed the camera.
-- Sound slots (MovementConfig.SOUND_*) play only when a SoundId is set; they are empty placeholders for now.
-- FEEL_SCALE (MovementConfig) scales every effect; a future "reduce motion" setting should lower it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = table.clone(require(Shared:WaitForChild("MovementConfig"))) -- own copy: FEEL_SCALE follows the settings
local MovementMath = require(Shared:WaitForChild("MovementMath"))
local PeekConfig = require(Shared:WaitForChild("PeekConfig"))
local PeekLogic = require(Shared:WaitForChild("PeekLogic"))
local MovementController = require(script.Parent:WaitForChild("MovementController"))
-- run item 5: the player's field-of-view setting shifts the base camera FOV (kicks and ADS zoom stay on top of it)
local MenuState = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("MenuState"))
local FxSettings = require(Shared:WaitForChild("FxSettings"))
local BASE_FEEL = Config.FEEL_SCALE
MenuState.changed.connect(function() -- D-132 reduce motion
	Config.FEEL_SCALE = BASE_FEEL * FxSettings.motion()
end)

local mm = MovementMath.new(Config)
local RENDER_STEP_NAME = "SoB_CameraFeel"
local MAX_FRAME_DT = 0.1
local BREATH_COOLDOWN = 4 -- s between low-stamina breath sounds
local BOB_MODES: { [string]: boolean } = { Walk = true, Sprint = true, Crouch = true }

local CameraFeelController = {}

local started = false
local bobAmp = 0
local dropCurrent = 0
local lastFootstep = 0
local lastBreathAt = -100
local sounds: { [string]: Sound } = {}
local slideLoop: Sound? = nil
local zoomFov: number? = nil -- set by setZoom (weapon ADS); nil = no zoom
local zoomAlpha = 0
local fovSpring = Config.FOV_BASE -- movement FOV (spring position, degrees)
local fovSpringVel = 0
local fovOffset = 0 -- extra degrees from setFovOffset (Adrenaline Shot boost), springs in with the movement FOV
-- shoulder peek (D-042): lean -1 (left) .. 1 (right)
local peekAlpha = 0
local peekToggle = 0 -- current lean in toggle mode
local peekPressed: string? = nil -- key pressed since the last frame (toggle mode)
local touchLeft, touchRight = false, false -- D-049: on-screen lean buttons held (touch screens)
local peekRayParams = RaycastParams.new()
peekRayParams.FilterType = Enum.RaycastFilterType.Exclude

-- Plays a sound slot if it has an id. Sounds are created lazily and reused.
local function slotSound(slot: string): Sound?
	local id = (Config :: any)[slot]
	if type(id) ~= "string" or id == "" then
		return nil
	end
	local sound = sounds[slot]
	if sound == nil then
		sound = Instance.new("Sound")
		sound.Name = slot
		sound.SoundId = id
		sound.Parent = SoundService
		sounds[slot] = sound
	end
	return sound
end

local function playSlot(slot: string)
	local sound = slotSound(slot)
	if sound then
		sound:Play()
	end
end

local function onStateChanged(newMode: string, oldMode: string)
	if newMode == "Slide" then
		playSlot("SOUND_SLIDE_START")
		local loop = slotSound("SOUND_SLIDE_LOOP")
		if loop then
			loop.Looped = true
			loop:Play()
			slideLoop = loop
		end
	elseif oldMode == "Slide" and slideLoop then
		slideLoop:Stop()
		slideLoop = nil
	end
	if newMode == "Mantle" then
		playSlot("SOUND_MANTLE")
	end
end

local function footstepSlot(mode: string): string
	if mode == "Sprint" then
		return "SOUND_FOOTSTEP_SPRINT"
	elseif mode == "Crouch" then
		return "SOUND_FOOTSTEP_CROUCH"
	end
	return "SOUND_FOOTSTEP_WALK"
end

local function keyHeld(keyName: string, padName: string): boolean
	local key = (Enum.KeyCode :: any)[keyName]
	if key ~= nil and UserInputService:IsKeyDown(key) then
		return true
	end
	local pad = if padName ~= "" then (Enum.KeyCode :: any)[padName] else nil
	if pad ~= nil and UserInputService:GetGamepadConnected(Enum.UserInputType.Gamepad1) then
		return UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, pad)
	end
	return false
end

-- Can the player lean right now? Not while typing, in a menu, downed, or sprinting / sliding / airborne / mantling.
local function peekAllowed(mode: string): boolean
	if PeekConfig.BLOCKED_STATES[mode] or UserInputService:GetFocusedTextBox() ~= nil then
		return false
	end
	local player = Players.LocalPlayer
	if player == nil then
		return true
	end
	local life = player:GetAttribute("LifeState")
	return player:GetAttribute("MenuOpen") ~= true and (life == nil or life == "Alive")
end

-- Sideways camera offset for this frame, pulled in so the camera never goes into a wall (the server also checks that
-- the shot origin can see the head).
local function peekOffset(camera: Camera, alpha: number): number
	if alpha == 0 then
		return 0
	end
	local side = if alpha > 0 then 1 else -1
	local exclude: { Instance } = { camera }
	local character = Players.LocalPlayer and Players.LocalPlayer.Character
	if character then
		table.insert(exclude, character)
	end
	peekRayParams.FilterDescendantsInstances = exclude
	local hit = Workspace:Raycast(
		camera.CFrame.Position,
		camera.CFrame.RightVector * side * (PeekConfig.OFFSET + PeekConfig.WALL_GAP),
		peekRayParams
	)
	return PeekLogic.offset(alpha, PeekConfig.OFFSET, if hit then hit.Distance else nil, PeekConfig.WALL_GAP)
end

local function onFrame(dtRaw: number)
	local dt = math.min(dtRaw, MAX_FRAME_DT)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local feel = MovementController.getFeel()
	local mode = feel.state

	-- FOV: the sprint / tactical sprint / slide kick runs on a damped spring (FOV_SPRING_*: a short "punch" instead of a slow
	-- lerp), then is blended toward the weapon zoom (setZoom) by the weapon's own eased ADS progress, so aiming has no spring
	-- lag. This is the only place that writes Camera.FieldOfView.
	fovSpring, fovSpringVel = mm.springStep(
		fovSpring,
		fovSpringVel,
		mm.fovTarget(mode, feel.tacSprint) + fovOffset * Config.FEEL_SCALE + (MenuState.get().fov - Config.FOV_BASE),
		Config.FOV_SPRING_FREQ,
		Config.FOV_SPRING_DAMPING,
		dt
	)
	local fov = fovSpring
	local zoom = zoomFov
	if zoom ~= nil and zoomAlpha > 0 then
		fov += (zoom - fov) * zoomAlpha
	end
	camera.FieldOfView = math.clamp(fov, 1, 120)

	-- bob: amplitude follows speed on the ground only, faded so it never pops
	local ampTarget = if BOB_MODES[mode] then feel.speed01 else 0
	bobAmp += (ampTarget - bobAmp) * mm.lerpFactor(dt, Config.BOB_FADE_TAU)
	local bobX, bobY = mm.bobOffsets(feel.bobPhase, bobAmp)

	-- crouch / slide lowering
	local dropTarget = 0
	if mode == "Crouch" then
		dropTarget = Config.CROUCH_CAMERA_DROP
	elseif mode == "Slide" then
		dropTarget = Config.SLIDE_CAMERA_DROP
	end
	dropCurrent += (dropTarget * Config.FEEL_SCALE - dropCurrent) * mm.lerpFactor(dt, Config.CAMERA_DROP_TAU)

	-- shoulder peek (D-042): Q / E slide the camera sideways and roll it; the gun follows the camera
	local peekTarget = 0
	if peekAllowed(mode) then
		local left = touchLeft or keyHeld(KeyBind.key("peekLeft").Name, PeekConfig.GAMEPAD_LEFT)
		local right = touchRight or keyHeld(KeyBind.key("peekRight").Name, PeekConfig.GAMEPAD_RIGHT)
		local peekMode = string.lower(MenuState.get().peekMode) -- D-049 setting: "hold" | "toggle"
		peekToggle = PeekLogic.target(peekMode, left, right, peekPressed, peekToggle)
		peekTarget = peekToggle
	else
		peekToggle = 0
	end
	peekPressed = nil
	peekAlpha = PeekLogic.step(peekAlpha, peekTarget, PeekConfig.SPEED, dt)
	local leanX = peekOffset(camera, peekAlpha)
	-- D-049: you walk slower while leaning
	MovementController.setLeanSpeedMult(1 - math.abs(peekAlpha) * (1 - PeekConfig.LEAN_SPEED_MULT))

	camera.CFrame = camera.CFrame
		* CFrame.new(bobX + leanX, bobY - dropCurrent - feel.landingImpulse, 0)
		* CFrame.Angles(0, 0, math.rad(feel.tiltDeg - peekAlpha * PeekConfig.ROLL_DEG)) -- positive roll = lean left

	-- footsteps: one per vertical bob cycle (two per stride) while bobbing
	local step = math.floor(feel.bobPhase * 2)
	if step ~= lastFootstep then
		lastFootstep = step
		if BOB_MODES[mode] and bobAmp > 0.2 then
			playSlot(footstepSlot(mode))
		end
	end

	-- low stamina breath
	if mode == "Sprint" then
		local value = MovementController.getStamina()
		if value < Config.LOW_STAMINA_BREATH and os.clock() - lastBreathAt > BREATH_COOLDOWN then
			lastBreathAt = os.clock()
			playSlot("SOUND_BREATH_LOW_STAMINA")
		end
	end
end

-- Weapon zoom (ADS): the FOV goal becomes lerp(normal goal, fov, alpha). fov = nil or alpha = 0 releases the zoom. alpha is the
-- weapon's own eased ADS progress (0..1). Call every frame while a weapon is equipped; the single FOV writer stays this module.
function CameraFeelController.setZoom(fov: number?, alpha: number)
	zoomFov = fov
	zoomAlpha = if fov == nil then 0 else math.clamp(alpha, 0, 1)
end

-- Extra FOV in degrees added to the movement FOV goal (0 = none). Used by the Adrenaline Shot boost (D-021).
function CameraFeelController.setFovOffset(degrees: number)
	fovOffset = if degrees == degrees then degrees else 0
end

-- Current lean, -1 (left) .. 1 (right).
function CameraFeelController.getPeek(): number
	return peekAlpha
end

-- D-049: two on-screen lean buttons for touch screens (hold = lean in Hold mode, tap = switch in Toggle mode).
-- Plain GUI buttons, not ContextActionService, so Q / E on a keyboard keep working untouched.
local function buildTouchButtons()
	local player = Players.LocalPlayer
	local playerGui = player and player:WaitForChild("PlayerGui", 10)
	if playerGui == nil then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_PeekTouch"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = playerGui
	local function button(text: string, pos: { number }, side: string)
		local b = Instance.new("TextButton")
		b.Name = "Peek" .. side
		b.Text = text
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Size = UDim2.fromOffset(PeekConfig.TOUCH_SIZE, PeekConfig.TOUCH_SIZE)
		b.Position = UDim2.new(1, pos[1], 1, pos[2])
		b.BackgroundColor3 = Color3.fromRGB(20, 12, 12)
		b.BackgroundTransparency = 0.35
		b.TextColor3 = Color3.fromRGB(235, 220, 210)
		b.TextScaled = true
		b.AutoButtonColor = false
		b.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = b
		local function set(held: boolean)
			if side == "Left" then
				touchLeft = held
			else
				touchRight = held
			end
			b.BackgroundTransparency = if held then 0.1 else 0.35
		end
		b.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				set(true)
				peekPressed = string.lower(side)
			end
		end)
		b.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				set(false)
			end
		end)
	end
	button("<", PeekConfig.TOUCH_LEFT_POSITION, "Left")
	button(">", PeekConfig.TOUCH_RIGHT_POSITION, "Right")
	local function refresh()
		gui.Enabled = player:GetAttribute("MenuOpen") ~= true and not UserInputService.KeyboardEnabled
	end
	player:GetAttributeChangedSignal("MenuOpen"):Connect(refresh)
	refresh()
end

-- Start after the main menu has closed (Main.client): it takes the camera FOV back from the menu scene.
function CameraFeelController.start()
	if started then
		return
	end
	started = true
	MovementController.StateChanged.connect(onStateChanged)
	MovementController.Landed.connect(function(impact: number)
		if impact >= Config.LAND_DIP_MIN_IMPACT then
			playSlot("SOUND_LAND")
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		local name = input.KeyCode.Name
		if
			name == KeyBind.key("peekLeft").Name or (PeekConfig.GAMEPAD_LEFT ~= "" and name == PeekConfig.GAMEPAD_LEFT)
		then
			peekPressed = "left"
		elseif
			name == KeyBind.key("peekRight").Name
			or (PeekConfig.GAMEPAD_RIGHT ~= "" and name == PeekConfig.GAMEPAD_RIGHT)
		then
			peekPressed = "right"
		end
	end)
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, onFrame)
	if UserInputService.TouchEnabled then
		buildTouchButtons()
	end
end

return CameraFeelController
