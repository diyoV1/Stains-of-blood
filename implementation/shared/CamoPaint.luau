--!strict
-- CamoPaint (shared, Roblox API, D-100 / D-105): paints a built weapon model with a camo (CamoConfig.CAMOS[index]).
-- Painted: every visible, non-glowing part of the gun body (two-tone camos alternate colour / material part by part).
-- Kept: Neon parts (coils, cells, sights), invisible parts, the muzzle flash, decals / logos. Imported meshes lose their
-- texture on the painted copy only (a camo replaces the skin); the shared original model is never touched.
-- Mastery camos also get their always-on effects here (particles, a light), so the gun other players see has them too:
--   Silver / Gold: glints; Ultra: twinkling stars + a violet nebula haze + light; Devil: rising embers + a red haze
--   + a red light. The moving parts of the effect (shine sweep, colour drift, the orbiting red atoms with their glowing
--   trails, light pulse) run on each client: the model is tagged CamoConfig FX_TAG with attribute "CamoFx" and
--   client/Weapon/CamoFx animates it. Particle textures are Roblox's built-in rbxasset ones (no upload needed).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local CamoConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CamoConfig"))
local SatanKit = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SatanKit")) -- D-140
local CamoTextures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CamoTextures")) -- D-108

local CamoPaint = {}

CamoPaint.FX_TAG = "SoB_CamoFx"
local SKIP = { MuzzleFlash = true, Logo = true }
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function material(name: string?): Enum.Material
	local ok, m = pcall(function()
		return (Enum.Material :: any)[name or ""]
	end)
	return if ok and m then m else Enum.Material.SmoothPlastic
end

-- The parts a camo paints, biggest first (the first one carries the particles).
function CamoPaint.parts(model: Model): { BasePart }
	local list = {}
	for _, d in model:GetDescendants() do
		if
			d:IsA("BasePart")
			and d.Material ~= Enum.Material.Neon
			and d.Transparency < 0.95
			and not SKIP[d.Name]
			and not SatanKit.owns(d.Name)
		then
			table.insert(list, d)
		end
	end
	return list
end

local function biggest(list: { BasePart }): BasePart?
	local best: BasePart? = nil
	local size = -1
	for _, p in list do
		local v = p.Size.X * p.Size.Y * p.Size.Z
		if v > size then
			best, size = p, v
		end
	end
	return best
end

