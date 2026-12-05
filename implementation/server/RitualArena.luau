--!strict
-- RitualArena (server, D-092): builds "the Blood Pit", the final-boss arena, at RitualConfig.ARENA_ORIGIN (far from every
-- map, so one builder serves them all). Flat, no cover: a dark stone disc, a rim wall the players can't climb, a giant
-- glowing five-point star with a double circle, blood pools and streaks everywhere, candles on the five tips and a
-- blood altar in the centre. Built when the rite drags the players in; destroyed when they leave.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RitualConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RitualConfig"))

local C = RitualConfig
local L = RitualConfig.logic

local RitualArena = {}

export type Arena = { model: Model, center: Vector3, tips: { Vector3 } }

local BLOOD = Color3.fromRGB(96, 6, 8)
local FRESH = Color3.fromRGB(140, 10, 12)
local GLOW = Color3.fromRGB(200, 16, 20)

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

-- A flat line on the floor from a to b (both at floor height).
local function line(
	model: Model,
	name: string,
	a: Vector3,
	b: Vector3,
	width: number,
	color: Color3,
	mat: Enum.Material,
	y: number
)
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local p = part(
		model,
		name,
		Vector3.new(width, 0.06, len),
		CFrame.lookAt(mid + Vector3.new(0, y, 0), b + Vector3.new(0, y, 0)),
		color,
		mat
	)
	return decor(p)
end

