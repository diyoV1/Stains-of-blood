--!strict
-- WeaponFxClient (client): pooled local effects for the gun (architecture/weapons.md sections 6 and 10): tracers, ejected shells,
-- impact particles, bullet holes, other players' muzzle flashes, and the sound slots. Built-in particles and primitive parts only
-- (D-016); every sound slot is empty. No per-shot Instance.new after start(): pools are created once.
-- Budget (spec section 10): tracers 16, shells SHELL_MAX (20), holes IMPACT_HOLE_MAX (40), 4 impact emitters, 4 flash parts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local FxSettings = require(Shared:WaitForChild("FxSettings"))
local CamoStyle = require(Shared:WaitForChild("CamoStyle")) -- 2026-12-06 camo tracers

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

type Tracer = {
	part: Part,
	from: Vector3,
	to: Vector3,
	startedAt: number,
	active: boolean,
	style: CamoStyle.Style?, -- 2026-12-06: a mastery camo's tracer (colour, width, sparks)
	sparked: boolean,
}
local STYLED_SECONDS = 0.09 -- a camo tracer travels a little slower so its colour reads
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
local sounds: { [string]: { Sound } } = {} -- small pool per slot so rapid fire never cuts the previous shot off
local soundNext: { [string]: number } = {}
local soundIds: { [string]: string } = {}
local SOUND_POOL = 3
local random = Random.new()
local function rand01(): number
	return random:NextNumber()
end
-- surface looks (run item 8): particle colour (nil = the surface colour), light emission (sparks glow), count, speed
type SurfaceLook = { color: Color3?, light: number, count: number, speed: number }
local SURFACE_FX: { [string]: SurfaceLook } = {
	metal = { color = Color3.fromRGB(255, 190, 90), light = 1, count = 9, speed = 1.6 },
	wood = { color = Color3.fromRGB(120, 86, 52), light = 0, count = 7, speed = 1 },
	concrete = { color = nil, light = 0.2, count = 7, speed = 1 },
	dirt = { color = Color3.fromRGB(90, 76, 58), light = 0, count = 8, speed = 0.8 },
}
local HOLE_LIFETIME = 12 -- s before a bullet hole starts fading
local HOLE_FADE = 3 -- s fade
local holeBorn: { [number]: number } = {}
local impactSounds: { Sound } = {}
local nextImpactSound = 1
local IMPACT_SOUND_POOL = 6
local TRACER_DEFAULT = Color3.fromRGB(255, 225, 150)
-- D-039 rockets: flying projectile + blast. A handful at once is plenty (one launcher, slow fire).
type Rocket = {
	part: Part,
	from: Vector3,
	to: Vector3,
	startedAt: number,
	flight: number,
	radius: number,
	active: boolean,
}
local ROCKET_POOL = 6
local rockets: { Rocket } = {}
local nextRocket = 1
local onBlast: ((pos: Vector3, radius: number) -> ())? = nil
local playAt: (id: string, pos: Vector3, mix: SoundConfig.Mix) -> () -- defined below (forward declaration)

local function baseFx(part: Part)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

