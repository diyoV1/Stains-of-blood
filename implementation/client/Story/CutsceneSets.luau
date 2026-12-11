--!strict
-- CutsceneSets (client, D-128): the places the story happens, built from parts at the stage origin (far above the
-- map) while a cutscene plays and destroyed after. Floor at local Y = 0; X east, Z south; most shots look north (-Z).
-- Our own simple set dressing: no assets, no copies of any map.
--   village  1911 Hollowmere: square, chapel (doors at z -28) and bell tower (bell at 12, 34, -34), houses, well
--   ossuary  the crypt under the chapel: stone box altar at (0, 0, -18), bone piers, candles, stairs at z +5
--   road     a night road, a dead truck at (3, 0, 0), the hill with Hollowmere's red glow far north
--   lab      1986 lab: containment tube at (0, 0, -12), consoles, warning lamps
--   gate     Zone-7 today: fence on z -10 with a gate gap, guard booth, floodlights, cooling towers
--   pit      the Blood Pit cavern: altar at (0, 0, -14), red light
--   core     the Zone-7 core room: green core at (0, 0, -16), wall monitor at (10, 6, -19.5)
--   depot    Ashfall: platform (y 1.5) along z 0..8, tracks z -6..-2, foundry with gantry (y 22) at z -38
--   foundry  the furnace floor: furnace mouth at (0, 0, -17)
--   dawn     a flatcar (y 2.2) on a rail line at sunrise, fields

local CutsceneSets = {}

