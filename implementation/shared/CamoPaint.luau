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
		if d:IsA("BasePart") and d.Material ~= Enum.Material.Neon and d.Transparency < 0.95 and not SKIP[d.Name] then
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
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function light(parent: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Name = "CamoFx"
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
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
		emitter(body, {
			Texture = SPARKLE,
			Rate = 5,
			Lifetime = NumberRange.new(0.3, 0.7),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.5, 0.07 * s),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Color = ColorSequence.new(if gold then Color3.fromRGB(255, 220, 120) else Color3.fromRGB(235, 245, 255)),
		})
	elseif fx == "galaxy" then
		emitter(body, { -- stars
			Texture = SPARKLE,
			Rate = 14,
			Lifetime = NumberRange.new(0.8, 1.8),
			Speed = NumberRange.new(0.02 * s, 0.08 * s),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.3, 0.035 * s),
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
			Rate = 3,
			Lifetime = NumberRange.new(1.2, 2),
			Speed = NumberRange.new(0.02 * s),
			RotSpeed = NumberRange.new(-20, 20),
			Size = NumberSequence.new(0.12 * s, 0.25 * s),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.4, 0.75),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Color = ColorSequence.new(Color3.fromRGB(120, 60, 255), Color3.fromRGB(255, 70, 200)),
		})
		light(body, Color3.fromRGB(140, 90, 255), 0.9 * s + 2, 1)
	elseif fx == "hell" then
		emitter(body, { -- rising embers
			Texture = SPARKLE,
			Rate = 16,
			Lifetime = NumberRange.new(0.8, 1.6),
			Speed = NumberRange.new(0.05 * s, 0.15 * s),
			Acceleration = Vector3.new(0, 0.6 * s, 0),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.04 * s),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Color = ColorSequence.new(Color3.fromRGB(255, 60, 20), Color3.fromRGB(160, 0, 0)),
		})
		emitter(body, { -- hell scorch haze
			Texture = FIRE,
			Rate = 6,
			Lifetime = NumberRange.new(0.4, 0.8),
			Speed = NumberRange.new(0.05 * s),
			Acceleration = Vector3.new(0, 0.4 * s, 0),
			Size = NumberSequence.new(0.1 * s, 0.02 * s),
			Transparency = NumberSequence.new(0.6, 1),
			Color = ColorSequence.new(Color3.fromRGB(255, 30, 10), Color3.fromRGB(90, 0, 0)),
		})
		light(body, Color3.fromRGB(255, 30, 20), 0.9 * s + 2, 1.6)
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
	local list = CamoPaint.parts(model)
	for i, d in list do
		local second = i % 2 == 0
		d.Color = if second then c2 else c1
		d.Material = if second then m2 else m1
		d.Reflectance = camo.reflectance or 0
		if d:IsA("MeshPart") then
			d.TextureID = ""
			local sa = d:FindFirstChildOfClass("SurfaceAppearance")
			if sa then
				sa:Destroy()
			end
		end
	end
	model:SetAttribute("Camo", camo.name)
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
