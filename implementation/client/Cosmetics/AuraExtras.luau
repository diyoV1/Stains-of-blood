--!strict
-- AuraExtras (D-120, client): the big pieces some auras add on top of their particles — wings, horns, crown, halo,
-- chains, ground cracks, glowing eyes, a fly swarm, orbiting bone shards. Built from plain parts, attachments and
-- Roblox's built-in particle textures (our own look; no imported art). AuraFx calls:
--   local x = AuraExtras.build(root, item, scale)   root = HumanoidRootPart; scale = density x PvP factor
--   x.apply(stage)   1 calm · 2 streak (bigger, brighter) · 3 pressure (same as 2; AuraFx plays the burst)
--   x.destroy()
-- Spinning pieces (crown, halo, chains, orbit) share one RenderStepped loop that only moves Weld.C0 values.

local RunService = game:GetService("RunService")

local AuraExtras = {}

local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

export type Extras = { apply: (stage: number) -> (), destroy: () -> () }

type Spinner = { weld: Weld, radius: number, height: number, phase: number, speed: number, tilt: number, bob: number }
local spinners: { Spinner } = {}
local loop: RBXScriptConnection? = nil

local function ensureLoop()
	if loop then
		return
	end
	loop = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		local i = 1
		while i <= #spinners do
			local s = spinners[i]
			if s.weld.Parent == nil then
				table.remove(spinners, i)
			else
				local a = t * s.speed + s.phase
				s.weld.C0 = CFrame.Angles(s.tilt, 0, 0)
					* CFrame.new(
						math.cos(a) * s.radius,
						s.height + math.sin(t * 2 + s.phase) * s.bob,
						math.sin(a) * s.radius
					)
					* CFrame.Angles(0, -a, 0)
				i += 1
			end
		end
		if #spinners == 0 and loop then
			loop:Disconnect()
			loop = nil
		end
	end)
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function piece(name: string, size: Vector3, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function weld(part0: BasePart, part1: BasePart, c0: CFrame): Weld
	local w = Instance.new("Weld")
	w.Part0 = part0
	w.Part1 = part1
	w.C0 = c0
	w.Parent = part1
	return w
end

local function emitter(parent: Instance, tex: string, c1: Color3, c2: Color3, light: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = tex
	e.Color = ColorSequence.new(c1, c2)
	e.LightEmission = light
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.4, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-90, 90)
	e.Parent = parent
	return e
end

function AuraExtras.build(root: BasePart, item: any, scale: number): Extras?
	local list = item.fx :: { string }?
	if list == nil or #list == 0 or item.colors == nil then
		return nil
	end
	local cols = item.colors :: { { number } }
	local main, second, glow = rgb(cols[1]), rgb(cols[2]), rgb(cols[3])
	local dark = item.theme == "void" or item.theme == "rot" or item.theme == "sovereign"
	local model = root.Parent
	local headInst = model and model:FindFirstChild("Head")
	local head: BasePart = if headInst and headInst:IsA("BasePart") then headInst else root
	local headTop = if head == root then 2.5 else head.Size.Y / 2

	local folder = Instance.new("Folder")
	folder.Name = "SoB_AuraExtras"
	folder.Parent = model or root
	-- each extra registers how it reacts to the stage: f(stage) where 1 = calm, 2+ = streak
	local stageFns: { (number) -> () } = {}

	local function spin(
		w: Weld,
		radius: number,
		height: number,
		phase: number,
		speed: number,
		tilt: number,
		bob: number
	)
		table.insert(
			spinners,
			{ weld = w, radius = radius, height = height, phase = phase, speed = speed, tilt = tilt, bob = bob }
		)
		ensureLoop()
	end

	for _, kind in list do
		if kind == "wings" then
			-- two fans of 3 "feathers" each: emitters locked to the part, streaming out and up behind the shoulders
			local back = piece("WingRoot", Vector3.new(0.2, 0.2, 0.2), glow, Enum.Material.Neon, folder)
			back.Transparency = 1
			weld(root, back, CFrame.new(0, 0.9, 0.55))
			local emitters: { ParticleEmitter } = {}
			for side = -1, 1, 2 do
				for f, ang in { 20, 45, 70 } do
					local a = Instance.new("Attachment")
					-- Top of the attachment points out sideways (+/-X), raised by `ang`
					a.CFrame = CFrame.new(side * 0.3, 0, 0) * CFrame.Angles(0, 0, -side * math.rad(90 - ang))
					a.Parent = back
					local e = emitter(a, if dark then SMOKE else FIRE, main, second, if dark then 0.25 else 0.9)
					e.EmissionDirection = Enum.NormalId.Top
					e.LockedToPart = true
					e.Speed = NumberRange.new(5 + f, 7 + f)
					e.Lifetime = NumberRange.new(0.45, 0.6)
					e.SpreadAngle = Vector2.new(4, 4)
					e.Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.5),
						NumberSequenceKeypoint.new(0.6, 1.4),
						NumberSequenceKeypoint.new(1, 0.4),
					})
					table.insert(emitters, e)
				end
			end
			table.insert(stageFns, function(s: number)
				for _, e in emitters do
					e.Rate = (if s >= 2 then 60 else 32) * scale
				end
			end)
		elseif kind == "horns" then
			-- two curved horns: 4 shrinking neon segments each, bending up and back; flame at the tips
			for side = -1, 1, 2 do
				local cf = CFrame.new(side * head.Size.X * 0.28, headTop * 0.7, -head.Size.Z * 0.1)
				local size = 0.34
				local last: Part? = nil
				for seg = 1, 4 do
					local p = piece(
						"Horn",
						Vector3.new(size, size * 1.6, size),
						if seg <= 2 then second else main,
						Enum.Material.Neon,
						folder
					)
					weld(head, p, cf)
					cf = cf * CFrame.Angles(math.rad(-18), 0, math.rad(side * -14)) * CFrame.new(0, size * 1.2, 0)
					size *= 0.75
					last = p
				end
				if last then
					local e = emitter(last, FIRE, glow, main, 1)
					e.Size = NumberSequence.new(0.35, 0)
					e.Speed = NumberRange.new(1, 2)
					e.Lifetime = NumberRange.new(0.3, 0.5)
					e.Rate = 20 * scale
				end
			end
		elseif kind == "crown" or kind == "halo" then
			-- a ring of flames (crown) or a dark glowing ring (halo) floating over the head, slowly turning
			local n = if kind == "crown" then 7 else 12
			local h = headTop + (if kind == "crown" then 0.55 else 1.05)
			local r = if kind == "crown" then 0.75 else 1.0
			local flames: { ParticleEmitter } = {}
			for i = 1, n do
				local p = piece(
					if kind == "crown" then "CrownSpike" else "HaloBead",
					if kind == "crown" then Vector3.new(0.16, 0.5, 0.16) else Vector3.new(0.22, 0.22, 0.22),
					if kind == "crown" then glow else (if dark then second else glow),
					Enum.Material.Neon,
					folder
				)
				p.Shape = if kind == "crown" then Enum.PartType.Block else Enum.PartType.Ball
				local w = weld(head, p, CFrame.new())
				spin(w, r, h, (i / n) * math.pi * 2, if kind == "crown" then 0.6 else -0.4, 0, 0.05)
				if kind == "crown" then
					local e = emitter(p, FIRE, glow, main, 1)
					e.Size = NumberSequence.new(0.45, 0)
					e.Speed = NumberRange.new(1.5, 3)
					e.Lifetime = NumberRange.new(0.3, 0.5)
					table.insert(flames, e)
				end
			end
			local l = Instance.new("PointLight")
			l.Color = glow
			l.Range = 6
			l.Brightness = 1.5
			l.Parent = head
			table.insert(stageFns, function(s: number)
				for _, e in flames do
					e.Rate = (if s >= 2 then 30 else 14) * scale
				end
				l.Brightness = if s >= 2 then 3 else 1.5
			end)
			local holder = l
			folder.Destroying:Once(function()
				holder:Destroy()
			end)
		elseif kind == "chains" or kind == "orbit" then
			-- links (chains: dark metal + glow) or bone shards (orbit) circling the body on two tilted rings
			for ring = 1, 2 do
				for i = 1, 9 do
					local p = piece(
						if kind == "chains" then "ChainLink" else "BoneShard",
						if kind == "chains" then Vector3.new(0.18, 0.32, 0.5) else Vector3.new(0.15, 0.15, 0.6),
						if kind == "chains" then (if i % 3 == 0 then glow else Color3.fromRGB(40, 38, 40)) else main,
						if kind == "chains" and i % 3 ~= 0 then Enum.Material.Metal else Enum.Material.Neon,
						folder
					)
					local w = weld(root, p, CFrame.new())
					spin(
						w,
						1.9 + ring * 0.25,
						if ring == 1 then -0.6 else 0.6,
						(i / 9) * math.pi * 2 + ring,
						(if ring == 1 then 1.4 else -1.1) * (if kind == "orbit" then 1.3 else 1),
						math.rad(if ring == 1 then 12 else -15),
						0.12
					)
				end
			end
		elseif kind == "cracks" then
			-- glowing cracks spreading on the ground from your feet; pulse brighter in a streak
			local bars: { Part } = {}
			local rng = Random.new(#item.id)
			for i = 1, 9 do
				local len = rng:NextNumber(1.6, 3.6)
				local ang = (i / 9) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
				local p = piece("Crack", Vector3.new(0.12, 0.05, len), glow, Enum.Material.Neon, folder)
				weld(root, p, CFrame.new(0, -2.95, 0) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, -len / 2 - 0.4))
				table.insert(bars, p)
			end
			local hot = emitter(root, FIRE, glow, second, 1)
			hot.EmissionDirection = Enum.NormalId.Top
			hot.Shape = Enum.ParticleEmitterShape.Disc
			hot.Size = NumberSequence.new(0.6, 0)
			hot.Speed = NumberRange.new(1, 3)
			hot.Lifetime = NumberRange.new(0.4, 0.7)
			hot.Parent = folder
			local att = Instance.new("Attachment")
			att.Position = Vector3.new(0, -2.9, 0)
			att.Parent = root
			hot.Parent = att
			folder.Destroying:Once(function()
				att:Destroy()
			end)
			table.insert(stageFns, function(s: number)
				for _, b in bars do
					b.Transparency = if s >= 2 then 0 else 0.35
					b.Size = Vector3.new(if s >= 2 then 0.2 else 0.12, 0.05, b.Size.Z)
				end
				hot.Rate = (if s >= 2 then 30 else 8) * scale
			end)
		elseif kind == "eyes" then
			-- two glowing eyes with a short smoke trail
			for side = -1, 1, 2 do
				local p = piece("Eye", Vector3.new(0.16, 0.1, 0.05), glow, Enum.Material.Neon, folder)
				weld(head, p, CFrame.new(side * head.Size.X * 0.17, head.Size.Y * 0.08, -head.Size.Z * 0.5))
				local e = emitter(p, SMOKE, glow, second, 1)
				e.Size = NumberSequence.new(0.25, 0)
				e.Speed = NumberRange.new(0.5, 1)
				e.Lifetime = NumberRange.new(0.3, 0.6)
				e.Rate = 10 * scale
			end
		elseif kind == "flies" then
			local e = Instance.new("ParticleEmitter")
			e.Texture = SPARKLE
			e.Color = ColorSequence.new(Color3.fromRGB(10, 10, 8))
			e.LightEmission = 0
			e.Size = NumberSequence.new(0.14)
			e.Speed = NumberRange.new(1.5, 4)
			e.Lifetime = NumberRange.new(1, 2)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Drag = 2
			e.RotSpeed = NumberRange.new(-300, 300)
			e.Acceleration = Vector3.new(0, 1.5, 0)
			e.Shape = Enum.ParticleEmitterShape.Sphere
			e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
			e.Parent = root
			folder.Destroying:Once(function()
				e:Destroy()
			end)
			table.insert(stageFns, function(s: number)
				e.Rate = (if s >= 2 then 70 else 30) * scale
			end)
		end
	end

	return {
		apply = function(stage: number)
			for _, f in stageFns do
				f(stage)
			end
		end,
		destroy = function()
			folder:Destroy()
		end,
	}
end

return AuraExtras
