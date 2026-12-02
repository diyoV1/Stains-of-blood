--!strict
-- CameraFeelController (client): first-person movement feel (architecture/movement.md section 5) - sprint / slide FOV kick,
-- head bob, slide tilt, crouch / slide camera lowering, landing dip. Presentation only; all numbers are in MovementConfig and
-- the formulas in MovementMath. Runs at RenderPriority.Camera + 1, i.e. after the default camera has placed the camera.
-- Sound slots (MovementConfig.SOUND_*) play only when a SoundId is set; they are empty placeholders for now.
-- FEEL_SCALE (MovementConfig) scales every effect; a future "reduce motion" setting should lower it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("MovementConfig"))
local MovementMath = require(Shared:WaitForChild("MovementMath"))
local MovementController = require(script.Parent:WaitForChild("MovementController"))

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

local function onFrame(dtRaw: number)
	local dt = math.min(dtRaw, MAX_FRAME_DT)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local feel = MovementController.getFeel()
	local mode = feel.state

	-- FOV: sprint / slide kick, blended toward the weapon zoom (setZoom) so the kick is suppressed while aiming. This is the only
	-- place that writes Camera.FieldOfView.
	local fovGoal = mm.fovTarget(mode)
	local zoom = zoomFov
	local tau = Config.FOV_LERP_TAU
	if zoom ~= nil and zoomAlpha > 0 then
		fovGoal += (zoom - fovGoal) * zoomAlpha
		tau *= 1 - 0.7 * zoomAlpha -- the zoom already eases over ADS_TIME; follow it closely
	end
	camera.FieldOfView += (fovGoal - camera.FieldOfView) * mm.lerpFactor(dt, tau)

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

	camera.CFrame = camera.CFrame
		* CFrame.new(bobX, bobY - dropCurrent - feel.landingImpulse, 0)
		* CFrame.Angles(0, 0, math.rad(feel.tiltDeg)) -- positive roll = lean left (spec default)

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
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, onFrame)
end

return CameraFeelController