local function emitter(parent: BasePart, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "CamoFx"
	e.LightEmission = 1
	e.LockedToPart = false
	e.Speed = NumberRange.new(0)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	for k, v in props do
		pcall(function()
			(e :: any)[k] = v -- pcall: a property this Roblox version lacks is skipped
		end)
	end
	e.Parent = parent
	return e
end

local function light(parent: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Name = "CamoFx"
	l.Color = color
	l.Range = range
	l.Brightness = brightness * 0.3 -- they stack (up to three per gun) and sit a stud from your eyes
	l.Shadows = false
	l.Parent = parent
end

-- Effect size in studs: follows the gun length but never so small that it vanishes on screen.
local function sz(s: number, share: number, floor: number): number
	return math.max(share * s, floor)
end

local function addFx(model: Model, list: { BasePart }, fx: string)
	local body = biggest(list)
	if body == nil then
		return
	end
	local ext = model:GetExtentsSize()
	local s = math.max(ext.X, ext.Y, ext.Z, 0.5) -- gun length in studs: effect sizes follow it
	if fx == "shine" then
		local gold = model:GetAttribute("Camo") == "Gold"
		emitter(body, { -- glints popping on the metal
			Texture = SPARKLE,
			Rate = 9,
			Brightness = 1.2,
			Lifetime = NumberRange.new(0.25, 0.5),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.4, sz(s, 0.12, 0.3)),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Color = ColorSequence.new(if gold then Color3.fromRGB(255, 225, 130) else Color3.fromRGB(240, 248, 255)),
		})
		light(body, if gold then Color3.fromRGB(255, 200, 90) else Color3.fromRGB(220, 235, 255), 0.6 * s + 2, 0.6)
	elseif fx == "galaxy" then
		emitter(body, { -- stars
			Texture = SPARKLE,
			Rate = 28,
			Brightness = 1.6,
			Lifetime = NumberRange.new(0.8, 1.8),
			Speed = NumberRange.new(0.03 * s, 0.1 * s),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.3, sz(s, 0.07, 0.16)),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 190, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 140, 230)),
			}),
		})
		emitter(body, { -- nebula haze
			Texture = SMOKE,
			Rate = 5,
			Brightness = 0.8,
			Lifetime = NumberRange.new(1.2, 2),
			Speed = NumberRange.new(0.03 * s),
			RotSpeed = NumberRange.new(-25, 25),
			Size = NumberSequence.new(sz(s, 0.2, 0.4), sz(s, 0.4, 0.8)),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.4, 0.55),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Color = ColorSequence.new(Color3.fromRGB(120, 60, 255), Color3.fromRGB(255, 70, 200)),
		})
		light(body, Color3.fromRGB(150, 90, 255), 1.2 * s + 4, 2.5)
	elseif fx == "hell" then
		emitter(body, { -- rising embers
			Texture = SPARKLE,
			Rate = 40,
			Brightness = 2,
			Lifetime = NumberRange.new(0.8, 1.6),
			Speed = NumberRange.new(0.08 * s, 0.25 * s),
			Acceleration = Vector3.new(0, 0.9 * s, 0),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, sz(s, 0.06, 0.14)),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Color = ColorSequence.new(Color3.fromRGB(255, 90, 20), Color3.fromRGB(200, 0, 0)),
		})
		emitter(body, { -- hellfire licking off the gun
			Texture = FIRE,
			Rate = 18,
			Brightness = 1.2,
			Lifetime = NumberRange.new(0.35, 0.7),
			Speed = NumberRange.new(0.05 * s, 0.12 * s),
			Acceleration = Vector3.new(0, 0.8 * s, 0),
			Size = NumberSequence.new(sz(s, 0.18, 0.35), 0),
			Transparency = NumberSequence.new(0.3, 1),
			Color = ColorSequence.new(Color3.fromRGB(255, 40, 10), Color3.fromRGB(120, 0, 0)),
		})
		emitter(body, { -- dark smoke
			Texture = SMOKE,
			Rate = 4,
			LightEmission = 0,
			Lifetime = NumberRange.new(1, 1.6),
			Speed = NumberRange.new(0.05 * s),
			Acceleration = Vector3.new(0, 0.5 * s, 0),
			Size = NumberSequence.new(sz(s, 0.2, 0.4), sz(s, 0.5, 1)),
			Transparency = NumberSequence.new(0.6, 1),
			Color = ColorSequence.new(Color3.fromRGB(30, 4, 4)),
		})
		light(body, Color3.fromRGB(255, 30, 20), 1.2 * s + 4, 3)
	elseif fx == "goat" then
		-- 2026-12-06 GOAT: every mastery layer at once (stars + nebula, embers + hellfire), then gold glints and a
		-- golden crown of light; the one outline below is gold.
		addFx(model, list, "galaxy")
		addFx(model, list, "hell")
		for _, d in model:GetChildren() do
			if d:IsA("Highlight") and d.Name == "CamoFx" then
				d:Destroy()
			end
		end
		emitter(body, { -- big gold glints
			Texture = SPARKLE,
			Rate = 24,
			Brightness = 2.4,
			Lifetime = NumberRange.new(0.3, 0.7),
			Speed = NumberRange.new(0.02 * s, 0.08 * s),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.4, sz(s, 0.16, 0.4)),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Color = ColorSequence.new(Color3.fromRGB(255, 240, 170), Color3.fromRGB(255, 180, 40)),
		})
		light(body, Color3.fromRGB(255, 200, 80), 1.5 * s + 5, 3)
	end
	-- 2026-12-06 elemental camos: particles here (everyone sees them); the floating 3D piece is client-side (CamoFx)
	if fx == "void" then
		emitter(body, { -- dark matter: dark violet motes drifting slowly around the gun
			Texture = SPARKLE,
			Rate = 26,
			LightEmission = 0.2,
			Brightness = 0.8,
			Lifetime = NumberRange.new(1.5, 3),
			Speed = NumberRange.new(0.02 * s, 0.06 * s),
			RotSpeed = NumberRange.new(-60, 60),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.3, sz(s, 0.05, 0.12)),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Color = ColorSequence.new(Color3.fromRGB(60, 20, 120), Color3.fromRGB(10, 4, 20)),
		})
		emitter(body, { -- black haze
			Texture = SMOKE,
			Rate = 6,
			LightEmission = 0,
			Lifetime = NumberRange.new(1.4, 2.4),
			Speed = NumberRange.new(0.02 * s),
			RotSpeed = NumberRange.new(-20, 20),
			Size = NumberSequence.new(sz(s, 0.25, 0.5), sz(s, 0.5, 1)),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.4, 0.4),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Color = ColorSequence.new(Color3.fromRGB(8, 2, 16)),
		})
		light(body, Color3.fromRGB(110, 50, 255), 1 * s + 3, 1.5)
	elseif fx == "fire" then
		emitter(body, { -- flames running along the gun
			Texture = FIRE,
			Rate = 30,
			Brightness = 1.6,
			Lifetime = NumberRange.new(0.3, 0.6),
			Speed = NumberRange.new(0.05 * s, 0.12 * s),
			Acceleration = Vector3.new(0, 1 * s, 0),
			Size = NumberSequence.new(sz(s, 0.2, 0.4), 0),
			Transparency = NumberSequence.new(0.2, 1),
			Color = ColorSequence.new(Color3.fromRGB(255, 200, 60), Color3.fromRGB(255, 60, 10)),
		})
		emitter(body, { -- sparks
			Texture = SPARKLE,
			Rate = 30,
			Brightness = 2,
			Lifetime = NumberRange.new(0.5, 1.1),
			Speed = NumberRange.new(0.1 * s, 0.3 * s),
			Acceleration = Vector3.new(0, 0.8 * s, 0),
			Size = NumberSequence.new(sz(s, 0.05, 0.12), 0),
			Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 90, 20)),
		})
		light(body, Color3.fromRGB(255, 120, 30), 1.3 * s + 4, 3)
	elseif fx == "water" then
		emitter(body, { -- bubbles rising
			Texture = SPARKLE,
			Rate = 18,
			Brightness = 0.8,
			Lifetime = NumberRange.new(1, 2),
			Speed = NumberRange.new(0.02 * s, 0.05 * s),
			Acceleration = Vector3.new(0, 0.3 * s, 0),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.3, sz(s, 0.06, 0.14)),
				NumberSequenceKeypoint.new(1, sz(s, 0.03, 0.06)),
			}),
			Color = ColorSequence.new(Color3.fromRGB(200, 240, 255), Color3.fromRGB(80, 170, 255)),
		})
		emitter(body, { -- drips falling off the gun
			Texture = SPARKLE,
			Rate = 10,
			Brightness = 0.8,
			Lifetime = NumberRange.new(0.5, 0.8),
			Speed = NumberRange.new(0),
			Acceleration = Vector3.new(0, -2.5 * s, 0),
			Size = NumberSequence.new(sz(s, 0.04, 0.1), sz(s, 0.02, 0.05)),
			Color = ColorSequence.new(Color3.fromRGB(120, 200, 255)),
		})
		emitter(body, { -- sea mist
			Texture = SMOKE,
			Rate = 4,
			Lifetime = NumberRange.new(1.2, 2),
			Speed = NumberRange.new(0.03 * s),
			Size = NumberSequence.new(sz(s, 0.2, 0.4), sz(s, 0.45, 0.9)),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.4, 0.6),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Color = ColorSequence.new(Color3.fromRGB(90, 180, 255)),
		})
		light(body, Color3.fromRGB(80, 170, 255), 1.1 * s + 3, 2)
	elseif fx == "light" then
		emitter(body, { -- big white-gold glints
			Texture = SPARKLE,
			Rate = 30,
			Brightness = 2.8,
			Lifetime = NumberRange.new(0.4, 0.9),
			Speed = NumberRange.new(0.03 * s, 0.1 * s),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.4, sz(s, 0.18, 0.4)),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Color = ColorSequence.new(Color3.fromRGB(255, 255, 240), Color3.fromRGB(255, 215, 110)),
		})
		emitter(body, { -- soft halo
			Texture = SMOKE,
			Rate = 5,
			Brightness = 1.2,
			Lifetime = NumberRange.new(1, 1.6),
			Speed = NumberRange.new(0.02 * s),
			Size = NumberSequence.new(sz(s, 0.3, 0.6), sz(s, 0.6, 1.2)),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.4, 0.7),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Color = ColorSequence.new(Color3.fromRGB(255, 245, 210)),
		})
		light(body, Color3.fromRGB(255, 240, 200), 1.6 * s + 6, 3.5)
	elseif fx == "storm" then
		emitter(body, { -- electric sparks jumping off the gun
			Texture = SPARKLE,
			Rate = 45,
			Brightness = 2.4,
			Lifetime = NumberRange.new(0.08, 0.2),
			Speed = NumberRange.new(0.3 * s, 0.7 * s),
			Size = NumberSequence.new(sz(s, 0.08, 0.18), 0),
			Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(140, 160, 255)),
		})
		emitter(body, { -- storm cloud haze
			Texture = SMOKE,
			Rate = 5,
			LightEmission = 0.3,
			Lifetime = NumberRange.new(1, 1.8),
			Speed = NumberRange.new(0.03 * s),
			Size = NumberSequence.new(sz(s, 0.25, 0.5), sz(s, 0.5, 1)),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.4, 0.55),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Color = ColorSequence.new(Color3.fromRGB(60, 66, 100)),
		})
		light(body, Color3.fromRGB(150, 170, 255), 1.2 * s + 4, 2)
	end
	if fx == "satan" then -- D-140: blood pours off it, hellfire and souls rise from it
		emitter(body, { -- blood dripping
			Texture = SPARKLE,
			Rate = 34,
			LightEmission = 0.1,
			Brightness = 0.9,
			Lifetime = NumberRange.new(0.6, 1),
			Speed = NumberRange.new(0),
			Acceleration = Vector3.new(0, -3 * s, 0),
			Size = NumberSequence.new(sz(s, 0.06, 0.14), sz(s, 0.02, 0.05)),
			Squash = NumberSequence.new(1, 2),
			Color = ColorSequence.new(Color3.fromRGB(190, 0, 6), Color3.fromRGB(70, 0, 0)),
		})
		emitter(body, { -- hellfire
			Texture = FIRE,
			Rate = 22,
			Brightness = 1.4,
			Lifetime = NumberRange.new(0.35, 0.8),
			Speed = NumberRange.new(0.05 * s, 0.14 * s),
			Acceleration = Vector3.new(0, 1 * s, 0),
			Size = NumberSequence.new(sz(s, 0.2, 0.4), 0),
			Transparency = NumberSequence.new(0.35, 1),
			Color = ColorSequence.new(Color3.fromRGB(255, 50, 10), Color3.fromRGB(90, 0, 0)),
		})
		emitter(body, { -- embers
			Texture = SPARKLE,
			Rate = 36,
			Brightness = 2.4,
			Lifetime = NumberRange.new(0.9, 1.8),
			Speed = NumberRange.new(0.1 * s, 0.3 * s),
			Acceleration = Vector3.new(0, 1 * s, 0),
			Size = NumberSequence.new(sz(s, 0.06, 0.14), 0),
			Color = ColorSequence.new(Color3.fromRGB(255, 150, 40), Color3.fromRGB(220, 0, 0)),
		})
		emitter(body, { -- souls: pale red wisps that twist upward and vanish
			Texture = SMOKE,
			Rate = 5,
			LightEmission = 0.6,
			Brightness = 1.2,
			Lifetime = NumberRange.new(1.2, 2),
			Speed = NumberRange.new(0.1 * s),
			Acceleration = Vector3.new(0, 0.7 * s, 0),
			RotSpeed = NumberRange.new(-160, 160),
			Size = NumberSequence.new(sz(s, 0.1, 0.2), sz(s, 0.4, 0.8)),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.3, 0.55),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Color = ColorSequence.new(Color3.fromRGB(255, 70, 50), Color3.fromRGB(40, 0, 0)),
		})
		emitter(body, { -- black smoke
			Texture = SMOKE,
			Rate = 4,
			LightEmission = 0,
			Lifetime = NumberRange.new(1, 1.8),
			Speed = NumberRange.new(0.05 * s),
			Acceleration = Vector3.new(0, 0.5 * s, 0),
			Size = NumberSequence.new(sz(s, 0.2, 0.4), sz(s, 0.5, 1)),
			Transparency = NumberSequence.new(0.6, 1),
			Color = ColorSequence.new(Color3.fromRGB(18, 0, 0)),
		})
		light(body, Color3.fromRGB(255, 10, 5), 1.6 * s + 5, 3.5)
		SatanKit.build(model)
		local head = model:FindFirstChild(SatanKit.HEAD)
		if head and head:IsA("BasePart") then -- the demon's burning breath
			emitter(head, {
				Texture = FIRE,
				Rate = 14,
				Brightness = 1.6,
				Lifetime = NumberRange.new(0.3, 0.6),
				Speed = NumberRange.new(0.2 * s, 0.4 * s),
				EmissionDirection = Enum.NormalId.Front,
				SpreadAngle = Vector2.new(25, 25),
				Size = NumberSequence.new(sz(s, 0.06, 0.12), 0),
				Transparency = NumberSequence.new(0.3, 1),
				Color = ColorSequence.new(Color3.fromRGB(255, 140, 30), Color3.fromRGB(160, 0, 0)),
			})
		end
	end
	-- a glowing outline for the top ones (Roblox Highlight; at most 31 are drawn per screen)
	local ELEMENT_OUTLINE: { [string]: Color3 } = {
		void = Color3.fromRGB(130, 70, 255),
		fire = Color3.fromRGB(255, 140, 40),
		water = Color3.fromRGB(110, 200, 255),
		light = Color3.fromRGB(255, 245, 200),
		storm = Color3.fromRGB(170, 190, 255),
	}
	if ELEMENT_OUTLINE[fx] then
		local h = Instance.new("Highlight")
		h.Name = "CamoFx"
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.FillColor = ELEMENT_OUTLINE[fx]
		h.OutlineColor = ELEMENT_OUTLINE[fx]
		h.FillTransparency = 0.9
		h.OutlineTransparency = 0.15
		h.Adornee = model
		h.Parent = model
	end
	if fx == "galaxy" or fx == "hell" or fx == "goat" or fx == "satan" then
		local h = Instance.new("Highlight")
		h.Name = "CamoFx"
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.FillColor = if fx == "hell" or fx == "satan"
			then Color3.fromRGB(255, 20, 10)
			elseif fx == "goat" then Color3.fromRGB(255, 190, 50)
			else Color3.fromRGB(150, 80, 255)
		h.OutlineColor = if fx == "hell" or fx == "satan"
			then Color3.fromRGB(255, 60, 30)
			elseif fx == "goat" then Color3.fromRGB(255, 235, 150)
			else Color3.fromRGB(200, 150, 255)
		h.FillTransparency = 0.88
		h.OutlineTransparency = 0.1
		h.Adornee = model
		h.Parent = model
	end