-- Creates the pools. shellMax / holeMax come from the weapon definition; soundMap = SoundConfig.weaponSounds(def.SOUND_SET).
function WeaponFxClient.start(shellMax: number, holeMax: number, soundMap: { [string]: string })
	if started then
		return
	end
	started = true
	soundIds = table.clone(soundMap)
	local root = Instance.new("Folder")
	root.Name = "WeaponFxLocal"
	root.Parent = Workspace
	folder = root

	for _ = 1, TRACER_POOL do
		local part = Instance.new("Part")
		part.Name = "Tracer"
		part.Size = Vector3.new(TRACER_THICKNESS, TRACER_THICKNESS, 1)
		part.Color = TRACER_DEFAULT
		part.Material = Enum.Material.Neon
		part.Transparency = 1
		baseFx(part)
		part.CFrame = HIDDEN
		-- 2026-12-06: sparks shed along a camo tracer (emitted once per shot, they linger after the streak)
		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "CamoSparks"
		sparks.Enabled = false
		sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparks.LightEmission = 1
		sparks.Brightness = 4
		sparks.Lifetime = NumberRange.new(0.25, 0.55)
		sparks.Speed = NumberRange.new(0.5, 2)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Drag = 3
		sparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparks.Parent = part
		part.Parent = root
		table.insert(tracers, {
			part = part,
			from = Vector3.zero,
			to = Vector3.zero,
			startedAt = 0,
			active = false,
			style = nil,
			sparked = false,
		})
	end
	for _ = 1, ROCKET_POOL do
		local part = Instance.new("Part")
		part.Name = "Rocket"
		part.Shape = Enum.PartType.Block
		part.Size = Vector3.new(0.35, 0.35, 1.6)
		part.Color = Color3.fromRGB(70, 74, 60)
		part.Material = Enum.Material.Metal
		part.Transparency = 1
		baseFx(part)
		part.CFrame = HIDDEN
		local back = Instance.new("Attachment")
		back.Position = Vector3.new(0, 0, 0.8)
		back.Parent = part
		local trail = Instance.new("ParticleEmitter")
		trail.Enabled = false
		trail.Rate = 90
		trail.Lifetime = NumberRange.new(0.3, 0.6)
		trail.Speed = NumberRange.new(0.5, 1.5)
		trail.SpreadAngle = Vector2.new(10, 10)
		trail.Color = ColorSequence.new(Color3.fromRGB(255, 190, 110), Color3.fromRGB(90, 86, 80))
		trail.LightEmission = 0.6
		trail.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1.2) })
		trail.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		trail.Parent = back
		part.Parent = root
		table.insert(rockets, {
			part = part,
			from = Vector3.zero,
			to = Vector3.zero,
			startedAt = 0,
			flight = 0,
			radius = 0,
			active = false,
		})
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
		for _, s in sound do
			s:Destroy()
		end
	end
	sounds = {}
	soundNext = {}
	impactSounds = {}
	nextImpactSound = 1
	holeBorn = {}
	rockets, nextRocket = {}, 1
end

-- Swaps the active gun's sound map (SoundConfig.weaponSounds(def.SOUND_SET)); pools are rebuilt lazily.
function WeaponFxClient.setSounds(soundMap: { [string]: string })
	for _, pool in sounds do
		for _, s in pool do
			s:Destroy()
		end
	end
	sounds = {}
	soundNext = {}
	soundIds = table.clone(soundMap)
end

-- Streak from `from` to `to`, travelling in TRACER_SECONDS. D-039: `color` tints it (laser beam); `thick` widens it.
-- 2026-12-06: `style` (CamoStyle, the shooter's mastery camo) overrides the colour, widens the streak and sheds sparks.
function WeaponFxClient.tracer(
	from: Vector3,
	to: Vector3,
	now: number,
	color: Color3?,
	thick: boolean?,
	style: CamoStyle.Style?
)
	if not started or (to - from).Magnitude < 0.5 then
		return
	end
	local t = tracers[nextTracer]
	nextTracer = nextTracer % #tracers + 1
	t.from, t.to, t.startedAt, t.active = from, to, now, true
	t.style, t.sparked = style, false
	t.part.Transparency = if style then 0 else 0.15
	t.part.Color = if style then style.tracer else color or TRACER_DEFAULT
	t.part:SetAttribute("Thick", thick == true)
end

-- D-039: rocket from `from` to `to` in `flight` seconds, then a blast of `radius` studs (visual + sound only; the server
-- already decided the damage). Blast hook (camera shake) is set by WeaponController.
function WeaponFxClient.rocket(from: Vector3, to: Vector3, flight: number, radius: number, now: number)
	if not started or #rockets == 0 then
		return
	end
	local r = rockets[nextRocket]
	nextRocket = nextRocket % #rockets + 1
	if r.active then
		WeaponFxClient.blast(r.to, r.radius) -- pool wrapped: finish the old one now
	end
	r.from, r.to, r.startedAt, r.flight, r.radius, r.active = from, to, now, math.max(flight, 0.01), radius, true
	r.part.CFrame = CFrame.lookAt(from, to)
	r.part.Transparency = 0
	local back = r.part:FindFirstChildOfClass("Attachment")
	local trail = back and back:FindFirstChildOfClass("ParticleEmitter")
	if trail then
		trail.Enabled = FxSettings.particles(1, false) > 0
	end
end

function WeaponFxClient.setBlastHook(hook: ((pos: Vector3, radius: number) -> ())?)
	onBlast = hook
end

-- The blast itself: a visual-only Explosion (no pressure, breaks no joints), a light flash and the explosion sound.
function WeaponFxClient.blast(pos: Vector3, radius: number)
	if not started or folder == nil then
		return
	end
	local e = Instance.new("Explosion")
	e.BlastPressure = 0
	e.DestroyJointRadiusPercent = 0
	e.BlastRadius = math.max(4, radius * 0.5)
	e.ExplosionType = Enum.ExplosionType.NoCraters
	e.Position = pos
	e.Visible = FxSettings.particles(1, false) > 0
	e.Parent = Workspace
	local flash = Instance.new("Part")
	flash.Name = "BlastLight"
	baseFx(flash)
	flash.Transparency = 1
	flash.Size = Vector3.one * 0.2
	flash.CFrame = CFrame.new(pos)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 160, 70)
	light.Range = math.min(60, radius * 2.5)
	light.Brightness = 6
	light.Parent = flash
	flash.Parent = folder
	task.delay(0.12, function()
		light.Brightness = 2
	end)
	task.delay(0.35, function()
		flash:Destroy()
	end)
	playAt(SoundConfig.MISC.EXPLOSION, pos, SoundConfig.mixFor("FIRE"))
	local hook = onBlast
	if hook then
		hook(pos, radius)
	end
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

