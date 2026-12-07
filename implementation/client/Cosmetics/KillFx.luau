--!strict
-- KillFx (D-120, client): draws kill FX. The server (KillFxService) tells every client which kill FX played where:
-- CosmeticsRemotes.KillFx (itemId, position, headshot). Styles (CosmeticsConfig item.style), coloured by item.colors:
--   ash      grey ash collapses and drifts down          mist     a red mist bursts out
--   void     a dark rift implodes, violet sparks          embers   a burst of embers flies up
--   pillar   a column of fire roars up from the ground    smite    a lightning bolt strikes from the sky
--   skull    a burning skull rises and screams out        chains   chains rise from the floor and drag it under
--   flies    a black swarm swirls and eats it             soulrip  the soul is torn up into the sky
-- KillFx.playAt(itemId, position, headshot?) is also used by the LOCKER preview. Presentation only; distance-culled
-- (300 studs) and scaled by the graphics setting (FxSettings).

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("CosmeticsConfig"))
local FxSettings = require(Shared:WaitForChild("FxSettings"))

local KillFx = {}

local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local CULL = 300

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function holder(pos: Vector3, life: number): Part
	local p = Instance.new("Part")
	p.Name = "SoB_KillFx"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = CFrame.new(pos)
	p.Parent = Workspace
	Debris:AddItem(p, life)
	return p
end

local function neon(size: Vector3, cf: CFrame, color: Color3, life: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p.Parent = Workspace
	Debris:AddItem(p, life)
	return p
end

local function burst(
	parent: Instance,
	tex: string,
	c1: Color3,
	c2: Color3,
	count: number,
	speed: NumberRange,
	life: NumberRange,
	size: NumberSequence,
	opts: { [string]: any }?
)
	local e = Instance.new("ParticleEmitter")
	e.Texture = tex
	e.Color = ColorSequence.new(c1, c2)
	e.LightEmission = if opts and opts.light then opts.light else 0.6
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Size = size
	e.Speed = speed
	e.Lifetime = life
	e.SpreadAngle = if opts and opts.spread then opts.spread else Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-120, 120)
	e.Acceleration = if opts and opts.accel then opts.accel else Vector3.zero
	e.Drag = if opts and opts.drag then opts.drag else 0
	e.EmissionDirection = if opts and opts.dir then opts.dir else Enum.NormalId.Top
	e.Enabled = false
	e.Parent = parent
	e:Emit(math.max(1, math.floor(count * FxSettings.density())))
	return e
end