end

-- D-108: wraps a part in the camo image (a Texture on each of its 6 faces, tiled in studs).
local function wrap(part: BasePart, texture: string, studs: number)
	for _, face in Enum.NormalId:GetEnumItems() do
		local t = Instance.new("Texture")
		t.Name = "CamoTex"
		t.Texture = texture
		t.Face = face
		t.StudsPerTileU = studs
		t.StudsPerTileV = studs
		t.Parent = part
	end
end

function CamoPaint.apply(model: Model, index: number)
	local camo = CamoConfig.CAMOS[index]
	if camo == nil then
		return
	end
	local c1 = rgb(camo.color)
	local c2 = if camo.color2 then rgb(camo.color2) else c1
	local m1 = material(camo.material)
	local m2 = if camo.material2 then material(camo.material2) else m1
	local texture = CamoTextures.get(index)
	local studs = CamoTextures.TILE[index] or CamoTextures.STUDS_PER_TILE
	local list = CamoPaint.parts(model)
	for i, d in list do
		if d:IsA("MeshPart") then
			d.TextureID = ""
			local sa = d:FindFirstChildOfClass("SurfaceAppearance")
			if sa then
				sa:Destroy()
			end
		end
		if texture ~= "" then
			-- D-108: the camo image; the part colour (seen in any gap the projection misses) is the camo's main
			-- colour, the material stays smooth so the image reads clearly; mastery metals keep their shine
			d.Color = c1
			d.Material = if camo.mastery == "silver" or camo.mastery == "gold"
				then Enum.Material.Metal
				else Enum.Material.SmoothPlastic
			d.Reflectance = if camo.mastery then 0.15 else 0
			wrap(d, texture, studs)
		else
			local second = i % 2 == 0
			d.Color = if second then c2 else c1
			d.Material = if second then m2 else m1
			d.Reflectance = camo.reflectance or 0
		end
	end
	model:SetAttribute("Camo", camo.name)
	model:SetAttribute("CamoIndex", index)
	if camo.fx then
		model:SetAttribute("CamoFx", camo.fx)
		addFx(model, list, camo.fx)
		CollectionService:AddTag(model, CamoPaint.FX_TAG)
	end
end

-- The camo a player wears on `weaponId` (from the server-owned Player attribute; 0 = none).
function CamoPaint.camoFor(player: Player, weaponId: string): number
	local raw = player:GetAttribute(CamoConfig.ATTRIBUTE)
	if type(raw) ~= "string" then
		return 0
	end
	local ok, map = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not ok or type(map) ~= "table" then
		return 0
	end
	local v = map[CamoConfig.logic.baseId(weaponId)]
	return if type(v) == "number" then math.floor(v) else 0
end
CamoPaint.tierFor = CamoPaint.camoFor -- D-100 name, kept for the callers

return CamoPaint