-- Positional one-shot from a small pool (impacts). Empty id = silent.
function playAt(id: string, pos: Vector3, mix: SoundConfig.Mix)
	if id == "" or folder == nil then
		return
	end
	local existing = impactSounds[nextImpactSound]
	local sound: Sound
	if existing then
		sound = existing
	else
		local holder = Instance.new("Part")
		holder.Name = "ImpactSound"
		baseFx(holder)
		holder.Transparency = 1
		holder.Size = Vector3.one * 0.1
		holder.Parent = folder
		sound = Instance.new("Sound")
		sound.RollOffMaxDistance = 120
		sound.Parent = holder
		impactSounds[nextImpactSound] = sound
	end
	nextImpactSound = nextImpactSound % IMPACT_SOUND_POOL + 1
	local holder = sound.Parent :: BasePart
	holder.CFrame = CFrame.new(pos)
	local pitch, volume = SoundConfig.vary(mix, rand01)
	sound.SoundId = id
	sound.PlaybackSpeed = pitch
	sound.Volume = volume
	sound.TimePosition = SoundConfig.startOf(id)
	sound:Play()
end

-- Particle burst at `pos`; normal points away from the surface. kind: "world" or "zombie". Run item 8: `materialName`
-- (Enum.Material.Name) picks the surface family: metal = bright sparks, wood = splinters, concrete = dust in the surface
-- colour, dirt = brown puff; each with its own impact sound (SoundConfig.IMPACT). Zombie hits use the flesh sound; the
-- blood spray itself is drawn by BloodFx (Zombies folder).
function WeaponFxClient.impact(pos: Vector3, normal: Vector3, surfaceColor: Color3, kind: string, materialName: string?)
	if not started then
		return
	end
	local zombie = kind == "zombie"
	local surface = if zombie then "flesh" else SoundConfig.surfaceOf(materialName or "Concrete")
	playAt(SoundConfig.impactFor(surface), pos, SoundConfig.mixFor("IMPACT"))
	local density = FxSettings.density()
	if density <= 0 then
		return
	end
	local part = emitterParts[nextEmitter]
	local emitter = emitters[nextEmitter]
	nextEmitter = nextEmitter % #emitters + 1
	local n = if normal.Magnitude > 0.1 then normal.Unit else Vector3.yAxis
	part.CFrame = CFrame.lookAt(pos, pos + n)
	if zombie then
		emitter.Color = ColorSequence.new(BLOOD)
		emitter.LightEmission = 0
		emitter:Emit(math.max(1, math.round(6 * density)))
		return
	end
	local look = SURFACE_FX[surface] or SURFACE_FX.concrete
	local color = look.color or surfaceColor:Lerp(Color3.fromRGB(200, 195, 185), 0.45)
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = look.light
	emitter.Speed = NumberRange.new(4 * look.speed, 9 * look.speed)
	emitter:Emit(math.max(1, math.round(look.count * density)))
end