local function flash(at: Part, color: Color3, brightness: number, range: number, life: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Parent = at
	TweenService:Create(l, TweenInfo.new(life), { Brightness = 0 }):Play()
end

local function fade(p: BasePart, t: number, goal: { [string]: any })
	TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

local STYLES: { [string]: (pos: Vector3, main: Color3, second: Color3, glow: Color3, head: boolean) -> () } = {}

STYLES.ash = function(pos, main, second, glow)
	local h = holder(pos, 3)
	burst(h, SMOKE, main, second, 30, NumberRange.new(1, 4), NumberRange.new(1, 1.8), NumberSequence.new(1.2, 3), {
		accel = Vector3.new(0, -3, 0),
		light = 0,
	})
	burst(h, SPARKLE, glow, main, 20, NumberRange.new(2, 6), NumberRange.new(0.6, 1.2), NumberSequence.new(0.3, 0), {
		accel = Vector3.new(0, -8, 0),
	})
end

STYLES.mist = function(pos, main, second, glow)
	local h = holder(pos, 3)
	burst(h, SMOKE, main, second, 40, NumberRange.new(6, 12), NumberRange.new(0.6, 1.2), NumberSequence.new(1.5, 4.5), {
		drag = 3,
		light = 0.2,
	})
	burst(h, SPARKLE, glow, main, 25, NumberRange.new(8, 16), NumberRange.new(0.3, 0.6), NumberSequence.new(0.3, 0))
	flash(h, glow, 3, 12, 0.4)
end

STYLES.embers = function(pos, main, second, glow)
	local h = holder(pos, 3)
	burst(h, FIRE, main, second, 30, NumberRange.new(4, 9), NumberRange.new(0.5, 0.9), NumberSequence.new(1.6, 0), {
		light = 1,
	})
	burst(h, SPARKLE, glow, main, 50, NumberRange.new(10, 20), NumberRange.new(0.8, 1.6), NumberSequence.new(0.25, 0), {
		accel = Vector3.new(0, 6, 0),
		drag = 1.5,
		light = 1,
	})
	flash(h, glow, 4, 14, 0.5)
end

STYLES.void = function(pos, main, second, glow)
	local h = holder(pos, 3)
	local orb = neon(Vector3.new(5, 5, 5), CFrame.new(pos), second, 1)
	orb.Shape = Enum.PartType.Ball
	orb.Transparency = 0.2
	fade(orb, 0.45, { Size = Vector3.new(0.2, 0.2, 0.2) })
	task.delay(0.45, function()
		burst(
			h,
			SPARKLE,
			glow,
			main,
			60,
			NumberRange.new(10, 22),
			NumberRange.new(0.4, 0.9),
			NumberSequence.new(0.4, 0),
			{
				drag = 2,
				light = 1,
			}
		)
		burst(h, SMOKE, main, second, 20, NumberRange.new(3, 6), NumberRange.new(0.8, 1.4), NumberSequence.new(2, 4), {
			light = 0.1,
		})
		flash(h, glow, 5, 16, 0.6)
	end)
end

STYLES.pillar = function(pos, main, second, glow)
	local ground = pos - Vector3.new(0, 2.5, 0)
	local h = holder(ground, 3)
	local col = neon(
		Vector3.new(14, 1.5, 1.5),
		CFrame.new(ground + Vector3.new(0, 7, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		glow,
		1.2
	)
	col.Shape = Enum.PartType.Cylinder
	col.Transparency = 0.3
	fade(col, 0.9, { Size = Vector3.new(16, 4.5, 4.5), Transparency = 1 })
	burst(h, FIRE, glow, main, 60, NumberRange.new(16, 26), NumberRange.new(0.5, 0.9), NumberSequence.new(3, 0.5), {
		spread = Vector2.new(6, 6),
		light = 1,
	})
	burst(
		h,
		SMOKE,
		second,
		Color3.new(0, 0, 0),
		20,
		NumberRange.new(8, 14),
		NumberRange.new(1, 1.6),
		NumberSequence.new(2, 5),
		{
			spread = Vector2.new(15, 15),
			light = 0,
		}
	)
	local ring = neon(
		Vector3.new(0.2, 2, 2),
		CFrame.new(ground + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		main,
		1
	)
	ring.Shape = Enum.PartType.Cylinder
	fade(ring, 0.6, { Size = Vector3.new(0.2, 14, 14), Transparency = 1 })
	flash(h, glow, 8, 24, 0.9)
end

STYLES.smite = function(pos, main, second, glow, headshot)
	local top = pos + Vector3.new(math.random(-4, 4), 45, math.random(-4, 4))
	local h = holder(pos, 3)
	local bolts = if headshot then 2 else 1
	for b = 1, bolts do
		local last = top + Vector3.new(b * 2, 0, 0)
		local steps = 8
		for i = 1, steps do
			local t = i / steps
			local nextP = top:Lerp(pos, t)
				+ (
					if i < steps
						then Vector3.new(math.random(-20, 20) / 10, 0, math.random(-20, 20) / 10)
						else Vector3.zero
				)
			local len = (nextP - last).Magnitude
			local seg = neon(Vector3.new(0.35, 0.35, len), CFrame.lookAt((last + nextP) / 2, nextP), glow, 0.4)
			fade(seg, 0.35, { Transparency = 1, Size = Vector3.new(0.05, 0.05, len) })
			last = nextP
		end
	end
	burst(h, SPARKLE, glow, main, 50, NumberRange.new(12, 24), NumberRange.new(0.3, 0.7), NumberSequence.new(0.5, 0), {
		light = 1,
	})
	burst(h, SMOKE, second, main, 15, NumberRange.new(3, 6), NumberRange.new(0.6, 1.2), NumberSequence.new(1.5, 3.5), {
		light = 0.3,
	})
	flash(h, glow, 12, 30, 0.35)
end

STYLES.skull = function(pos, main, second, glow, headshot)
	local h = holder(pos, 3)
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromScale(if headshot then 7 else 5, if headshot then 7 else 5)
	b.LightInfluence = 0
	b.AlwaysOnTop = false
	b.Adornee = h
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Text = "☠"
	t.TextScaled = true
	t.Font = Enum.Font.GothamBlack
	t.TextColor3 = glow
	t.TextStrokeColor3 = second
	t.TextStrokeTransparency = 0
	t.Parent = b
	b.Parent = h
	TweenService:Create(h, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = CFrame.new(pos + Vector3.new(0, 6, 0)),
	}):Play()
	TweenService:Create(t, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	burst(
		h,
		FIRE,
		glow,
		main,
		40,
		NumberRange.new(3, 7),
		NumberRange.new(0.5, 1),
		NumberSequence.new(2, 0),
		{ light = 1 }
	)
	flash(h, glow, 5, 14, 1)
end

STYLES.chains = function(pos, _main, second, glow)
	local ground = pos - Vector3.new(0, 2.5, 0)
	local h = holder(ground, 3)
	for i = 1, 4 do
		local ang = (i / 4) * math.pi * 2
		local from = ground + Vector3.new(math.cos(ang) * 3.5, 0, math.sin(ang) * 3.5)
		local to = pos
		local links = 7
		for k = 1, links do
			local p = from:Lerp(to, k / links)
			local link = Instance.new("Part")
			link.Anchored = true
			link.CanCollide = false
			link.CanQuery = false
			link.CanTouch = false
			link.Material = if k % 3 == 0 then Enum.Material.Neon else Enum.Material.Metal
			link.Color = if k % 3 == 0 then glow else Color3.fromRGB(45, 42, 44)
			link.Size = Vector3.new(0.25, 0.45, 0.7)
			link.CFrame = CFrame.lookAt(p, to) * CFrame.Angles(0, 0, if k % 2 == 0 then math.rad(90) else 0)
			link.Parent = Workspace
			Debris:AddItem(link, 1.6)
			-- rise in, then get dragged down into the floor
			local start = link.CFrame
			link.CFrame = start - Vector3.new(0, 3, 0)
			TweenService:Create(link, TweenInfo.new(0.25), { CFrame = start }):Play()
			task.delay(0.6, function()
				TweenService:Create(link, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					CFrame = start - Vector3.new(0, 5, 0),
					Transparency = 1,
				}):Play()
			end)
		end
	end
	burst(
		h,
		SMOKE,
		second,
		Color3.new(0, 0, 0),
		25,
		NumberRange.new(2, 5),
		NumberRange.new(1, 1.6),
		NumberSequence.new(2, 4),
		{
			light = 0,
		}
	)
	local ring = neon(
		Vector3.new(0.15, 7, 7),
		CFrame.new(ground + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		glow,
		1.6
	)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 0.3
	fade(ring, 1.5, { Transparency = 1 })
	flash(h, glow, 4, 12, 1.2)
end

STYLES.flies = function(pos, main, _second, glow)
	local h = holder(pos, 3.5)
	burst(
		h,
		SPARKLE,
		Color3.fromRGB(8, 8, 6),
		Color3.fromRGB(20, 20, 12),
		120,
		NumberRange.new(2, 6),
		NumberRange.new(1.5, 2.5),
		NumberSequence.new(0.18),
		{
			drag = 1.5,
			accel = Vector3.new(0, 1, 0),
			light = 0,
		}
	)
	burst(
		h,
		SMOKE,
		main,
		Color3.new(0, 0, 0),
		15,
		NumberRange.new(1, 3),
		NumberRange.new(1, 2),
		NumberSequence.new(2, 3.5),
		{
			light = 0,
		}
	)
	flash(h, glow, 1.5, 8, 1.5)
end

STYLES.soulrip = function(pos, main, second, glow)
	local h = holder(pos, 3)
	local soul = neon(Vector3.new(1.4, 2.6, 1.4), CFrame.new(pos), glow, 2)
	soul.Shape = Enum.PartType.Ball
	soul.Transparency = 0.35
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.8, 0)
	a0.Parent = soul
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.8, 0)
	a1.Parent = soul
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(glow, main)
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Lifetime = 0.6
	trail.LightEmission = 1
	trail.Parent = soul
	TweenService:Create(soul, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = CFrame.new(pos + Vector3.new(0, 18, 0)) * CFrame.Angles(0, math.pi * 3, 0),
		Size = Vector3.new(0.4, 1.2, 0.4),
		Transparency = 1,
	}):Play()
	burst(h, SMOKE, second, main, 20, NumberRange.new(3, 6), NumberRange.new(0.7, 1.2), NumberSequence.new(1.5, 3), {
		light = 0.4,
	})
	flash(h, glow, 4, 14, 1.2)
end

-- Plays an item's kill FX at `pos` (no distance check). Unknown ids / Plain do nothing.
function KillFx.playAt(itemId: any, pos: Vector3, headshot: boolean?)
	local item = C.logic.get(itemId)
	if item == nil or item.kind ~= "killfx" or item.style == nil or item.colors == nil then
		return
	end
	local fn = STYLES[item.style :: string]
	if fn == nil or FxSettings.density() <= 0 then
		return
	end
	local cols = item.colors :: { { number } }
	fn(pos, rgb(cols[1]), rgb(cols[2]), rgb(cols[3]), headshot == true)
end

local started = false
function KillFx.start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(C.REMOTES_FOLDER, 60)
		local remote = folder and folder:WaitForChild("KillFx", 60)
		if remote == nil or not remote:IsA("RemoteEvent") then
			return
		end
		(remote :: RemoteEvent).OnClientEvent:Connect(function(itemId: any, pos: any, headshot: any)
			if typeof(pos) ~= "Vector3" then
				return
			end
			local cam = Workspace.CurrentCamera
			if cam and (cam.CFrame.Position - pos).Magnitude > CULL then
				return
			end
			KillFx.playAt(itemId, pos, headshot == true)
		end)
	end)
end

return KillFx