-- A round blood pool (flat cylinder) at `at`.
local function pool(model: Model, at: Vector3, radius: number, color: Color3, y: number)
	local p = part(
		model,
		"Blood",
		Vector3.new(0.05, radius * 2, radius * 2),
		CFrame.new(at + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		Enum.Material.Glass
	)
	p.Shape = Enum.PartType.Cylinder
	p.Reflectance = 0.15
	p.Transparency = 0.05
	return decor(p)
end

function RitualArena.build(): Arena
	local o = C.ARENA_ORIGIN
	local center = Vector3.new(o[1], o[2], o[3])
	local model = Instance.new("Model")
	model.Name = "BloodPit"
	local rng = Random.new(66)

	-- floor disc (top surface at center.Y)
	local floor = part(
		model,
		"Floor",
		Vector3.new(4, C.ARENA_RADIUS * 2 + 8, C.ARENA_RADIUS * 2 + 8),
		CFrame.new(center - Vector3.new(0, 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(74, 58, 56),
		Enum.Material.Slate
	)
	floor.Shape = Enum.PartType.Cylinder
	-- rim wall: 40 blocks around the edge, tall enough that nobody jumps out
	local segments = 40
	for i = 1, segments do
		local a = (i / segments) * math.pi * 2
		local r = C.ARENA_RADIUS + 2
		local at = center + Vector3.new(r * math.cos(a), 9, r * math.sin(a))
		part(
			model,
			"Rim",
			Vector3.new(2 * math.pi * r / segments + 0.6, 22, 3),
			CFrame.lookAt(at, Vector3.new(center.X, at.Y, center.Z)),
			Color3.fromRGB(28, 18, 18),
			Enum.Material.Basalt
		)
	end
	-- torches on the rim (every 4th block): the pit is lit red from all sides, no dark corners
	for i = 2, segments, 4 do
		local a = (i / segments) * math.pi * 2
		local r = C.ARENA_RADIUS - 0.5
		local at = center + Vector3.new(r * math.cos(a), 14, r * math.sin(a))
		local bowl = decor(
			part(
				model,
				"Torch",
				Vector3.new(1.6, 0.8, 1.6),
				CFrame.new(at),
				Color3.fromRGB(30, 20, 18),
				Enum.Material.Metal
			)
		)
		local fire = Instance.new("Fire")
		fire.Color = Color3.fromRGB(255, 60, 20)
		fire.SecondaryColor = Color3.fromRGB(120, 0, 0)
		fire.Size = 4
		fire.Heat = 8
		fire.Parent = bowl
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 60, 40)
		light.Range = 45
		light.Brightness = 2.2
		light.Parent = bowl
	end
	-- invisible lid on the rim so nothing escapes upward
	local lid = part(
		model,
		"Lid",
		Vector3.new(C.ARENA_RADIUS * 2 + 12, 1, C.ARENA_RADIUS * 2 + 12),
		CFrame.new(center + Vector3.new(0, 60, 0)),
		BLOOD,
		Enum.Material.SmoothPlastic
	)
	lid.Transparency = 1
	lid.CanQuery = false

	-- star: double circle + five lines, glowing blood
	local tips: { Vector3 } = {}
	for _, p in L.starPoints(C.STAR_RADIUS) do
		table.insert(tips, center + Vector3.new(p[1], 0, p[2]))
	end
	for _, pair in L.starLines() do
		line(model, "StarLine", tips[pair[1]], tips[pair[2]], 2.2, GLOW, Enum.Material.Neon, 0.04)
		line(model, "StarBlood", tips[pair[1]], tips[pair[2]], 4.2, BLOOD, Enum.Material.Glass, 0.02)
	end
	for _, r in { C.STAR_RADIUS + 1.5, C.STAR_RADIUS + 5 } do
		local n = 48
		for i = 1, n do
			local a1, a2 = (i / n) * math.pi * 2, ((i + 1) / n) * math.pi * 2
			line(
				model,
				"Circle",
				center + Vector3.new(r * math.cos(a1), 0, r * math.sin(a1)),
				center + Vector3.new(r * math.cos(a2), 0, r * math.sin(a2)),
				1.4,
				GLOW,
				Enum.Material.Neon,
				0.04
			)
		end
	end
	-- blood everywhere: big pools, small splashes, drag streaks
	for _ = 1, 70 do
		local a, r = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber()) * (C.ARENA_RADIUS - 4)
		pool(
			model,
			center + Vector3.new(r * math.cos(a), 0, r * math.sin(a)),
			rng:NextNumber(1.2, 6),
			if rng:NextNumber() < 0.5 then BLOOD else FRESH,
			0.01 + rng:NextNumber() * 0.01
		)
	end
	for _ = 1, 26 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(8, C.ARENA_RADIUS - 8)
		local from = center + Vector3.new(r * math.cos(a), 0, r * math.sin(a))
		local dir = rng:NextNumber(0, math.pi * 2)
		local to = from + Vector3.new(math.cos(dir), 0, math.sin(dir)) * rng:NextNumber(6, 18)
		line(model, "Streak", from, to, rng:NextNumber(0.6, 1.6), BLOOD, Enum.Material.Glass, 0.015)
	end
	-- blood running down the rim wall
	for i = 1, segments, 2 do
		local a = (i / segments) * math.pi * 2
		local r = C.ARENA_RADIUS + 0.45
		local h = rng:NextNumber(5, 16)
		local at = center + Vector3.new(r * math.cos(a), h / 2, r * math.sin(a))
		decor(
			part(
				model,
				"WallBlood",
				Vector3.new(rng:NextNumber(0.8, 2.4), h, 0.1),
				CFrame.lookAt(at, Vector3.new(center.X, at.Y, center.Z)),
				BLOOD,
				Enum.Material.Glass
			)
		)
	end
	-- candles on the tips (low: no cover), each a red light
	for i, tip in tips do
		for k = 1, 3 do
			local off = Vector3.new(math.cos(k * 2.1) * 1.6, 0, math.sin(k * 2.1) * 1.6)
			local h = 1 + k * 0.35
			local c = decor(
				part(
					model,
					"Candle",
					Vector3.new(0.5, h, 0.5),
					CFrame.new(tip + off + Vector3.new(0, h / 2, 0)),
					Color3.fromRGB(70, 10, 10),
					Enum.Material.SmoothPlastic
				)
			)
			local flame = decor(
				part(
					model,
					"Flame",
					Vector3.new(0.25, 0.45, 0.25),
					CFrame.new(tip + off + Vector3.new(0, h + 0.25, 0)),
					Color3.fromRGB(255, 120, 60),
					Enum.Material.Neon
				)
			)
			if k == 1 then
				local light = Instance.new("PointLight")
				light.Color = Color3.fromRGB(255, 50, 30)
				light.Range = 22
				light.Brightness = 2.5
				light.Parent = flame
			end
			c.Name = "Candle" .. i
		end
	end
	-- the altar in the centre (low slab, the boss rises from it)
	local altar = part(
		model,
		"Altar",
		Vector3.new(10, 0.6, 10),
		CFrame.new(center + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, math.rad(36), 0),
		Color3.fromRGB(40, 12, 12),
		Enum.Material.Basalt
	)
	altar.CanCollide = false
	pool(model, center, 4.5, FRESH, 0.62)
	local glow = Instance.new("PointLight")
	glow.Color = GLOW
	glow.Range = 40
	glow.Brightness = 3
	glow.Parent = altar
	model.Parent = Workspace
	return { model = model, center = center, tips = tips }
end

return RitualArena
