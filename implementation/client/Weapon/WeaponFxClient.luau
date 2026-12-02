--!strict
-- WeaponFxClient (client): pooled local effects for the gun (architecture/weapons.md sections 6 and 10): tracers, ejected shells,
-- impact particles, bullet holes, other players' muzzle flashes, and the sound slots. Built-in particles and primitive parts only
-- (D-016); every sound slot is empty. No per-shot Instance.new after start(): pools are created once.
-- Budget (spec section 10): tracers 16, shells SHELL_MAX (20), holes IMPACT_HOLE_MAX (40), 4 impact emitters, 4 flash parts.

local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local WeaponFxClient = {}

local TRACER_POOL = 16
local TRACER_SECONDS = 0.05 -- head travel time muzzle -> hit
local TRACER_TRAIL = 3 -- studs of visible streak
local TRACER_THICKNESS = 0.06
local EMITTER_POOL = 4
local FLASH_POOL = 4
local FLASH_SECONDS = 0.05
local SHELL_SECONDS = 1.5
local SHELL_SIZE = Vector3.new(0.07, 0.07, 0.2)
local HOLE_SIZE = Vector3.new(0.3, 0.3, 0.02)
local BRASS = Color3.fromRGB(190, 150, 70)
local BLOOD = Color3.fromRGB(110, 14, 14)
local HIDDEN = CFrame.new(0, -5000, 0)

type Tracer = { part: Part, from: Vector3, to: Vector3, startedAt: number, active: boolean }
type Shell = { part: Part, expires: number }
type Flash = { part: Part, expires: number }

local folder: Folder? = nil
local started = false
local tracers: { Tracer } = {}
local nextTracer = 1
local shells: { Shell } = {}
local nextShell = 1
local holes: { Part } = {}
local nextHole = 1
local emitterParts: { Part } = {}
local emitters: { ParticleEmitter } = {}
local nextEmitter = 1
local flashes: { Flash } = {}
local nextFlash = 1
local sounds: { [string]: Sound } = {}
local soundIds: { [string]: string } = {}

local function baseFx(part: Part)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

-- Creates the pools. shellMax / holeMax come from the weapon definition; soundMap = def.SOUNDS. Safe to call once per equip.
function WeaponFxClient.start(shellMax: number, holeMax: number, soundMap: { [string]: string })
	if started then
		return
	end
	started = true
	soundIds = soundMap
	local root = Instance.new("Folder")
	root.Name = "WeaponFxLocal"
	root.Parent = Workspace
	folder = root

	for _ = 1, TRACER_POOL do
		local part = Instance.new("Part")
		part.Name = "Tracer"
		part.Size = Vector3.new(TRACER_THICKNESS, TRACER_THICKNESS, 1)
		part.Color = Color3.fromRGB(255, 225, 150)
		part.Material = Enum.Material.Neon
		part.Transparency = 1
		baseFx(part)
		part.CFrame = HIDDEN
		part.Parent = root
		table.insert(tracers, { part = part, from = Vector3.zero, to = Vector3.zero, startedAt = 0, active = false })
	end
	for _ = 1, shellMax do
		local part = Instance.new("Part")
		part.Name = "Shell"
		part.Size = SHELL_SIZE
		part.Color = BRASS
		part.Material = Enum.Material.Metal
		part.Transparency = 1
		baseFx(part)
		part.CFrame = HIDDEN
		part.Parent = root
		table.insert(shells, { part = part, expires = 0 })
	end
	for _ = 1, holeMax do
		local part = Instance.new("Part")
		part.Name = "Hole"
		part.Size = HOLE_SIZE
		part.Color = Color3.fromRGB(12, 12, 12)
		part.Material = Enum.Material.SmoothPlastic
		part.Transparency = 1
		baseFx(part)
		part.CFrame = HIDDEN
		part.Parent = root
		table.insert(holes, part)
	end
	for _ = 1, EMITTER_POOL do
		local part = Instance.new("Part")
		part.Name = "ImpactEmitter"
		part.Size = Vector3.one * 0.2
		part.Transparency = 1
		baseFx(part)
		part.CFrame = HIDDEN
		part.Parent = root
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Rate = 0
		emitter.Lifetime = NumberRange.new(0.2, 0.5)
		emitter.Speed = NumberRange.new(4, 11)
		emitter.SpreadAngle = Vector2.new(40, 40)
		emitter.Acceleration = Vector3.new(0, -25, 0)
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0.02) })
		emitter.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		emitter.Parent = part
		table.insert(emitterParts, part)
		table.insert(emitters, emitter)
	end
	for _ = 1, FLASH_POOL do
		local part = Instance.new("Part")
		part.Name = "OtherFlash"
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.one * 0.5
		part.Color = Color3.fromRGB(255, 200, 90)
		part.Material = Enum.Material.Neon
		part.Transparency = 1
		baseFx(part)
		part.CFrame = HIDDEN
		part.Parent = root
		table.insert(flashes, { part = part, expires = 0 })
	end
end

