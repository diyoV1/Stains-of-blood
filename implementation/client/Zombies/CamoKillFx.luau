--!strict
-- CamoKillFx (client, 2026-12-06, owner: "kill effects for the exclusive camos"). A zombie killed by a gun wearing a
-- mastery camo (the server tags it: model attribute HitCamo = "silver" | "gold" | "ultra" | "devil" | "goat") does
-- not ragdoll: its body freezes where it stood, glows and shivers in the camo's colour for style.freeze seconds,
-- then bursts:
--   frost  (Silver) ice shards fly out, a white flash and cold mist;
--   gold   (Gold)   a fountain of golden sparks and a gold flash;
--   violet (Ultra)  a violet energy pop: an expanding ring and a shell of light;
--   hell   (Devil)  a gout of hellfire, rising embers and black smoke;
--   satan  (Satan's Blood, D-140) hellfire, a pillar of blood and the demon's ghost rising out of the corpse;
--   goat   (GOAT)   all of the above in gold, violet and crimson, bigger.
-- Every client draws it from the replicated attribute (ZombieFxController calls play). Presentation only; numbers
-- [HYPOTHESIS], scaled by the player's effects setting (FxSettings).

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CamoStyle = require(Shared:WaitForChild("CamoStyle"))
local SatanKit = require(Shared:WaitForChild("SatanKit"))
local FxSettings = require(Shared:WaitForChild("FxSettings"))

local CamoKillFx = {}

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local rng = Random.new()

-- The style for a dying zombie model, or nil (no mastery camo on the killing gun).
function CamoKillFx.styleOf(model: Model): CamoStyle.Style?
	local m = model:GetAttribute("HitCamo")
	return if type(m) == "string" then CamoStyle.STYLES[m] else nil
end

local function anchorPart(parent: Instance, at: Vector3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.Position = at
	p.Parent = parent
	return p
end

local function emit(parent: Part, n: number, props: { [string]: any })
	local count = FxSettings.particles(n, false)
	if count <= 0 then
		return
	end
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.LightEmission = 1
	e.SpreadAngle = Vector2.new(180, 180)
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	e:Emit(count)
end

local function seq(colors: { Color3 }): ColorSequence
	if #colors == 1 then
		return ColorSequence.new(colors[1])
	end
	local keys = {}
	for i, c in colors do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), c))
	end
	return ColorSequence.new(keys)
end

-- an expanding, fading neon shape (ball shell or flat ring)
local function shell(
	parent: Instance,
	at: Vector3,
	color: Color3,
	from: number,
	to: number,
	time: number,
	ring: boolean
)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.2
	if ring then
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(0.15, from, from)
		p.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90))
	else
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * from
		p.Position = at
	end
	p.Parent = parent
	local goal = if ring then Vector3.new(0.05, to, to) else Vector3.one * to
	TweenService:Create(p, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = goal,
		Transparency = 1,
	}):Play()
	Debris:AddItem(p, time + 0.1)
end

local function flash(parent: Part, color: Color3, range: number, brightness: number, time: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
	TweenService:Create(l, TweenInfo.new(time), { Brightness = 0 }):Play()
end

-- ice shards: small glassy wedges thrown outward that fall and fade
local function shards(parent: Instance, at: Vector3, color: Color3, n: number)
	local count = FxSettings.particles(n, false)
	for _ = 1, count do
		local w = Instance.new("WedgePart")
		w.Size = Vector3.new(0.12, rng:NextNumber(0.3, 0.8), rng:NextNumber(0.2, 0.5))
		w.Material = Enum.Material.Glass
		w.Color = color
		w.Transparency = 0.2
		w.CanCollide = false
		w.CanQuery = false
		w.CanTouch = false
		w.Massless = true
		w.CFrame = CFrame.new(at) * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), 0)
		w.Parent = parent
		local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.2, 1), rng:NextNumber(-1, 1)).Unit
		w.AssemblyLinearVelocity = dir * rng:NextNumber(14, 26)
		w.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-12, 12), rng:NextNumber(-12, 12), 0)
		TweenService:Create(w, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Transparency = 1,
		}):Play()
		Debris:AddItem(w, 1.2)
	end
end