type Builder = (root: Model) -> ()

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function box(
	root: Instance,
	name: string,
	pos: Vector3,
	size: Vector3,
	color: Color3,
	mat: Enum.Material?,
	rot: CFrame?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = CFrame.new(pos) * (rot or CFrame.identity)
	p.Color = color
	p.Material = mat or Enum.Material.Slate
	p.TopSurface = Enum.SurfaceType.Smooth
	p.Parent = root
	return p
end

local function cyl(
	root: Instance,
	name: string,
	pos: Vector3,
	height: number,
	dia: number,
	color: Color3,
	mat: Enum.Material?
): Part
	local p = box(root, name, pos, Vector3.new(height, dia, dia), color, mat, CFrame.Angles(0, 0, math.pi / 2))
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function light(part: BasePart, color: Color3, range: number, brightness: number, shadows: boolean?)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = shadows == true
	l.Parent = part
end

local function fire(part: BasePart, size: number, color: Color3?)
	local f = Instance.new("Fire")
	f.Size = size
	f.Heat = size * 1.4
	f.Color = color or rgb(255, 120, 40)
	f.SecondaryColor = rgb(200, 30, 10)
	f.Parent = part
end

local function lamp(root: Instance, pos: Vector3, color: Color3, range: number, brightness: number?)
	local b = box(root, "Lamp", pos, Vector3.new(0.6, 0.6, 0.6), color, Enum.Material.Neon)
	light(b, color, range, brightness or 1.5, true)
	return b
end

local function ground(root: Instance, size: number, color: Color3, mat: Enum.Material)
	box(root, "Ground", Vector3.new(0, -0.5, 0), Vector3.new(size, 1, size), color, mat)
end

local function house(root: Instance, x: number, z: number, w: number, d: number, h: number, yaw: number)
	local rot = CFrame.Angles(0, math.rad(yaw), 0)
	local base = CFrame.new(x, 0, z) * rot
	box(
		root,
		"House",
		(base * CFrame.new(0, h / 2, 0)).Position,
		Vector3.new(w, h, d),
		rgb(96, 86, 74),
		Enum.Material.Brick,
		rot
	)
	local roofL = box(
		root,
		"Roof",
		(base * CFrame.new(-w / 4, h + w / 6, 0)).Position,
		Vector3.new(w * 0.62, 0.6, d + 1),
		rgb(50, 36, 30),
		Enum.Material.WoodPlanks,
		rot * CFrame.Angles(0, 0, math.rad(32))
	)
	roofL.CastShadow = true
	box(
		root,
		"Roof",
		(base * CFrame.new(w / 4, h + w / 6, 0)).Position,
		Vector3.new(w * 0.62, 0.6, d + 1),
		rgb(50, 36, 30),
		Enum.Material.WoodPlanks,
		rot * CFrame.Angles(0, 0, math.rad(-32))
	)
	local win = box(
		root,
		"Window",
		(base * CFrame.new(0, h * 0.55, d / 2 + 0.05)).Position,
		Vector3.new(1.6, 1.4, 0.1),
		rgb(255, 190, 110),
		Enum.Material.Neon,
		rot
	)
	light(win, rgb(255, 180, 100), 10, 0.8)
end

local function tree(root: Instance, x: number, z: number, h: number)
	cyl(root, "Trunk", Vector3.new(x, h / 2, z), h, 1.2, rgb(40, 32, 26), Enum.Material.Wood)
	for i = 1, 3 do
		local a = i * 2.1 + x
		box(
			root,
			"Branch",
			Vector3.new(x + math.cos(a) * 2, h * (0.6 + i * 0.1), z + math.sin(a) * 2),
			Vector3.new(0.4, 0.4, 5),
			rgb(40, 32, 26),
			Enum.Material.Wood,
			CFrame.Angles(math.rad(30), a, 0)
		)
	end
end

local function zombieShape(root: Instance, x: number, z: number)
	-- far silhouettes only (close ones are actors)
	box(root, "Shape", Vector3.new(x, 3, z), Vector3.new(2, 4, 1), rgb(20, 18, 18), Enum.Material.SmoothPlastic)
	box(
		root,
		"ShapeHead",
		Vector3.new(x, 5.6, z),
		Vector3.new(1.1, 1.1, 1.1),
		rgb(20, 18, 18),
		Enum.Material.SmoothPlastic
	)
end

local SETS: { [string]: Builder } = {}

SETS.village = function(root)
	ground(root, 320, rgb(44, 48, 40), Enum.Material.Grass)
	box(root, "Square", Vector3.new(0, 0.05, 0), Vector3.new(40, 0.1, 40), rgb(70, 68, 64), Enum.Material.Cobblestone)
	-- chapel
	local stone = rgb(96, 94, 90)
	box(root, "Chapel", Vector3.new(0, 9, -40), Vector3.new(20, 18, 24), stone, Enum.Material.Slate)
	box(
		root,
		"ChapelRoof",
		Vector3.new(0, 21, -40),
		Vector3.new(14, 8, 25),
		rgb(40, 38, 40),
		Enum.Material.Slate,
		CFrame.Angles(0, 0, math.rad(45))
	)
	local door =
		box(root, "Door", Vector3.new(0, 4, -27.9), Vector3.new(5, 8, 0.4), rgb(60, 40, 28), Enum.Material.WoodPlanks)
	light(door, rgb(255, 170, 90), 14, 1)
	-- bell tower
	box(root, "Tower", Vector3.new(12, 16, -34), Vector3.new(8, 32, 8), stone, Enum.Material.Slate)
	box(root, "Belfry", Vector3.new(12, 35, -34), Vector3.new(8.4, 6, 8.4), rgb(70, 66, 62), Enum.Material.Slate).Transparency =
		0.4
	local bell = cyl(root, "Bell", Vector3.new(12, 34, -34), 3.2, 3.6, rgb(120, 96, 50), Enum.Material.Metal)
	bell.CFrame = CFrame.new(bell.Position) * CFrame.Angles(0, 0, math.pi / 2)
	box(
		root,
		"Spire",
		Vector3.new(12, 41, -34),
		Vector3.new(6, 6, 6),
		rgb(40, 38, 40),
		Enum.Material.Slate,
		CFrame.Angles(0, math.rad(45), math.rad(45))
	)
	-- houses around the square
	house(root, -28, -6, 12, 10, 8, 90)
	house(root, -30, 14, 10, 10, 7, 90)
	house(root, 28, -4, 12, 10, 8, -90)
	house(root, 30, 16, 10, 12, 7, -90)
	house(root, -10, 34, 12, 10, 7, 180)
	house(root, 14, 36, 10, 10, 8, 180)
	-- well and lamps
	cyl(root, "Well", Vector3.new(0, 1, 6), 2, 5, rgb(80, 78, 74), Enum.Material.Cobblestone)
	box(root, "WellBeam", Vector3.new(0, 4, 6), Vector3.new(6, 0.4, 0.4), rgb(60, 44, 30), Enum.Material.Wood)
	for _, x in { -14, 14 } do
		box(root, "Post", Vector3.new(x, 3, 12), Vector3.new(0.4, 6, 0.4), rgb(30, 30, 30), Enum.Material.Metal)
		lamp(root, Vector3.new(x, 6.2, 12), rgb(255, 180, 100), 22, 1.4)
	end
	-- graves behind the chapel
	for i = 0, 8 do
		box(
			root,
			"Grave",
			Vector3.new(-30 + i * 7, 1.3, -64 - (i % 3) * 4),
			Vector3.new(2, 2.6, 0.5),
			rgb(120, 118, 110),
			Enum.Material.Slate
		)
	end
	local moon =
		box(root, "Moon", Vector3.new(-80, 120, -260), Vector3.new(14, 14, 14), rgb(200, 210, 230), Enum.Material.Neon)
	moon.Shape = Enum.PartType.Ball
end

SETS.ossuary = function(root)
	local stone = rgb(70, 64, 58)
	box(root, "Floor", Vector3.new(0, -0.5, -10), Vector3.new(44, 1, 48), rgb(54, 50, 46), Enum.Material.Slate)
	box(root, "Ceiling", Vector3.new(0, 14.5, -10), Vector3.new(44, 1, 48), stone, Enum.Material.Slate)
	box(root, "WallN", Vector3.new(0, 7, -34), Vector3.new(44, 14, 1), stone, Enum.Material.Slate)
	box(root, "WallW", Vector3.new(-22, 7, -10), Vector3.new(1, 14, 48), stone, Enum.Material.Slate)
	box(root, "WallE", Vector3.new(22, 7, -10), Vector3.new(1, 14, 48), stone, Enum.Material.Slate)
	-- the stone box with its lid pushed aside
	box(root, "Box", Vector3.new(0, 1.5, -18), Vector3.new(6, 3, 3), rgb(90, 84, 76), Enum.Material.Marble)
	box(
		root,
		"Lid",
		Vector3.new(2.5, 3.2, -17.4),
		Vector3.new(6, 0.5, 3.2),
		rgb(100, 94, 86),
		Enum.Material.Marble,
		CFrame.Angles(0, math.rad(20), math.rad(-12))
	)
	-- bone piers (skull walls)
	for _, x in { -12, 12 } do
		for z = -28, 0, 8 do
			box(root, "Pier", Vector3.new(x, 7, z), Vector3.new(3, 14, 3), rgb(190, 178, 150), Enum.Material.Limestone)
			for k = 0, 4 do
				local s = box(
					root,
					"Skull",
					Vector3.new(x + (if x < 0 then 1.6 else -1.6), 2 + k * 2.4, z),
					Vector3.new(1, 1, 1),
					rgb(214, 204, 176),
					Enum.Material.Limestone
				)
				s.Shape = Enum.PartType.Ball
			end
		end
	end
	-- candles round the altar
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		local c = box(
			root,
			"Candle",
			Vector3.new(math.cos(a) * 5, 0.5, -18 + math.sin(a) * 4),
			Vector3.new(0.3, 1, 0.3),
			rgb(240, 230, 200),
			Enum.Material.SmoothPlastic
		)
		local flame = box(
			root,
			"Flame",
			c.Position + Vector3.new(0, 0.7, 0),
			Vector3.new(0.2, 0.35, 0.2),
			rgb(255, 170, 80),
			Enum.Material.Neon
		)
		if i % 3 == 0 then
			light(flame, rgb(255, 150, 70), 12, 1.2, true)
		end
	end
	-- stairs down from the east
	for i = 0, 6 do
		box(
			root,
			"Step",
			Vector3.new(7, i * 0.33, 4 + i * 1.2),
			Vector3.new(5, 0.33 + i * 0.66, 1.2),
			stone,
			Enum.Material.Slate
		)
	end
end

SETS.road = function(root)
	ground(root, 400, rgb(34, 40, 30), Enum.Material.Grass)
	box(root, "Road", Vector3.new(0, 0.05, -40), Vector3.new(16, 0.1, 220), rgb(40, 40, 42), Enum.Material.Asphalt)
	for z = -140, 60, 12 do
		box(
			root,
			"Line",
			Vector3.new(0, 0.12, z),
			Vector3.new(0.4, 0.05, 5),
			rgb(200, 190, 140),
			Enum.Material.SmoothPlastic
		)
	end
	-- the dead truck
	box(root, "TruckBed", Vector3.new(3, 2.6, 4), Vector3.new(6, 3, 9), rgb(60, 70, 54), Enum.Material.Metal)
	box(root, "TruckCab", Vector3.new(3, 3.2, -3), Vector3.new(6, 4.2, 5), rgb(66, 76, 58), Enum.Material.Metal)
	box(root, "Windshield", Vector3.new(3, 4.2, -5.55), Vector3.new(5, 1.8, 0.1), rgb(30, 40, 50), Enum.Material.Glass).Transparency =
		0.5
	box(root, "Dash", Vector3.new(3, 3, -4.5), Vector3.new(5.4, 0.4, 1), rgb(30, 30, 30), Enum.Material.SmoothPlastic)
	for _, p in { Vector3.new(0, 1, -3), Vector3.new(6, 1, -3), Vector3.new(0, 1, 6), Vector3.new(6, 1, 6) } do
		cyl(root, "Wheel", p, 0.9, 2.1, rgb(20, 20, 20), Enum.Material.Rubber).CFrame = CFrame.new(p)
	end
	for _, x in { 1, 5 } do
		local h = box(
			root,
			"Headlight",
			Vector3.new(x, 2.4, -5.6),
			Vector3.new(0.9, 0.6, 0.2),
			rgb(255, 240, 200),
			Enum.Material.Neon
		)
		local s = Instance.new("SpotLight")
		s.Face = Enum.NormalId.Front
		s.Range = 50
		s.Angle = 45
		s.Brightness = 2.4
		s.Color = rgb(255, 240, 210)
		s.Parent = h
	end
	for i = 0, 12 do
		tree(root, (if i % 2 == 0 then -16 else 16) + (i % 3) * 3, -120 + i * 14, 14 + (i % 4) * 3)
	end
	-- D-130: road flares (the fight on the road is lit by them)
	for _, p in { Vector3.new(-9, 0.4, -14), Vector3.new(0, 0.4, -24), Vector3.new(-7, 0.4, -36) } do
		local f = box(root, "Flare", p, Vector3.new(0.3, 0.3, 1.4), rgb(255, 70, 40), Enum.Material.Neon)
		light(f, rgb(255, 80, 45), 34, 1.3)
		fire(f, 2.5, rgb(255, 80, 40))
	end
	-- the hill and the red glow of Hollowmere
	box(
		root,
		"Hill",
		Vector3.new(0, -6, -230),
		Vector3.new(220, 50, 80),
		rgb(26, 30, 24),
		Enum.Material.Grass,
		CFrame.Angles(math.rad(-12), 0, 0)
	)
	local glow =
		box(root, "Glow", Vector3.new(0, 18, -250), Vector3.new(10, 10, 10), rgb(255, 40, 30), Enum.Material.Neon)
	glow.Transparency = 0.4
	light(glow, rgb(255, 40, 30), 60, 4)
	box(root, "Tower", Vector3.new(12, 30, -260), Vector3.new(6, 30, 6), rgb(20, 20, 22), Enum.Material.Slate)
end

SETS.lab = function(root)
	local wall = rgb(150, 156, 150)
	box(root, "Floor", Vector3.new(0, -0.5, -4), Vector3.new(50, 1, 44), rgb(110, 116, 110), Enum.Material.DiamondPlate)
	box(root, "Ceiling", Vector3.new(0, 16.5, -4), Vector3.new(50, 1, 44), rgb(90, 94, 90), Enum.Material.Metal)
	box(root, "WallN", Vector3.new(0, 8, -26), Vector3.new(50, 16, 1), wall, Enum.Material.Concrete)
	box(root, "WallW", Vector3.new(-25, 8, -4), Vector3.new(1, 16, 44), wall, Enum.Material.Concrete)
	box(root, "WallE", Vector3.new(25, 8, -4), Vector3.new(1, 16, 44), wall, Enum.Material.Concrete)
	-- the containment tube
	cyl(root, "TubeBase", Vector3.new(0, 0.6, -12), 1.2, 10, rgb(70, 74, 80), Enum.Material.Metal)
	local glass = cyl(root, "Tube", Vector3.new(0, 5.6, -12), 9, 8, rgb(170, 210, 220), Enum.Material.Glass)
	glass.CFrame = CFrame.new(glass.Position) * CFrame.Angles(0, 0, math.pi / 2)
	glass.Transparency = 0.6
	cyl(root, "TubeCap", Vector3.new(0, 10.6, -12), 1.2, 10, rgb(70, 74, 80), Enum.Material.Metal)
	-- consoles and lamps
	for _, x in { -10, 10 } do
		box(root, "Console", Vector3.new(x, 1.6, -4), Vector3.new(6, 3.2, 2), rgb(80, 86, 80), Enum.Material.Metal)
		local s = box(
			root,
			"Screen",
			Vector3.new(x, 3.6, -4.6),
			Vector3.new(4, 1.6, 0.6),
			rgb(90, 255, 120),
			Enum.Material.Neon,
			CFrame.Angles(math.rad(-20), 0, 0)
		)
		light(s, rgb(90, 255, 120), 8, 0.8)
	end
	for _, x in { -18, 18 } do
		local a = box(
			root,
			"Alarm",
			Vector3.new(x, 14, -25),
			Vector3.new(1.4, 1.4, 0.6),
			rgb(255, 60, 30),
			Enum.Material.Neon
		)
		a.Name = "AlarmLamp"
		light(a, rgb(255, 50, 30), 30, 0)
	end
	for z = -20, 12, 8 do
		lamp(root, Vector3.new(0, 15.6, z), rgb(230, 240, 255), 26, 1.2)
	end
end

SETS.gate = function(root)
	ground(root, 400, rgb(50, 52, 44), Enum.Material.Ground)
	box(root, "Road", Vector3.new(0, 0.05, 10), Vector3.new(16, 0.1, 80), rgb(44, 44, 46), Enum.Material.Asphalt)
	for x = -60, 60, 6 do
		if math.abs(x) > 8 then
			box(
				root,
				"FencePost",
				Vector3.new(x, 4, -10),
				Vector3.new(0.4, 8, 0.4),
				rgb(80, 82, 80),
				Enum.Material.Metal
			)
			local mesh = box(
				root,
				"Fence",
				Vector3.new(x + 3, 4, -10),
				Vector3.new(6, 7.5, 0.1),
				rgb(140, 140, 136),
				Enum.Material.ForceField
			)
			mesh.Transparency = 0.5
		end
	end
	box(
		root,
		"GateL",
		Vector3.new(-6, 4, -12),
		Vector3.new(0.4, 8, 6),
		rgb(80, 82, 80),
		Enum.Material.Metal,
		CFrame.Angles(0, math.rad(30), 0)
	)
	box(root, "Booth", Vector3.new(14, 3.5, -5), Vector3.new(6, 7, 6), rgb(110, 112, 100), Enum.Material.Concrete)
	local sign = box(
		root,
		"Sign",
		Vector3.new(-14, 7, -9.5),
		Vector3.new(8, 3, 0.2),
		rgb(220, 200, 40),
		Enum.Material.SmoothPlastic
	)
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Back
	g.Parent = sign
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextScaled = true
	t.Font = Enum.Font.GothamBlack
	t.Text = "ZONE 7 - NO ENTRY"
	t.TextColor3 = rgb(20, 20, 20)
	t.Parent = g
	for _, x in { -24, 24 } do
		box(root, "Mast", Vector3.new(x, 9, -14), Vector3.new(0.6, 18, 0.6), rgb(60, 60, 60), Enum.Material.Metal)
		local f = box(
			root,
			"Flood",
			Vector3.new(x, 18, -13.5),
			Vector3.new(2.4, 1.4, 1),
			rgb(230, 240, 210),
			Enum.Material.Neon
		)
		local s = Instance.new("SpotLight")
		s.Face = Enum.NormalId.Back
		s.Range = 60
		s.Angle = 70
		s.Brightness = 3
		s.Color = rgb(220, 240, 200)
		s.Parent = f
	end
	for _, x in { -50, 40 } do
		cyl(root, "CoolingTower", Vector3.new(x, 30, -170), 60, 46, rgb(110, 112, 108), Enum.Material.Concrete).CFrame = CFrame.new(
			x,
			30,
			-170
		) * CFrame.Angles(0, 0, math.pi / 2)
	end
	box(root, "Plant", Vector3.new(0, 20, -120), Vector3.new(60, 40, 30), rgb(90, 92, 88), Enum.Material.Concrete)
	local glow =
		box(root, "CoreGlow", Vector3.new(0, 42, -120), Vector3.new(6, 2, 6), rgb(120, 255, 90), Enum.Material.Neon)
	light(glow, rgb(120, 255, 90), 60, 3)
	for i = 0, 6 do
		zombieShape(root, -30 + i * 10, -60 - (i % 3) * 8)
	end
end

SETS.pit = function(root)
	box(root, "Floor", Vector3.new(0, -0.5, -6), Vector3.new(70, 1, 70), rgb(50, 14, 12), Enum.Material.Basalt)
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		box(
			root,
			"Rock",
			Vector3.new(math.cos(a) * 32, 10, -6 + math.sin(a) * 32),
			Vector3.new(14, 26, 8),
			rgb(40, 12, 10),
			Enum.Material.Basalt,
			CFrame.Angles(0, -a, math.rad(10))
		)
	end
	box(root, "Altar", Vector3.new(0, 1, -16), Vector3.new(8, 2, 5), rgb(70, 20, 18), Enum.Material.Marble)
	local pool = cyl(root, "Blood", Vector3.new(0, 0.06, -6), 0.1, 26, rgb(110, 6, 8), Enum.Material.Glass)
	pool.CFrame = CFrame.new(0, 0.06, -6) * CFrame.Angles(0, 0, math.pi / 2)
	local g = lamp(root, Vector3.new(0, 12, -10), rgb(255, 40, 30), 50, 2.5)
	g.Transparency = 1
	for _, x in { -14, 14 } do
		local b =
			box(root, "Brazier", Vector3.new(x, 1.5, -14), Vector3.new(2, 3, 2), rgb(40, 30, 26), Enum.Material.Metal)
		fire(b, 5)
		light(b, rgb(255, 120, 50), 20, 1.5, true)
	end
end

SETS.core = function(root)
	local wall = rgb(70, 76, 70)
	box(root, "Floor", Vector3.new(0, -0.5, -4), Vector3.new(44, 1, 44), rgb(60, 64, 60), Enum.Material.DiamondPlate)
	box(root, "WallN", Vector3.new(0, 12, -20), Vector3.new(44, 24, 1), wall, Enum.Material.Concrete)
	box(root, "WallW", Vector3.new(-22, 12, -4), Vector3.new(1, 24, 44), wall, Enum.Material.Concrete)
	box(root, "WallE", Vector3.new(22, 12, -4), Vector3.new(1, 24, 44), wall, Enum.Material.Concrete)
	local core = cyl(root, "Core", Vector3.new(0, 10, -14), 20, 8, rgb(90, 255, 80), Enum.Material.Neon)
	core.CFrame = CFrame.new(0, 10, -14) * CFrame.Angles(0, 0, math.pi / 2)
	core.Transparency = 0.35
	light(core, rgb(100, 255, 80), 40, 2.5)
	for k = 0, 3 do
		box(
			root,
			"Ring",
			Vector3.new(0, 3 + k * 5, -14),
			Vector3.new(10, 0.6, 10),
			rgb(60, 64, 60),
			Enum.Material.Metal
		)
	end
	box(root, "Monitor", Vector3.new(10, 6, -19.7), Vector3.new(6, 4, 0.4), rgb(20, 20, 22), Enum.Material.Metal)
	-- the masked face on the monitor (shown with the Screen actor glowing in front)
	local face = box(
		root,
		"MaskFace",
		Vector3.new(10, 6, -19.35),
		Vector3.new(1.6, 2, 0.1),
		rgb(240, 236, 228),
		Enum.Material.Marble
	)
	face.Transparency = 0.15
	for _, x in { 9.6, 10.4 } do
		box(
			root,
			"MaskEye",
			Vector3.new(x, 6.3, -19.28),
			Vector3.new(0.3, 0.16, 0.05),
			rgb(10, 10, 10),
			Enum.Material.SmoothPlastic
		)
	end
	for _, p in { Vector3.new(-16, 1, 6), Vector3.new(14, 1, 8), Vector3.new(-10, 1, 12) } do
		box(root, "Drum", p, Vector3.new(2, 2.6, 2), rgb(200, 180, 40), Enum.Material.Metal)
	end
end

SETS.depot = function(root)
	ground(root, 500, rgb(46, 34, 30), Enum.Material.Ground)
	box(root, "Platform", Vector3.new(0, 0.75, 4), Vector3.new(90, 1.5, 8), rgb(90, 84, 78), Enum.Material.Concrete)
	for _, z in { -6, -2 } do
		box(root, "Rail", Vector3.new(-40, 0.3, z), Vector3.new(300, 0.4, 0.4), rgb(70, 60, 54), Enum.Material.Metal)
	end
	for x = -180, 100, 4 do
		box(root, "Sleeper", Vector3.new(x, 0.1, -4), Vector3.new(1, 0.2, 7), rgb(50, 36, 26), Enum.Material.Wood)
	end
	for x = -36, 36, 18 do
		box(root, "Pillar", Vector3.new(x, 6, 7), Vector3.new(0.8, 10, 0.8), rgb(50, 46, 44), Enum.Material.Metal)
		lamp(root, Vector3.new(x, 10.5, 6), rgb(255, 170, 90), 18, 1.2)
	end
	box(root, "Canopy", Vector3.new(0, 11.5, 6), Vector3.new(90, 0.6, 10), rgb(60, 40, 34), Enum.Material.CorrodedMetal)
	-- the foundry and its gantry
	local wall = rgb(60, 48, 42)
	box(root, "Foundry", Vector3.new(0, 18, -60), Vector3.new(70, 36, 30), wall, Enum.Material.Brick)
	for _, x in { -24, -8, 18 } do
		cyl(root, "Chimney", Vector3.new(x, 46, -64), 22, 5, rgb(44, 36, 32), Enum.Material.Brick).CFrame = CFrame.new(
			x,
			46,
			-64
		) * CFrame.Angles(0, 0, math.pi / 2)
		local top = box(
			root,
			"ChimneyFire",
			Vector3.new(x, 57.5, -64),
			Vector3.new(4, 1, 4),
			rgb(255, 110, 40),
			Enum.Material.Neon
		)
		fire(top, 8)
	end
	box(root, "Gantry", Vector3.new(0, 21.5, -42), Vector3.new(26, 1, 10), rgb(40, 36, 34), Enum.Material.DiamondPlate)
	for _, x in { -12, 12 } do
		box(root, "GantryLeg", Vector3.new(x, 10.5, -38), Vector3.new(1, 21, 1), rgb(40, 36, 34), Enum.Material.Metal)
	end
	-- the Engine: a cage round the joined heart
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		box(
			root,
			"Cage",
			Vector3.new(math.cos(a) * 3, 25, -44 + math.sin(a) * 3),
			Vector3.new(0.4, 7, 0.4),
			rgb(30, 30, 30),
			Enum.Material.Metal
		)
	end
	local furnace =
		box(root, "Furnace", Vector3.new(0, 6, -44.6), Vector3.new(16, 10, 1), rgb(255, 100, 30), Enum.Material.Neon)
	light(furnace, rgb(255, 100, 40), 50, 3)
	local sky =
		box(root, "Sun", Vector3.new(120, 30, -300), Vector3.new(40, 40, 40), rgb(255, 90, 50), Enum.Material.Neon)
	sky.Shape = Enum.PartType.Ball
end

SETS.foundry = function(root)
	box(root, "Floor", Vector3.new(0, -0.5, -4), Vector3.new(60, 1, 50), rgb(54, 46, 42), Enum.Material.DiamondPlate)
	box(root, "WallN", Vector3.new(0, 14, -20), Vector3.new(60, 28, 1), rgb(60, 48, 42), Enum.Material.Brick)
	box(root, "Furnace", Vector3.new(0, 7, -19), Vector3.new(16, 14, 3), rgb(50, 40, 36), Enum.Material.Metal)
	local mouth =
		box(root, "Mouth", Vector3.new(0, 4, -17.4), Vector3.new(8, 6, 0.4), rgb(255, 110, 30), Enum.Material.Neon)
	fire(mouth, 10)
	light(mouth, rgb(255, 110, 40), 40, 3, true)
	for _, x in { -20, 20 } do
		box(root, "Crucible", Vector3.new(x, 3, -10), Vector3.new(6, 6, 6), rgb(40, 34, 30), Enum.Material.Metal)
		local m =
			box(root, "Molten", Vector3.new(x, 6.1, -10), Vector3.new(5, 0.2, 5), rgb(255, 140, 40), Enum.Material.Neon)
		light(m, rgb(255, 140, 40), 18, 1.5)
	end
	for x = -24, 24, 12 do
		box(root, "Chain", Vector3.new(x, 18, 0), Vector3.new(0.3, 16, 0.3), rgb(30, 30, 30), Enum.Material.Metal)
	end
end

-- D-130: Hollowmere's graveyard tonight: rows of graves, an open grave at (0, 0, -12), the bell tower, a red moon.
SETS.yard = function(root)
	ground(root, 320, rgb(38, 34, 30), Enum.Material.Ground)
	for x = -30, 30, 7 do
		for z = -44, -4, 9 do
			if math.abs(x) > 5 or z < -20 then
				box(
					root,
					"Grave",
					Vector3.new(x + (z % 3), 1.3, z),
					Vector3.new(2, 2.6, 0.5),
					rgb(96, 92, 88),
					Enum.Material.Slate,
					CFrame.Angles(math.rad((x * 7 + z) % 11 - 5), 0, math.rad((x + z * 3) % 13 - 6))
				)
			end
		end
	end
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		box(
			root,
			"Dirt",
			Vector3.new(math.cos(a) * 5, 0.2, -12 + math.sin(a) * 4),
			Vector3.new(3, 1.6, 2),
			rgb(54, 40, 30),
			Enum.Material.Ground,
			CFrame.Angles(0.3, a, 0.2)
		)
	end
	local hole =
		box(root, "Hole", Vector3.new(0, 0.04, -12), Vector3.new(7, 0.1, 5), rgb(14, 8, 8), Enum.Material.Slate)
	light(hole, rgb(255, 60, 20), 18, 2)
	box(root, "Tower", Vector3.new(14, 16, -30), Vector3.new(8, 32, 8), rgb(60, 56, 56), Enum.Material.Slate)
	box(root, "Belfry", Vector3.new(14, 35, -30), Vector3.new(8.4, 6, 8.4), rgb(50, 46, 46), Enum.Material.Slate).Transparency =
		0.5
	local bell = cyl(root, "Bell", Vector3.new(14, 34, -30), 3.2, 3.6, rgb(120, 96, 50), Enum.Material.Metal)
	light(bell, rgb(255, 60, 30), 20, 2)
	for i = 0, 5 do
		tree(root, -34 + i * 13, -56 - (i % 2) * 6, 16 + (i % 3) * 4)
	end
	for _, x in { -8, 8 } do
		lamp(root, Vector3.new(x, 5, 4), rgb(255, 120, 60), 22, 1.4)
		box(root, "Post", Vector3.new(x, 2.4, 4), Vector3.new(0.4, 4.8, 0.4), rgb(26, 24, 24), Enum.Material.Metal)
	end
	local moon =
		box(root, "Moon", Vector3.new(-40, 80, -170), Vector3.new(26, 26, 26), rgb(200, 40, 30), Enum.Material.Neon)
	moon.Shape = Enum.PartType.Ball
end

SETS.dawn = function(root)
	ground(root, 600, rgb(120, 130, 70), Enum.Material.Grass)
	for _, z in { -2, 2 } do
		box(root, "Rail", Vector3.new(0, 0.3, z), Vector3.new(600, 0.4, 0.4), rgb(90, 80, 70), Enum.Material.Metal)
	end
	box(root, "Flatcar", Vector3.new(0, 1.6, 0), Vector3.new(24, 1.2, 7), rgb(80, 60, 44), Enum.Material.WoodPlanks)
	for _, x in { -9, 9 } do
		for _, z in { -3, 3 } do
			cyl(root, "Wheel", Vector3.new(x, 0.9, z), 0.6, 1.8, rgb(40, 36, 34), Enum.Material.Metal).CFrame =
				CFrame.new(x, 0.9, z)
		end
	end
	box(root, "Engine", Vector3.new(-22, 5, 0), Vector3.new(18, 9, 7), rgb(40, 38, 36), Enum.Material.Metal)
	for i = 0, 10 do
		tree(root, -200 + i * 40, -30 - (i % 3) * 14, 12 + (i % 3) * 4)
	end
	local sun =
		box(root, "Sun", Vector3.new(-200, 30, -300), Vector3.new(50, 50, 50), rgb(255, 200, 140), Enum.Material.Neon)
	sun.Shape = Enum.PartType.Ball
	box(
		root,
		"Hills",
		Vector3.new(0, -4, -260),
		Vector3.new(800, 40, 60),
		rgb(90, 100, 70),
		Enum.Material.Grass,
		CFrame.Angles(math.rad(-8), 0, 0)
	)
end

-- D-139: the village at peace: a fire in the square, logs to sit on, lights between the houses
SETS.camp = function(root)
	SETS.village(root)
	local coals =
		box(root, "Coals", Vector3.new(0, 0.3, 18), Vector3.new(2, 0.6, 2), rgb(60, 30, 20), Enum.Material.Slate)
	fire(coals, 6)
	light(coals, rgb(255, 150, 70), 34, 1.1, true)
	for k = 0, 2 do
		box(
			root,
			"FireLog",
			Vector3.new(0, 0.6, 18),
			Vector3.new(0.5, 0.5, 3),
			rgb(50, 34, 24),
			Enum.Material.Wood,
			CFrame.Angles(math.rad(18), k * math.pi / 3, 0)
		)
	end
	for _, at in { { -5.6, 18, 0 }, { 5.6, 18, 0 }, { 0, 12.4, 90 }, { 0, 23.6, 90 } } do
		box(
			root,
			"SitLog",
			Vector3.new(at[1], 0.6, at[2]),
			Vector3.new(1.2, 1.2, 5),
			rgb(74, 52, 36),
			Enum.Material.Wood,
			CFrame.Angles(0, math.rad(at[3]), 0)
		)
	end
	-- a string of bulbs across the square
	for i = -8, 8 do
		local sag = 9.4 - (64 - i * i) * 0.03
		local b = box(
			root,
			"Bulb",
			Vector3.new(i * 2.2, sag, 10),
			Vector3.new(0.35, 0.35, 0.35),
			rgb(255, 214, 140),
			Enum.Material.Neon
		)
		b.Shape = Enum.PartType.Ball
		if i % 4 == 0 then
			light(b, rgb(255, 200, 120), 12, 0.7)
		end
	end
	-- the candles for the lost, along the chapel step
	for i = -2, 2 do
		local x = i * 1.6
		box(root, "Candle", Vector3.new(x, 0.5, -26.4), Vector3.new(0.4, 1, 0.4), rgb(236, 226, 200))
		local flame = box(
			root,
			"CandleFlame",
			Vector3.new(x, 1.3, -26.4),
			Vector3.new(0.25, 0.45, 0.25),
			rgb(255, 190, 90),
			Enum.Material.Neon
		)
		light(flame, rgb(255, 170, 80), 8, 0.8)
	end
end

-- the village with a soft light over the square, so faces can be read
local function lit(color: Color3, brightness: number): Builder
	return function(root)
		SETS.village(root)
		for _, at in { Vector3.new(-7, 11, 3), Vector3.new(8, 11, -10) } do
			local p = box(root, "Fill", at, Vector3.new(0.2, 0.2, 0.2), color)
			p.Transparency = 1
			light(p, color, 34, brightness)
		end
	end
end
SETS.village_dusk = lit(rgb(255, 200, 160), 1.1)
SETS.village_red = lit(rgb(255, 110, 100), 1.2)

-- D-139: the sea at sunrise, and four markers in the sand
SETS.sea = function(root)
	ground(root, 400, rgb(214, 186, 140), Enum.Material.Sand)
	local water = box(
		root,
		"Sea",
		Vector3.new(0, 0.15, -518),
		Vector3.new(2000, 0.4, 1000),
		rgb(70, 110, 140),
		Enum.Material.Glass
	)
	water.Reflectance = 0.25
	for i = 0, 5 do
		local foam = box(
			root,
			"Foam",
			Vector3.new((i - 2.5) * 60, 0.36, -18 - (i % 3) * 7),
			Vector3.new(70, 0.1, 1.2),
			rgb(250, 246, 240),
			Enum.Material.SmoothPlastic,
			CFrame.Angles(0, math.rad((i % 2) * 4 - 2), 0)
		)
		foam.Transparency = 0.35
	end
	local sun =
		box(root, "Sun", Vector3.new(0, 60, -800), Vector3.new(120, 120, 120), rgb(255, 190, 120), Enum.Material.Neon)
	sun.Shape = Enum.PartType.Ball
	local path = box(
		root,
		"SunPath",
		Vector3.new(0, 0.4, -330),
		Vector3.new(16, 0.1, 600),
		rgb(255, 210, 150),
		Enum.Material.Neon
	)
	path.Transparency = 0.6
	local wood = rgb(120, 92, 66)
	for k, x in { -4.5, -1.5, 1.5, 4.5 } do
		local tilt = CFrame.Angles(0, 0, math.rad((k % 2) * 8 - 4))
		box(root, "Marker", Vector3.new(x, 1.4, 3), Vector3.new(0.35, 2.8, 0.35), wood, Enum.Material.Wood, tilt)
		box(root, "MarkerArm", Vector3.new(x, 2.1, 3), Vector3.new(1.6, 0.3, 0.3), wood, Enum.Material.Wood, tilt)
	end
	-- what each of them loved: the book, the peaches, the music box, the letter
	local smooth = Enum.Material.SmoothPlastic
	box(root, "Book", Vector3.new(-4.5, 0.15, 4), Vector3.new(1, 0.25, 0.8), rgb(150, 40, 40), smooth)
	cyl(root, "Peaches", Vector3.new(-1.5, 0.4, 4), 0.8, 0.6, rgb(230, 140, 50), Enum.Material.Metal)
	box(root, "MusicBox", Vector3.new(1.5, 0.3, 4), Vector3.new(0.8, 0.6, 0.6), rgb(170, 130, 60), Enum.Material.Wood)
	box(root, "Letter", Vector3.new(4.5, 0.1, 4), Vector3.new(0.9, 0.05, 0.6), rgb(245, 240, 226), smooth)
end

-- Builds a set under a new Model at `origin`; returns it (nil for an unknown set).
function CutsceneSets.build(id: string, origin: Vector3): Model?
	local b = SETS[id]
	if b == nil then
		return nil
	end
	local root = Instance.new("Model")
	root.Name = "SoB_Set_" .. id
	b(root)
	root.WorldPivot = CFrame.identity -- the set was built around local (0, 0, 0)
	root:PivotTo(CFrame.new(origin))
	return root
end

function CutsceneSets.has(id: string): boolean
	return SETS[id] ~= nil
end

return CutsceneSets
