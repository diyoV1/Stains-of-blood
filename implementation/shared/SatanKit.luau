--!strict
-- SatanKit (D-140, owner: "make it the best skin in the game, call it Satan's Blood ... the nastiest model on Sketchfab
-- about devils ... demon particles, bloody scope and hell attachments"). Bolts the hell kit onto a gun that wears the
-- Satan's Blood camo (CamoPaint calls build() after painting), in first and third person:
--   * the demon head on the left of the receiver, snarling back at whoever holds the gun;
--   * a horned skull biting the muzzle (the barrel comes out of its mouth);
--   * the blood scope: a thorned red ring with a watching eye on top (skipped when the gun has its own optic);
--   * a hooked claw blade and a row of fangs under the barrel.
-- The meshes are the Sketchfab kit CamoService loads into ReplicatedStorage.CamoElementModels.satan (CC BY, see
-- content/asset-register.md); until it has loaded the kit is only the built-in parts. Every part is welded to the handle
-- ("GunWeld", like an attachment), never collides and never answers raycasts. Parts named SatanGlow pulse (CamoFx).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SatanKit = {}

SatanKit.PREFIX = "Satan" -- every part's name starts with this; CamoPaint / CamoFx leave them alone
SatanKit.GLOW = "SatanGlow"
SatanKit.EYE = "SatanEye"
SatanKit.HEAD = "SatanHead"

local TEXTURES: { [string]: string } = {
	devil_head = "rbxassetid://127746461768477",
	devil_teeth = "rbxassetid://78038396629961",
	horn_skull = "rbxassetid://127825308115608",
	blood_eye = "rbxassetid://77349181846738",
}
local BLOOD = Color3.fromRGB(120, 0, 4)
local DARK = Color3.fromRGB(24, 6, 6)
local BONE = Color3.fromRGB(196, 178, 140)
local HOT = Color3.fromRGB(255, 30, 10)

function SatanKit.owns(name: string): boolean
	return string.sub(name, 1, #SatanKit.PREFIX) == SatanKit.PREFIX
end

-- A clone of one kit mesh (nil until the kit has loaded).
function SatanKit.mesh(key: string): MeshPart?
	local models = ReplicatedStorage:FindFirstChild("CamoElementModels")
	local kit = models and models:FindFirstChild("satan")
	local src = kit and kit:FindFirstChild(key)
	if src == nil or not src:IsA("MeshPart") then
		return nil
	end
	local m = src:Clone()
	m:ClearAllChildren()
	m.TextureID = TEXTURES[key] or ""
	m.Color = Color3.new(1, 1, 1)
	m.Material = Enum.Material.SmoothPlastic
	m.Reflectance = 0
	m.Transparency = 0
	return m
end

local function bolt(model: Model, handle: BasePart, p: BasePart, at: CFrame)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Anchored = handle.Anchored
	p.CFrame = handle.CFrame * at
	local w = Instance.new("Weld")
	w.Name = "GunWeld"
	w.Part0 = handle
	w.Part1 = p
	w.C0 = at
	w.Parent = p
	p.Parent = model
end

local function block(name: string, size: Vector3, color: Color3, mat: Enum.Material, wedge: boolean?): BasePart
	local p: BasePart = if wedge then Instance.new("WedgePart") else Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

function SatanKit.build(model: Model)
	local handle = model.PrimaryPart
	if handle == nil then
		return
	end
	local muzzleAt = handle:FindFirstChild("Muzzle")
	local aimAt = handle:FindFirstChild("AimPoint")
	-- the gun's box in handle space
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 and d.Name ~= "MuzzleFlash" then
			local c = handle.CFrame:ToObjectSpace(d.CFrame)
			for _, sx in { -0.5, 0.5 } do
				for _, sy in { -0.5, 0.5 } do
					for _, sz in { -0.5, 0.5 } do
						local v = c * (d.Size * Vector3.new(sx, sy, sz))
						lo, hi = lo:Min(v), hi:Max(v)
					end
				end
			end
		end
	end
	if lo.X > hi.X then
		return
	end
	local s = math.clamp((hi.Z - lo.Z) / 3, 0.35, 1.3) -- sizes follow the gun's length
	local muzzle = if muzzleAt and muzzleAt:IsA("Attachment")
		then muzzleAt.Position
		else Vector3.new(0, (lo.Y + hi.Y) / 2, lo.Z)
	local aim = if aimAt and aimAt:IsA("Attachment") then aimAt.Position else Vector3.new(0, hi.Y + 0.05 * s, 0)

	-- 1. the demon head: left of the receiver, turned back toward the holder
	local head = SatanKit.mesh("devil_head")
	if head then
		local k = 0.74 * s / head.Size.Y
		local y = math.min(muzzle.Y, aim.Y - 0.42 * s)
		local at = CFrame.new(lo.X * 0.75, y, muzzle.Z + (aim.Z - muzzle.Z) * 0.7)
			* CFrame.Angles(0, math.rad(125), 0)
			* CFrame.Angles(math.rad(6), 0, 0)
		local base = head.CFrame
		for _, key in { "devil_head", "devil_teeth", "devil_eyes" } do
			local m = if key == "devil_head" then head else SatanKit.mesh(key)
			if m then
				local rel = base:ToObjectSpace(m.CFrame)
				m.Size *= k
				m.Name = if key == "devil_eyes"
					then SatanKit.GLOW
					elseif key == "devil_head" then SatanKit.HEAD
					else "SatanTeeth"
				if key == "devil_eyes" then
					m.Material = Enum.Material.Neon
					m.Color = HOT
				end
				bolt(model, handle, m, at * (CFrame.new(rel.Position * k) * rel.Rotation))
			end
		end
	end

	-- 2. the horned skull on the muzzle: below the sight line
	local skull = SatanKit.mesh("horn_skull")
	if skull then
		local k = 0.5 * s / skull.Size.X
		skull.Size *= k
		skull.Name = "SatanSkull"
		local top = skull.Size.Y / 2
		local y = math.min(muzzle.Y + 0.05 * s, aim.Y - top - 0.06 * s)
		bolt(model, handle, skull, CFrame.new(muzzle.X, y, muzzle.Z + 0.16 * s))
	end

	-- 3. the blood scope
	if model:FindFirstChild("Kit_OpticMesh") == nil then
		local r = 0.13 * s
		local z = aim.Z - 0.3 * s
		local segs = 14
		for i = 0, segs - 1 do
			local a = i / segs * (2 * math.pi)
			local seg = block(
				"SatanRing",
				Vector3.new((2 * math.pi) * r / segs * 1.15, 0.035 * s, 0.06 * s),
				if i % 2 == 0 then BLOOD else DARK,
				Enum.Material.SmoothPlastic
			)
			seg.Reflectance = 0.15
			local cf = CFrame.new(aim.X, aim.Y, z) * CFrame.Angles(0, 0, a) * CFrame.new(0, r, 0)
			bolt(model, handle, seg, cf)
			if i % 2 == 1 and math.cos(a) > -0.4 then -- thorns, not under the ring
				local thorn = block(
					"SatanThorn",
					Vector3.new(0.03 * s, 0.1 * s, 0.05 * s),
					BONE,
					Enum.Material.SmoothPlastic,
					true
				)
				bolt(model, handle, thorn, cf * CFrame.new(0, 0.055 * s, 0))
			end
		end
		local dot = block(SatanKit.GLOW, Vector3.one * 0.012 * s, HOT, Enum.Material.Neon)
		bolt(model, handle, dot, CFrame.new(aim.X, aim.Y, z))
		-- the foot it stands on
		local foot = math.max(aim.Y - r - hi.Y * 0.5, 0.06 * s)
		bolt(
			model,
			handle,
			block("SatanFoot", Vector3.new(0.06 * s, foot, 0.07 * s), DARK, Enum.Material.Metal),
			CFrame.new(aim.X, aim.Y - r - foot / 2, z)
		)
		-- blood running off the ring
		for i, dx in { -0.07, 0.02, 0.09 } do
			local drip = block(
				"SatanDrip",
				Vector3.new(0.016 * s, (0.06 + 0.04 * (i % 3)) * s, 0.016 * s),
				BLOOD,
				Enum.Material.Glass
			)
			bolt(model, handle, drip, CFrame.new(aim.X + dx * s, aim.Y - r - drip.Size.Y / 2, z + 0.03 * s))
		end
		local eye = SatanKit.mesh("blood_eye")
		if eye then
			local ball =
				block(SatanKit.EYE .. "Ball", Vector3.one * 0.13 * s, Color3.fromRGB(30, 0, 0), Enum.Material.Glass);
			(ball :: Part).Shape = Enum.PartType.Ball
			local at = CFrame.new(aim.X, aim.Y + r + 0.07 * s, z)
			bolt(model, handle, ball, at)
			eye.Size *= 0.12 * s / math.max(eye.Size.X, eye.Size.Y)
			eye.Name = SatanKit.EYE
			bolt(model, handle, eye, at * CFrame.new(0, 0, 0.055 * s) * CFrame.Angles(0, math.pi, 0))
		end
	end

	-- 4. the claw and the fangs under the barrel
	local under = CFrame.new(muzzle.X, muzzle.Y - 0.1 * s, muzzle.Z + 0.3 * s)
	local bend = 0
	for i = 1, 4 do
		local long = (0.24 - 0.03 * i) * s
		local claw = block(
			if i == 4 then SatanKit.GLOW else "SatanClaw",
			Vector3.new(0.035 * s, (0.12 - 0.022 * i) * s, long),
			if i == 4 then HOT else DARK,
			if i == 4 then Enum.Material.Neon else Enum.Material.Metal,
			i == 4
		)
		bolt(
			model,
			handle,
			claw,
			under * CFrame.new(0, -0.02 * s, -long / 2) * CFrame.Angles(0, if i == 4 then math.pi else 0, 0)
		)
		bend = 14
		under = under * CFrame.new(0, 0, -long * 0.92) * CFrame.Angles(math.rad(bend), 0, 0)
	end
	for i = 0, 5 do
		for _, side in { -1, 1 } do
			local fang = block(
				"SatanFang",
				Vector3.new(0.025 * s, (0.1 + 0.03 * (i % 2)) * s, 0.06 * s),
				BONE,
				Enum.Material.SmoothPlastic,
				true
			)
			bolt(
				model,
				handle,
				fang,
				CFrame.new(muzzle.X + side * 0.045 * s, muzzle.Y - 0.09 * s, muzzle.Z + (0.36 + 0.09 * i) * s)
					* CFrame.Angles(math.rad(180), 0, math.rad(side * 14))
			)
		end
	end
end

return SatanKit