-- D-140: the demon's burning ghost climbs out of the corpse, swells and fades.
local function demonGhost(parent: Instance, at: Vector3)
	local ghost = SatanKit.mesh("devil_head")
	if ghost == nil then
		return
	end
	ghost.Anchored = true
	ghost.CanCollide = false
	ghost.CanQuery = false
	ghost.CanTouch = false
	ghost.CastShadow = false
	ghost.TextureID = ""
	ghost.Material = Enum.Material.Neon
	ghost.Color = Color3.fromRGB(255, 25, 10)
	ghost.Transparency = 0.45
	local k = 3 / ghost.Size.Y
	local size = ghost.Size * k
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else at + Vector3.zAxis
	local flat = Vector3.new(eye.X - at.X, 0, eye.Z - at.Z)
	local face = if flat.Magnitude > 0.1 then CFrame.lookAt(at, at + flat) else CFrame.new(at)
	ghost.Size = size * 0.4
	ghost.CFrame = face
	ghost.Parent = parent
	TweenService:Create(ghost, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = size,
		CFrame = face + Vector3.new(0, 4.5, 0),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ghost, 1.1)
end

local function burst(parent: Instance, at: Vector3, style: CamoStyle.Style)
	local kind = style.kind
	local big = kind == "goat"
	local scale = if big then 1.5 else 1
	local core = anchorPart(parent, at)
	Debris:AddItem(core, 2.5)
	local c1, c2 = style.burst[1], style.burst[2] or style.burst[1]
	flash(core, c1, 18 * scale, 6 * scale, 0.5)
	shell(parent, at, c1, 0.8, 7 * scale, 0.35, false)
	if kind == "frost" or big then
		shards(parent, at, Color3.fromRGB(220, 240, 255), if big then 10 else 14)
		emit(core, 18, { -- cold mist
			Texture = SMOKE,
			LightEmission = 0.3,
			Lifetime = NumberRange.new(0.6, 1.1),
			Speed = NumberRange.new(2, 6),
			Drag = 4,
			Size = NumberSequence.new(1.2, 3),
			Transparency = NumberSequence.new(0.4, 1),
			Color = seq({ Color3.fromRGB(235, 248, 255), Color3.fromRGB(170, 215, 255) }),
		})
	end
	if kind == "gold" or big then
		emit(core, if big then 50 else 70, { -- fountain of sparks
			Texture = SPARKLE,
			Brightness = 6,
			Lifetime = NumberRange.new(0.5, 1.1),
			Speed = NumberRange.new(10, 24),
			SpreadAngle = Vector2.new(60, 60),
			Acceleration = Vector3.new(0, -30, 0),
			EmissionDirection = Enum.NormalId.Top,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) }),
			Color = seq({ Color3.fromRGB(255, 240, 160), Color3.fromRGB(255, 170, 30) }),
		})
	end
	if kind == "violet" or big then
		shell(parent, at, if big then style.burst[2] else c2, 1, 12 * scale, 0.45, true)
		shell(parent, at + Vector3.new(0, 0.6, 0), c1, 1, 9 * scale, 0.5, true)
		emit(core, 40, { -- energy motes
			Texture = SPARKLE,
			Brightness = 5,
			Lifetime = NumberRange.new(0.3, 0.7),
			Speed = NumberRange.new(14, 22),
			Drag = 6,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) }),
			Color = seq({ Color3.fromRGB(200, 140, 255), Color3.fromRGB(255, 120, 230) }),
		})
	end
	if kind == "hell" or kind == "satan" or big then
		emit(core, 30, { -- hellfire gout
			Texture = FIRE,
			Brightness = 4,
			Lifetime = NumberRange.new(0.4, 0.8),
			Speed = NumberRange.new(4, 10),
			Acceleration = Vector3.new(0, 14, 0),
			Size = NumberSequence.new(2.2 * scale, 0),
			Transparency = NumberSequence.new(0.1, 1),
			Color = seq({ Color3.fromRGB(255, 120, 30), Color3.fromRGB(180, 0, 0) }),
		})
		emit(core, 45, { -- embers
			Texture = SPARKLE,
			Brightness = 5,
			Lifetime = NumberRange.new(0.9, 1.6),
			Speed = NumberRange.new(4, 12),
			Acceleration = Vector3.new(0, 8, 0),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) }),
			Color = seq({ Color3.fromRGB(255, 90, 20), Color3.fromRGB(200, 0, 0) }),
		})
		emit(core, 10, { -- black smoke
			Texture = SMOKE,
			LightEmission = 0,
			Lifetime = NumberRange.new(1, 1.8),
			Speed = NumberRange.new(2, 5),
			Acceleration = Vector3.new(0, 5, 0),
			Size = NumberSequence.new(1.5, 4),
			Transparency = NumberSequence.new(0.5, 1),
			Color = ColorSequence.new(Color3.fromRGB(25, 5, 5)),
		})
	end
	if kind == "satan" then
		demonGhost(parent, at)
		shell(parent, at, c2, 1, 14, 0.5, true)
		shell(parent, at - Vector3.new(0, 1, 0), c1, 1, 10, 0.7, true)
		emit(core, 60, { -- a fountain of blood
			Texture = SPARKLE,
			LightEmission = 0.1,
			Lifetime = NumberRange.new(0.7, 1.2),
			Speed = NumberRange.new(14, 26),
			SpreadAngle = Vector2.new(18, 18),
			EmissionDirection = Enum.NormalId.Top,
			Acceleration = Vector3.new(0, -45, 0),
			Size = NumberSequence.new(0.6, 0.2),
			Color = seq({ Color3.fromRGB(200, 0, 6), Color3.fromRGB(70, 0, 0) }),
		})
	end
	if big then
		-- the GOAT crown: three coloured rings and a lasting golden pillar of light
		for i, col in style.burst do
			task.delay(0.08 * i, shell, parent, at + Vector3.new(0, 0.4 * i, 0), col, 1, 16, 0.6, true)
		end
		local pillar = Instance.new("Part")
		pillar.Anchored = true
		pillar.CanCollide = false
		pillar.CanQuery = false
		pillar.CanTouch = false
		pillar.CastShadow = false
		pillar.Material = Enum.Material.Neon
		pillar.Color = Color3.fromRGB(255, 215, 90)
		pillar.Transparency = 0.35
		pillar.Size = Vector3.new(1.4, 30, 1.4)
		pillar.Position = at + Vector3.new(0, 14, 0)
		pillar.Parent = parent
		TweenService:Create(pillar, TweenInfo.new(0.9), { Transparency = 1, Size = Vector3.new(0.1, 40, 0.1) }):Play()
		Debris:AddItem(pillar, 1)
	end
