--!strict
-- SoulRoom (server, D-114): builds a Soul Seal's room at SoulSealsConfig.ROOM_ORIGIN (far from every map; one room at
-- a time). A round stone floor in the seal's aura, a rim wall the players can't climb, eight pillars with glowing
-- trims, a raised altar in the centre with the seal's sigil, floating rune rings and aura lights. Built when a trial
-- starts, destroyed when the team goes home.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local S = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoulSealsConfig"))
local C = S.config

local SoulRoom = {}

export type Room = {
	model: Model,
	center: Vector3, -- floor level at the centre
	altar: Vector3, -- top of the altar (item spot)
	zombieSpots: { CFrame }, -- around the rim, facing in
	playerSpots: { CFrame }, -- near the altar, facing out
}

local function part(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function decor(p: Part): Part
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

local function lightOn(p: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
end

function SoulRoom.build(sealIndex: number): Room
	local seal = C.SEALS[sealIndex]
	local aura = C.rgb(seal.aura)
	local glow = C.rgb(seal.glow)
	local stone = Color3.fromRGB(26, 24, 28):Lerp(aura, 0.35)
	local o = C.ROOM_ORIGIN
	local center = Vector3.new(o[1], o[2], o[3])
	local r = C.ROOM_RADIUS

	local model = Instance.new("Model")
	model.Name = "SoulRoom_" .. seal.id
	-- floor: a thick disc, a darker inlay, a glowing ring
	part(
		model,
		"Floor",
		Vector3.new(4, r * 2 + 8, r * 2 + 8),
		CFrame.new(center - Vector3.new(0, 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		stone,
		Enum.Material.Slate
	).Shape =
		Enum.PartType.Cylinder
	local inlay = decor(
		part(
			model,
			"Inlay",
			Vector3.new(0.1, r * 1.3, r * 1.3),
			CFrame.new(center + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			aura:Lerp(Color3.new(0, 0, 0), 0.4),
			Enum.Material.Basalt
		)
	)
	inlay.Shape = Enum.PartType.Cylinder
	local ring = decor(
		part(
			model,
			"GlowRing",
			Vector3.new(0.12, r * 1.32, r * 1.32),
			CFrame.new(center + Vector3.new(0, 0.02, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			glow,
			Enum.Material.Neon
		)
	)
	ring.Shape = Enum.PartType.Cylinder
	-- rim wall: 32 segments, 16 studs high, with a glowing top band
	local SEG = 32
	for i = 1, SEG do
		local a = (i - 0.5) / SEG * math.pi * 2
		local at = center + Vector3.new(math.cos(a) * (r + 2), 8, math.sin(a) * (r + 2))
		local cf = CFrame.lookAt(at, Vector3.new(center.X, at.Y, center.Z))
		part(model, "Wall", Vector3.new(2 * math.pi * (r + 2) / SEG + 0.6, 18, 3), cf, stone, Enum.Material.Slate)
		decor(
			part(
				model,
				"WallBand",
				Vector3.new(2 * math.pi * (r + 2) / SEG + 0.6, 0.4, 0.3),
				cf * CFrame.new(0, 4, -1.6),
				glow,
				Enum.Material.Neon
			)
		)
	end
	-- an invisible lid so nobody climbs out
	local lid = part(
		model,
		"Lid",
		Vector3.new(r * 2 + 12, 2, r * 2 + 12),
		CFrame.new(center + Vector3.new(0, 30, 0)),
		stone,
		Enum.Material.Slate
	)
	lid.Transparency = 1
	-- eight pillars with neon trims and lights
	for i = 1, 8 do
		local a = (i - 1) / 8 * math.pi * 2
		local at = center + Vector3.new(math.cos(a) * r * 0.72, 7, math.sin(a) * r * 0.72)
		part(
			model,
			"Pillar",
			Vector3.new(3.2, 14, 3.2),
			CFrame.new(at),
			stone:Lerp(Color3.new(0, 0, 0), 0.2),
			Enum.Material.Slate
		)
		local trim = decor(
			part(
				model,
				"Trim",
				Vector3.new(3.4, 0.5, 3.4),
				CFrame.new(at + Vector3.new(0, 4, 0)),
				glow,
				Enum.Material.Neon
			)
		)
		lightOn(trim, glow, 24, 1.6)
		local flame = decor(
			part(
				model,
				"Flame",
				Vector3.new(1.2, 1.2, 1.2),
				CFrame.new(at + Vector3.new(0, 7.8, 0)),
				glow,
				Enum.Material.Neon
			)
		)
		flame.Shape = Enum.PartType.Ball
		local fire = Instance.new("Fire")
		fire.Color = glow
		fire.SecondaryColor = aura
		fire.Size = 4
		fire.Heat = 6
		fire.Parent = flame
	end
	-- the altar: three stepped blocks and the sigil
	part(
		model,
		"AltarBase",
		Vector3.new(12, 1.2, 12),
		CFrame.new(center + Vector3.new(0, 0.6, 0)),
		stone,
		Enum.Material.Slate
	)
	part(
		model,
		"AltarMid",
		Vector3.new(8, 1.2, 8),
		CFrame.new(center + Vector3.new(0, 1.8, 0)),
		stone,
		Enum.Material.Slate
	)
	part(
		model,
		"AltarTop",
		Vector3.new(5, 1, 5),
		CFrame.new(center + Vector3.new(0, 2.9, 0)),
		aura,
		Enum.Material.Marble
	)
	local sigil = decor(
		part(
			model,
			"Sigil",
			Vector3.new(0.1, 4.4, 4.4),
			CFrame.new(center + Vector3.new(0, 3.42, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			glow,
			Enum.Material.Neon
		)
	)
	sigil.Shape = Enum.PartType.Cylinder
	lightOn(sigil, glow, 40, 3)
	-- floating rune rings above the altar
	for i = 1, 3 do
		local rr = decor(
			part(
				model,
				"Rune",
				Vector3.new(0.15, 6 + i * 4, 6 + i * 4),
				CFrame.new(center + Vector3.new(0, 10 + i * 3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				glow,
				Enum.Material.ForceField
			)
		)
		rr.Shape = Enum.PartType.Cylinder
		rr:SetAttribute("Spin", (if i % 2 == 0 then -1 else 1) * (10 + i * 6)) -- deg / s, turned by the client fx
	end
	-- drifting aura motes over the whole floor
	local air = decor(
		part(
			model,
			"Air",
			Vector3.new(r * 1.6, 1, r * 1.6),
			CFrame.new(center + Vector3.new(0, 3, 0)),
			glow,
			Enum.Material.SmoothPlastic
		)
	)
	air.Transparency = 1
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	motes.Rate = 30
	motes.Lifetime = NumberRange.new(3, 6)
	motes.Speed = NumberRange.new(0.5, 2)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Acceleration = Vector3.new(0, 1.2, 0)
	motes.LightEmission = 1
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	motes.Color = ColorSequence.new(glow, aura)
	motes.Parent = air

	model.Parent = Workspace

	local zombieSpots: { CFrame } = {}
	for i = 1, 12 do
		local a = (i - 1) / 12 * math.pi * 2 + 0.13
		local at = center + Vector3.new(math.cos(a) * (r - 6), 3, math.sin(a) * (r - 6))
		table.insert(zombieSpots, CFrame.lookAt(at, Vector3.new(center.X, at.Y, center.Z)))
	end
	local playerSpots: { CFrame } = {}
	for i = 1, 8 do
		local a = (i - 1) / 8 * math.pi * 2 + 0.4
		local at = center + Vector3.new(math.cos(a) * 12, 3.5, math.sin(a) * 12)
		local out = at + (at - Vector3.new(center.X, at.Y, center.Z))
		table.insert(playerSpots, CFrame.lookAt(at, out))
	end
	return {
		model = model,
		center = center,
		altar = center + Vector3.new(0, 3.5, 0),
		zombieSpots = zombieSpots,
		playerSpots = playerSpots,
	}
end

return SoulRoom