-- Bullet hole on a solid, static surface (pool, oldest reused).
function WeaponFxClient.hole(pos: Vector3, normal: Vector3)
	if not started or #holes == 0 then
		return
	end
	-- run item 8: the "Blood & effects" setting caps how many holes exist at once; old ones fade out (step)
	local cap = math.min(#holes, FxSettings.decalCap(#holes))
	if cap <= 0 then
		return
	end
	if nextHole > cap then
		nextHole = 1
	end
	local index = nextHole
	local part = holes[index]
	nextHole = nextHole % cap + 1
	local n = if normal.Magnitude > 0.1 then normal.Unit else Vector3.yAxis
	part.CFrame = CFrame.lookAt(pos + n * 0.015, pos + n) * CFrame.Angles(0, 0, math.random() * math.pi)
	part.Transparency = 0.05
	holeBorn[index] = os.clock()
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

-- Plays a sound slot if it has an id (empty until imported, SoundConfig). Run item 8: every play gets a random pitch and
-- volume from SoundConfig.MIX, rapid repeats use a 3-sound pool, slots with a mix delay (tails, shell drop) start late.
function WeaponFxClient.playSlot(slot: string)
	local id = soundIds[slot]
	if id == nil or id == "" then
		return
	end
	local pool = sounds[slot]
	if pool == nil then
		local created: { Sound } = {}
		for i = 1, SOUND_POOL do
			local sound = Instance.new("Sound")
			sound.Name = "Weapon_" .. slot .. i
			sound.SoundId = id
			sound.Parent = SoundService
			created[i] = sound
		end
		sounds[slot] = created
		soundNext[slot] = 1
		pool = created
	end
	local i = soundNext[slot] or 1
	soundNext[slot] = i % SOUND_POOL + 1
	local sound = (pool :: { Sound })[i]
	local mix = SoundConfig.mixFor(slot)
	local pitch, volume = SoundConfig.vary(mix, rand01)
	sound.PlaybackSpeed = pitch
	sound.Volume = volume
	sound.TimePosition = SoundConfig.startOf(id)
	local delay = mix.delay
	if delay and delay > 0 then
		task.delay(delay, function()
			if sound.Parent then
				sound:Play()
			end
		end)
	else
		sound:Play()
	end
end

-- Gunshot: close sound + the tail that fits the space (indoor slap-back under a roof, long outdoor tail otherwise).
function WeaponFxClient.playFire(indoor: boolean)
	WeaponFxClient.playSlot("FIRE")
	local tail = if indoor and (soundIds.FIRE_TAIL_INDOOR or "") ~= "" then "FIRE_TAIL_INDOOR" else "FIRE_TAIL"
	WeaponFxClient.playSlot(tail)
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
			local style = t.style
			local trail = math.min(TRACER_TRAIL * (if style then style.trail else 1), dist)
			local progress = (now - t.startedAt) / (if style then STYLED_SECONDS else TRACER_SECONDS)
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
				local w = if t.part:GetAttribute("Thick") == true then TRACER_THICKNESS * 3 else TRACER_THICKNESS
				if style then
					w *= style.width
				end
				t.part.Size = Vector3.new(w, w, length)
				t.part.CFrame = CFrame.lookAt(t.from + dir * (tail + length / 2), t.from + dir * head)
				if style then
					local cycle = style.cycle
					if cycle then -- GOAT: the streak rolls through its palette
						local f = ((now * 3 + progress) % 1) * #cycle
						local i = math.floor(f)
						t.part.Color = cycle[i + 1]:Lerp(cycle[(i + 1) % #cycle + 1], f - i)
					end
					if not t.sparked and progress > 0.5 then
						t.sparked = true
						local sparks = t.part:FindFirstChild("CamoSparks")
						local n = FxSettings.particles(if cycle then 14 else 7, false)
						if sparks and sparks:IsA("ParticleEmitter") and n > 0 then
							sparks.Color = ColorSequence.new(style.tracer, style.tracer2)
							sparks:Emit(n)
						end
					end
				end
			end
		end
	end
	for _, r in rockets do
		if r.active then
			local a = (now - r.startedAt) / r.flight
			if a >= 1 then
				r.active = false
				r.part.Transparency = 1
				r.part.CFrame = HIDDEN
				local trail = r.part:FindFirstChildOfClass("Attachment")
				local emitter = trail and trail:FindFirstChildOfClass("ParticleEmitter")
				if emitter then
					emitter.Enabled = false
				end
				WeaponFxClient.blast(r.to, r.radius)
			else
				local pos = r.from:Lerp(r.to, a)
				r.part.CFrame = CFrame.lookAt(pos, r.to)
			end
		end
	end
	-- run item 8: bullet holes fade after HOLE_LIFETIME (os.clock based, like hole())
	local clock = os.clock()
	for index, born in holeBorn do
		local age = clock - born
		if age >= HOLE_LIFETIME then
			local part = holes[index]
			local alpha = (age - HOLE_LIFETIME) / HOLE_FADE
			if alpha >= 1 then
				holeBorn[index] = nil
				if part then
					part.Transparency = 1
				end
			elseif part then
				part.Transparency = 0.05 + 0.95 * alpha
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