end

-- Freeze then burst a corpse copy `corpse` (its parts already in the world). Removes it when done.
function CamoKillFx.play(corpse: Model, parts: { BasePart }, style: CamoStyle.Style)
	for _, p in parts do
		p.Anchored = true
		p.AssemblyLinearVelocity = Vector3.zero
	end
	local h = Instance.new("Highlight")
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.FillColor = style.burst[1]
	h.OutlineColor = Color3.new(1, 1, 1):Lerp(style.burst[1], 0.4)
	h.FillTransparency = 1
	h.OutlineTransparency = 0.2
	h.Adornee = corpse
	h.Parent = corpse
	local home: { CFrame } = {}
	local baseColor: { Color3 } = {}
	for i, p in parts do
		home[i] = p.CFrame
		baseColor[i] = p.Color
	end
	local _, size = corpse:GetBoundingBox()
	local center = corpse:GetBoundingBox().Position
	local started = os.clock()
	local cycle = style.cycle
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		local k = math.clamp((os.clock() - started) / style.freeze, 0, 1)
		if corpse.Parent == nil then
			if conn then
				conn:Disconnect()
			end
			return
		end
		local tint = if cycle
			then cycle[math.floor(os.clock() * 8) % #cycle + 1]
			elseif style.kind == "frost" then Color3.fromRGB(225, 242, 255)
			else style.burst[1]
		h.FillTransparency = 1 - 0.75 * k
		h.FillColor = tint
		local shake = 0.04 + 0.08 * k
		for i, p in parts do
			p.Color = baseColor[i]:Lerp(tint, 0.85 * k)
			if style.kind == "frost" then
				p.Material = if k > 0.3 then Enum.Material.Ice else p.Material
			end
			p.CFrame = home[i] + Vector3.new(rng:NextNumber(-shake, shake), 0, rng:NextNumber(-shake, shake))
		end
	end)
	task.delay(style.freeze, function()
		if conn then
			conn:Disconnect()
		end
		if corpse.Parent == nil then
			return
		end
		local parent = corpse.Parent :: Instance
		burst(parent, center + Vector3.new(0, math.min(size.Y * 0.1, 0.5), 0), style)
		corpse:Destroy()
	end)
end

return CamoKillFx