-- Frees everything (weapon removed).
function WeaponFxClient.stop()
	if not started then
		return
	end
	started = false
	if folder then
		folder:Destroy()
		folder = nil
	end
	tracers, shells, holes, emitterParts, emitters, flashes = {}, {}, {}, {}, {}, {}
	nextTracer, nextShell, nextHole, nextEmitter, nextFlash = 1, 1, 1, 1, 1
	for _, sound in sounds do
		sound:Destroy()
	end
	sounds = {}
end

-- Streak from `from` to `to`, travelling in TRACER_SECONDS.
function WeaponFxClient.tracer(from: Vector3, to: Vector3, now: number)
	if not started or (to - from).Magnitude < 0.5 then
		return
	end
	local t = tracers[nextTracer]
	nextTracer = nextTracer % #tracers + 1
	t.from, t.to, t.startedAt, t.active = from, to, now, true
	t.part.Transparency = 0.15
end

-- Ejects a casing at `cf` with velocity `velocity` (world).
function WeaponFxClient.shell(cf: CFrame, velocity: Vector3, spin: Vector3, now: number)
	if not started or #shells == 0 then
		return
	end
	local s = shells[nextShell]
	nextShell = nextShell % #shells + 1
	local part = s.part
	part.Anchored = false
	part.CanCollide = true
	part.CFrame = cf
	part.AssemblyLinearVelocity = velocity
	part.AssemblyAngularVelocity = spin
	part.Transparency = 0
	s.expires = now + SHELL_SECONDS
end

-- Particle burst at `pos`; normal points away from the surface. kind: "world" (colour = surface colour) or "zombie" (dark red).
function WeaponFxClient.impact(pos: Vector3, normal: Vector3, surfaceColor: Color3, kind: string)
	if not started then
		return
	end
	local part = emitterParts[nextEmitter]
	local emitter = emitters[nextEmitter]
	nextEmitter = nextEmitter % #emitters + 1
	local n = if normal.Magnitude > 0.1 then normal.Unit else Vector3.yAxis
	part.CFrame = CFrame.lookAt(pos, pos + n)
	local zombie = kind == "zombie"
	emitter.Color = ColorSequence.new(if zombie then BLOOD else surfaceColor:Lerp(Color3.fromRGB(255, 220, 160), 0.35))
	emitter.LightEmission = if zombie then 0 else 0.4
	emitter:Emit(if zombie then 10 else 6)
end

-- Bullet hole on a solid, static surface (pool, oldest reused).
function WeaponFxClient.hole(pos: Vector3, normal: Vector3)
	if not started or #holes == 0 then
		return
	end
	local part = holes[nextHole]
	nextHole = nextHole % #holes + 1
	local n = if normal.Magnitude > 0.1 then normal.Unit else Vector3.yAxis
	part.CFrame = CFrame.lookAt(pos + n * 0.015, pos + n) * CFrame.Angles(0, 0, math.random() * math.pi)
	part.Transparency = 0.05
end

-- Another player's muzzle flash at `pos`.
function WeaponFxClient.otherFlash(pos: Vector3, now: number)
	if not started then
		return
	end
	local f = flashes[nextFlash]
	nextFlash = nextFlash % #flashes + 1
	f.part.CFrame = CFrame.new(pos)
	f.part.Transparency = 0.2
	f.expires = now + FLASH_SECONDS
end

-- Plays a sound slot if it has an id (all empty for now, D-016). Sounds are created lazily and reused.
function WeaponFxClient.playSlot(slot: string)
	local id = soundIds[slot]
	if id == nil or id == "" then
		return
	end
	local sound = sounds[slot]
	if sound == nil then
		sound = Instance.new("Sound")
		sound.Name = "Weapon_" .. slot
		sound.SoundId = id
		sound.Parent = SoundService
		sounds[slot] = sound
	end
	sound:Play()
end

-- Per-frame upkeep: tracer motion, shell / flash expiry.
function WeaponFxClient.step(now: number)
	if not started then
		return
	end
	for _, t in tracers do
		if t.active then
			local delta = t.to - t.from
			local dist = delta.Magnitude
			local trail = math.min(TRACER_TRAIL, dist)
			local progress = (now - t.startedAt) / TRACER_SECONDS
			if progress >= 1 then
				t.active = false
				t.part.Transparency = 1
				t.part.CFrame = HIDDEN
			else
				local s = progress * (dist + trail)
				local head = math.min(s, dist)
				local tail = math.max(0, s - trail)
				local dir = delta / dist
				local length = math.max(0.05, head - tail)
				t.part.Size = Vector3.new(TRACER_THICKNESS, TRACER_THICKNESS, length)
				t.part.CFrame = CFrame.lookAt(t.from + dir * (tail + length / 2), t.from + dir * head)
			end
		end
	end
	for _, s in shells do
		if s.expires > 0 and now >= s.expires then
			s.expires = 0
			s.part.Transparency = 1
			s.part.CanCollide = false
			s.part.Anchored = true
			s.part.CFrame = HIDDEN
		end
	end
	for _, f in flashes do
		if f.expires > 0 and now >= f.expires then
			f.expires = 0
			f.part.Transparency = 1
			f.part.CFrame = HIDDEN
		end
	end
end

return WeaponFxClient
