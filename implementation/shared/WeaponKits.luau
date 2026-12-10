--!strict
-- WeaponKits (D-110): the runtime side of AttachmentConfig, used by the server (WeaponService, ThirdPersonGun) and the
-- client (WeaponController, Viewmodel, CAMOS preview).
--   kitOf(player, weaponId)  -> the attachment ids on that gun (from the replicated "Kits" attribute; forged guns use
--                               their plain gun's kit)
--   defFor(player, weaponId) -> the gun's def with the kit applied (cached per gun + kit)
--   addVisuals(model, ids)   -> small original parts on the gun model: sights and scopes, muzzle devices, barrels,
--                               grips, lasers, a working weapon light, the drum. Other slots change numbers only.

local HttpService = game:GetService("HttpService")

local Shared = script.Parent
local Att = require(Shared:WaitForChild("AttachmentConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local AttachmentModels = require(Shared:WaitForChild("AttachmentModels")) -- D-122 real meshes

local C, L = Att.config, Att.logic

local WeaponKits = {}

local function baseId(weaponId: string): string
	local suffix = "_forged"
	if #weaponId > #suffix and string.sub(weaponId, -#suffix) == suffix then
		return string.sub(weaponId, 1, #weaponId - #suffix)
	end
	return weaponId
end
WeaponKits.baseId = baseId

-- Every kit of a player ({ [baseGun] = ids }), decoded from the attribute (empty when missing / bad).
function WeaponKits.allOf(player: Player?): { [string]: { string } }
	local raw = player and player:GetAttribute(C.ATTRIBUTE)
	if type(raw) ~= "string" then
		return {}
	end
	local ok, v = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return if ok and type(v) == "table" then v else {}
end

function WeaponKits.kitOf(player: Player?, weaponId: string): { string }
	local base = baseId(weaponId)
	local def = WeaponConfig.get(base)
	local list = WeaponKits.allOf(player)[base]
	-- the attribute is server-written (already checked for unlocks); this only drops anything malformed
	return L.clean(def, list, math.huge)
end

local cache: { [string]: any } = {}
-- D-122: alt = the switched sight (Ironwork / Flip Glass); the same def when the kit has no sight to switch.
function WeaponKits.defFor(player: Player?, weaponId: string, alt: boolean?): any
	local def = WeaponConfig.get(weaponId)
	if def == nil then
		return nil
	end
	local kit = WeaponKits.kitOf(player, weaponId)
	if #kit == 0 then
		return def
	end
	local useAlt = alt == true and L.withFx(kit, "swap") ~= nil
	local key = weaponId .. "|" .. table.concat(kit, ",") .. (if useAlt then "|alt" else "")
	local hit = cache[key]
	if hit == nil then
		hit = L.apply(def, kit, useAlt)
		cache[key] = hit
	end
	return hit
end

------------------------------------------------------------------------------------------------ visuals
local DARK = Color3.fromRGB(28, 28, 30)
local MID = Color3.fromRGB(52, 52, 56)

local function part(model: Model, handle: BasePart, name: string, size: Vector3, local_: CFrame, color: Color3)
	local p = Instance.new("Part")
	p.Name = "Kit_" .. name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Metal
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = false
	p.CFrame = handle.CFrame * local_
	local w = Instance.new("Weld")
	w.Name = "GunWeld"
	w.Part0 = handle
	w.Part1 = p
	w.C0 = local_
	w.Parent = p
	p.Parent = model
	return p
end

local ALONG_Z = CFrame.Angles(0, math.rad(90), 0) -- a cylinder's axis (X) turned to run along the barrel (Z)

------------------------------------------------------------------------------------------------ D-122 real meshes
local AXES: { [string]: Vector3 } = {
	["+X"] = Vector3.xAxis,
	["-X"] = -Vector3.xAxis,
	["+Y"] = Vector3.yAxis,
	["-Y"] = -Vector3.yAxis,
	["+Z"] = Vector3.zAxis,
	["-Z"] = -Vector3.zAxis,
}
type Anchors = {
	handle: BasePart,
	s: number,
	topY: number,
	aim: Vector3?,
	muzzle: Vector3?, -- where the next muzzle device goes (moves forward as devices are added)
	muzzle0: Vector3?, -- the barrel's own end (lasers, bayonet)
	gripL: Vector3?,
}

-- The asset model in ReplicatedStorage.SoBAttachments, or nil while it loads / when it failed.
local function assetModel(key: string): Model?
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild(AttachmentModels.FOLDER)
	local m = folder and folder:FindFirstChild(key)
	return if m and m:IsA("Model") then m else nil
end

-- Clones a look's pieces onto the gun. Returns the placed box's front Z (handle space) for muzzle devices, or nil when
-- the asset is not there (the caller falls back to the built-in shapes).
local function placeLook(model: Model, look: AttachmentModels.Look, a: Anchors): number?
	local src = assetModel(look.asset)
	if src == nil then
		return nil
	end
	local f = AXES[look.fwd or "-Z"]
	local u = AXES[look.up or "+Y"]
	-- R turns asset space into gun space: the asset's forward -> -Z, its up -> +Y
	local back = -f
	local R = CFrame.fromMatrix(Vector3.zero, u:Cross(back), u, back):Inverse()
	local pivot = src:GetPivot()
	local pieces: { { part: BasePart, cf: CFrame } } = {}
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in src:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "RootPart" and d.Transparency < 1 then
			if look.parts == nil or table.find(look.parts, d.Name) then
				local cf = R * pivot:ToObjectSpace(d.CFrame)
				table.insert(pieces, { part = d, cf = cf })
				local h = d.Size / 2
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							local c = cf * Vector3.new(h.X * sx, h.Y * sy, h.Z * sz)
							lo, hi = lo:Min(c), hi:Max(c)
						end
					end
				end
			end
		end
	end
	if #pieces == 0 or hi.Z - lo.Z <= 0 then
		return nil
	end
	local s = a.s
	local k = look.length * s / (hi.Z - lo.Z)
	lo, hi = lo * k, hi * k
	local mid = (lo + hi) / 2
	-- where the box goes (handle space): an offset added to every piece
	local offset: Vector3
	local slot = "Kit_Mesh"
	if look.mount == "optic" then
		local aim = a.aim or Vector3.new(0, a.topY + 0.1 * s, 0)
		local axisY = lo.Y + (look.axis or 0.6) * (hi.Y - lo.Y)
		offset = Vector3.new(aim.X - mid.X, aim.Y - axisY, aim.Z - 0.12 * s - hi.Z)
		slot = "Kit_OpticMesh"
	elseif look.mount == "muzzle" then
		local m = a.muzzle or Vector3.zero
		offset = Vector3.new(m.X - mid.X, m.Y - mid.Y, m.Z + 0.05 * s - hi.Z)
		slot = "Kit_MuzzleMesh"
	elseif look.mount == "under" then
		local g = a.gripL or Vector3.zero
		offset = Vector3.new(g.X - mid.X, g.Y + 0.04 * s - hi.Y, g.Z - mid.Z)
	elseif look.mount == "bayonet" then
		local m = a.muzzle0 or Vector3.zero
		offset = Vector3.new(m.X - mid.X, m.Y - 0.05 * s - hi.Y, m.Z + 0.25 * s - hi.Z)
	else -- side
		local m = a.muzzle0 or Vector3.zero
		local side = look.side or 1
		local halfW = (hi.X - lo.X) / 2
		offset = Vector3.new(m.X + side * (0.06 * s + halfW) - mid.X, m.Y - 0.03 * s - mid.Y, m.Z + 0.32 * s - mid.Z)
	end
	local color = look.color or AttachmentModels.GUNMETAL
	for _, pc in pieces do
		local p = pc.part:Clone()
		for _, c in p:GetChildren() do
			if not (c:IsA("SpecialMesh") or c:IsA("DataModelMesh")) then
				c:Destroy() -- textures / welds / scripts that came with the asset
			end
		end
		p.Name = slot
		p.Size = pc.part.Size * k
		p.Color = Color3.fromRGB(color[1], color[2], color[3])
		p.Material = Enum.Material.Metal
		if p:IsA("MeshPart") then
			p.TextureID = ""
		end
		p.Transparency = 0
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Massless = true
		p.Anchored = false
		local localCF = CFrame.new(pc.cf.Position * k + offset) * pc.cf.Rotation
		p.CFrame = a.handle.CFrame * localCF
		local w = Instance.new("Weld")
		w.Name = "GunWeld"
		w.Part0 = a.handle
		w.Part1 = p
		w.C0 = localCF
		w.Parent = p
		p.Parent = model
	end
	return lo.Z + offset.Z
end

-- Adds the kit's parts to a contract gun model (Handle + Muzzle / AimPoint / GripL attachments). Muzzle devices and the
-- long barrel move the Muzzle attachment to their tip, so the flash comes out of the end.
function WeaponKits.addVisuals(model: Model, ids: { string })
	local handle = model.PrimaryPart
	if handle == nil or #ids == 0 then
		return
	end
	local muzzle = handle:FindFirstChild("Muzzle") :: Attachment?
	local aim = handle:FindFirstChild("AimPoint") :: Attachment?
	local gripL = handle:FindFirstChild("GripL") :: Attachment?
	local _, size = model:GetBoundingBox()
	local s = math.clamp(math.max(size.X, size.Y, size.Z) / 3, 0.45, 1.3) -- scale parts with the gun
	local muzzle0 = if muzzle then muzzle.Position else Vector3.zero -- before any device moves it
	-- the gun's top surface (handle space): sights stand on it and reach up to the aim line (AimPoint sits above it)
	local topY = -math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= handle and d.Transparency < 1 then
			local c = handle.CFrame:ToObjectSpace(d.CFrame)
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						topY = math.max(topY, (c * (d.Size / 2 * Vector3.new(sx, sy, sz))).Y)
					end
				end
			end
		end
	end
	if aim and topY == -math.huge then
		topY = aim.Position.Y - 0.1
	end
	local OVERLAP = 0.12 -- devices slide this far back over the barrel, so they look screwed on
	local has: { [string]: boolean } = {}
	for _, id in ids do
		has[id] = true
	end
	-- D-122: real meshes first; a placed attachment leaves `has` so the built-in shapes below skip it. Muzzle devices
	-- are placed in the muzzle step (after the barrel, so they sit on its tip).
	local anchors: Anchors = {
		handle = handle,
		s = s,
		topY = topY,
		aim = if aim then aim.Position else nil,
		muzzle = if muzzle then muzzle.Position else nil,
		muzzle0 = muzzle0,
		gripL = if gripL then gripL.Position else nil,
	}
	local meshMuzzle: { [string]: { AttachmentModels.Look } } = {}
	for _, id in ids do
		local looks = AttachmentModels.LOOKS[id]
		if looks and has[id] then
			if looks[1].mount == "muzzle" then
				meshMuzzle[id] = looks
			else
				local placed = false
				for _, look in looks do
					if placeLook(model, look, anchors) ~= nil then
						placed = true
					end
				end
				if placed then
					has[id] = nil
				end
				if placed and looks[1].mount == "optic" and aim then
					-- the reticle, on the sight line inside the sight (stays visible when the sight mesh fades on ADS)
					local dot = Instance.new("Part")
					dot.Shape = Enum.PartType.Ball
					dot.Size = Vector3.one * 0.012
					dot.Color = if id == "holo_cross" then Color3.fromRGB(80, 255, 120) else Color3.fromRGB(255, 30, 20)
					dot.Material = Enum.Material.Neon
					dot.CanCollide, dot.CanQuery, dot.CanTouch, dot.Massless = false, false, false, true
					local lc = CFrame.new(aim.Position + Vector3.new(0, 0, -0.35 * s))
					dot.CFrame = handle.CFrame * lc
					local w = Instance.new("Weld")
					w.Part0, w.Part1, w.C0 = handle, dot, lc
					w.Parent = dot
					dot.Name = "Kit_Reticle"
					dot.Parent = model
				end
			end
		end
	end
	local function tube(name: string, at: Vector3, len: number, r: number, color: Color3): BasePart
		local t = part(model, handle, name, Vector3.new(len, r, r), CFrame.new(at) * ALONG_Z, color)
		t.Shape = Enum.PartType.Cylinder
		return t
	end
	-- BARREL first, so a muzzle device sits on its tip (D-121: one look per barrel; the short barrel adds nothing)
	local BARRELS: { [string]: { number } } = { -- length, radius
		long_barrel = { 0.35, 0.07 },
		bull_barrel = { 0.3, 0.1 },
		rifled_barrel = { 0.25, 0.075 },
		fluted_barrel = { 0.22, 0.065 },
		ported_barrel = { 0.22, 0.08 },
		rapid_barrel = { 0.12, 0.075 },
	}
	for id, spec in BARRELS do
		if muzzle and has[id] then
			local m = muzzle.Position
			local len, r = spec[1] * s, spec[2] * s
			tube("Barrel", m + Vector3.new(0, 0, -len / 2 + OVERLAP * s / 2), len + OVERLAP * s, r, MID)
			if id == "fluted_barrel" or id == "ported_barrel" then
				for i = 1, 3 do -- rings / vents along it
					tube("BarrelRing", m + Vector3.new(0, 0, -len * i / 4), 0.02 * s, r * 1.25, DARK)
				end
			end
			muzzle.Position = m + Vector3.new(0, 0, -len)
		end
	end
	-- MUZZLE: length, radius
	local MUZZLES: { [string]: { number } } = {
		hush_can = { 0.55, 0.13 },
		long_can = { 0.8, 0.14 },
		flash_cage = { 0.2, 0.11 },
		iron_brake = { 0.18, 0.13 },
		ash_hood = { 0.16, 0.1 },
		thunder_port = { 0.24, 0.12 },
		choke = { 0.14, 0.1 },
		wide_choke = { 0.12, 0.15 },
	}
	for id, looks in meshMuzzle do
		if muzzle then
			anchors.muzzle = muzzle.Position
			local front = placeLook(model, looks[1], anchors)
			if front then
				muzzle.Position = Vector3.new(muzzle.Position.X, muzzle.Position.Y, front)
				has[id] = nil
			end
		end
	end
	for id, spec in MUZZLES do
		if muzzle and has[id] then
			local m = muzzle.Position
			local len, r = spec[1] * s, spec[2] * s
			tube("Muzzle", m + Vector3.new(0, 0, -len / 2 + OVERLAP * s / 2), len + OVERLAP * s, r, DARK)
			if id == "flash_cage" or id == "ash_hood" then
				for _, side in { -1, 1 } do
					part(
						model,
						handle,
						"CageFin",
						Vector3.new(0.02 * s, r * 1.15, len * 0.7),
						CFrame.new(m + Vector3.new(side * r * 0.35, 0, -len / 2)),
						MID
					)
				end
			elseif id == "iron_brake" or id == "thunder_port" then
				for _, side in { -1, 1 } do -- side ports
					part(
						model,
						handle,
						"BrakePort",
						Vector3.new(0.03 * s, r * 0.5, len * 0.5),
						CFrame.new(m + Vector3.new(side * r * 0.5, 0, -len / 2)),
						Color3.fromRGB(10, 10, 10)
					)
				end
			end
			muzzle.Position = m + Vector3.new(0, 0, -len)
			break
		end
	end
	-- OPTIC: reflex sights (an open frame round the aim line, the view through it stays clear) or scope tubes
	local REFLEX: { [string]: { any } } = { -- width scale, glass colour, dot colour
		pinpoint = { 1.1, Color3.fromRGB(255, 60, 40), Color3.fromRGB(255, 30, 20) },
		ghost_ring = { 0.9, Color3.fromRGB(200, 200, 200), Color3.fromRGB(240, 240, 220) },
		ember_dot = { 1.6, Color3.fromRGB(255, 140, 40), Color3.fromRGB(255, 120, 20) },
		holo_cross = { 1.35, Color3.fromRGB(60, 200, 255), Color3.fromRGB(80, 255, 120) },
		twin_zoom = { 1.1, Color3.fromRGB(255, 60, 40), Color3.fromRGB(255, 30, 20) },
	}
	local SCOPES: { [string]: { number } } = { -- length, radius
		hunter_sight = { 0.42, 0.12 },
		long_glass = { 0.6, 0.13 },
		gallows_glass = { 0.78, 0.15 },
		grave_glass = { 0.98, 0.17 },
	}
	local function reflex(spec: { any }, zOff: number)
		local a0 = aim and aim.Position or Vector3.zero
		local h = math.max((a0.Y - topY) * 2, 0.1 * s)
		local a = Vector3.new(a0.X, topY + h / 2, a0.Z - zOff)
		local w = math.max(0.16 * s, h * spec[1])
		part(
			model,
			handle,
			"SightBase",
			Vector3.new(w, 0.03 * s, 0.2 * s),
			CFrame.new(a + Vector3.new(0, -h / 2 + 0.015 * s, 0)),
			DARK
		)
		for _, side in { -1, 1 } do
			part(
				model,
				handle,
				"SightSide",
				Vector3.new(0.02 * s, h, 0.05 * s),
				CFrame.new(a + Vector3.new(side * w / 2, 0, 0)),
				DARK
			)
		end
		part(
			model,
			handle,
			"SightTop",
			Vector3.new(w, 0.02 * s, 0.05 * s),
			CFrame.new(a + Vector3.new(0, h / 2, 0)),
			DARK
		)
		local glass = part(
			model,
			handle,
			"SightGlass",
			Vector3.new(w * 0.9, h * 0.9, 0.005),
			CFrame.new(a + Vector3.new(0, 0, -0.02)),
			spec[2]
		)
		glass.Material = Enum.Material.Glass
		glass.Transparency = 0.85
		local dot =
			part(model, handle, "SightDot", Vector3.one * 0.012, CFrame.new(a + Vector3.new(0, 0, -0.03)), spec[3])
		dot.Material = Enum.Material.Neon
	end
	local function scope(len: number, r: number, zOff: number)
		local a0 = aim and aim.Position or Vector3.zero
		local a = Vector3.new(a0.X, a0.Y, a0.Z - len / 2 - zOff) -- the tube runs forward from the eye point
		tube("ScopeTube", a, len, r, DARK).Transparency = 0.6 -- you look down it: see-through walls keep the view clear
		for _, z in { -len / 2, len / 2 } do
			local lens = tube("ScopeLens", a + Vector3.new(0, 0, z), 0.01, r * 0.95, Color3.fromRGB(90, 140, 200))
			lens.Material = Enum.Material.Glass
			lens.Transparency = 0.7
			tube("ScopeBell", a + Vector3.new(0, 0, z), 0.04 * s, r * 1.15, MID).Transparency = 0.5
		end
		part(
			model,
			handle,
			"ScopeMount",
			Vector3.new(0.05 * s, math.max(a.Y - r / 2 - topY, 0.02) + 0.02, len * 0.4),
			CFrame.new(Vector3.new(a.X, (a.Y - r / 2 + topY) / 2, a.Z)),
			MID
		)
	end
	if aim then
		for id, spec in REFLEX do
			if has[id] then
				reflex(spec, 0.25 * s)
				if id == "twin_zoom" then
					scope(0.22 * s, 0.09 * s, -0.12 * s) -- the magnifier, behind the dot
				end
			end
		end
		for id, spec in SCOPES do
			if has[id] then
				scope(spec[1] * s, spec[2] * s, 0.05 * s)
			end
		end
	end
	-- UNDERBARREL grips (the left hand holds them): height, depth, tilt
	local GRIPS: { [string]: { number } } = {
		fore_grip = { 0.24, 0.08, 0 },
		snap_grip = { 0.14, 0.08, 0 },
		angled_grip = { 0.16, 0.16, 35 },
		stub_grip = { 0.1, 0.07, 0 },
		hand_stop = { 0.07, 0.05, 0 },
	}
	for id, spec in GRIPS do
		if gripL and has[id] then
			local g = gripL.Position
			part(
				model,
				handle,
				"Grip",
				Vector3.new(0.07 * s, spec[1] * s, spec[2] * s),
				CFrame.new(g + Vector3.new(0, 0.02 * s, 0)) * CFrame.Angles(math.rad(spec[3]), 0, 0),
				DARK
			)
		end
	end
	-- LASER: boxes on the side of the barrel; the Tac Light shines a real light ahead
	if muzzle and (has.laser_dot or has.steady_beam or has.twin_laser or has.tac_light or has.blind_light) then
		local m = muzzle0
		local function box(name: string, offset: Vector3, dims: Vector3, glow: Color3?)
			part(model, handle, name, dims * s, CFrame.new(m + offset * s), DARK)
			if glow then
				local dot = part(
					model,
					handle,
					name .. "Dot",
					Vector3.one * 0.02,
					CFrame.new(m + (offset + Vector3.new(0, 0, -dims.Z / 2 - 0.01)) * s),
					glow
				)
				dot.Material = Enum.Material.Neon
			end
		end
		if has.laser_dot or has.twin_laser then
			box("Laser", Vector3.new(0.07, -0.08, 0.25), Vector3.new(0.05, 0.05, 0.14), Color3.fromRGB(255, 30, 20))
		end
		if has.steady_beam or has.twin_laser then
			box("AimLaser", Vector3.new(-0.08, 0.02, 0.3), Vector3.new(0.045, 0.06, 0.16), Color3.fromRGB(80, 255, 90))
		end
		-- weapon lights: the Tac Light (white, narrow) and the Blind Light dazzler (amber, wide, steady: no strobe)
		for _, spec in
			{
				{
					id = "tac_light",
					color = Color3.fromRGB(255, 245, 225),
					angle = 40,
					len = 0.18,
					r = 0.07,
					bright = 2.5,
				},
				{
					id = "blind_light",
					color = Color3.fromRGB(255, 200, 120),
					angle = 70,
					len = 0.2,
					r = 0.1,
					bright = 4,
				},
			}
		do
			if has[spec.id] then
				local at = m + Vector3.new(0.09, -0.07, 0.22) * s
				tube("TacLight", at, spec.len * s, spec.r * s, DARK)
				tube("TacBezel", at + Vector3.new(0, 0, -spec.len / 2 * s), 0.03 * s, spec.r * 1.15 * s, MID)
				local lens = tube(
					"TacLens",
					at + Vector3.new(0, 0, -(spec.len / 2 + 0.016) * s),
					0.01,
					spec.r * 0.95 * s,
					spec.color
				)
				lens.Material = Enum.Material.Neon
				local light = Instance.new("SpotLight")
				light.Face = Enum.NormalId.Right -- tube() turns the cylinder's +X axis to point down the barrel (-Z)
				light.Angle = spec.angle
				light.Range = 40
				light.Brightness = spec.bright
				light.Color = spec.color
				light.Shadows = true
				light.Parent = lens
			end
		end
	end
	-- UNDERBARREL: the Gravestand bipod, folded legs under the front of the gun
	if has.bipod and muzzle then
		local m = muzzle0
		local at = Vector3.new(m.X, m.Y - 0.1 * s, m.Z + 0.45 * s)
		part(model, handle, "BipodClamp", Vector3.new(0.12, 0.07, 0.1) * s, CFrame.new(at), DARK)
		for _, side in { -1, 1 } do
			local leg =
				tube("BipodLeg", at + Vector3.new(side * 0.045 * s, -0.04 * s, -0.22 * s), 0.42 * s, 0.035 * s, MID)
			leg.Name = "Kit_BipodLeg"
			tube("BipodFoot", at + Vector3.new(side * 0.045 * s, -0.04 * s, -0.44 * s), 0.05 * s, 0.05 * s, DARK)
		end
	end
	-- MAGAZINE: the drum shows as a round drum under the gun, ahead of the grip hand
	if has.drum_mag then
		local g = if gripL then gripL.Position else Vector3.zero
		local drum = part( -- a cylinder's axis is X: across the gun, like a drum
			model,
			handle,
			"Drum",
			Vector3.new(0.12 * s, 0.26 * s, 0.26 * s),
			CFrame.new(g + Vector3.new(0, -0.12 * s, 0.25 * s)),
			DARK
		)
		drum.Shape = Enum.PartType.Cylinder
	end
	-- D-137 TWIN IRONS: a copy of the whole gun in the left hand (added last, so it copies the other attachments too)
	if has.twin_irons and gripL then
		local shift = CFrame.new(-0.95, 0, 0)
		local source = {}
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d ~= handle and d.Transparency < 1 then
				table.insert(source, d)
			end
		end
		for _, d in source do
			local rel = shift * handle.CFrame:ToObjectSpace(d.CFrame)
			local c = d:Clone()
			c.Name = "Kit_Twin"
			for _, x in c:GetDescendants() do
				if x:IsA("JointInstance") or x:IsA("WeldConstraint") then
					x:Destroy()
				end
			end
			c.CFrame = handle.CFrame * rel
			local w = Instance.new("Weld")
			w.Name = "GunWeld"
			w.Part0 = handle
			w.Part1 = c
			w.C0 = rel
			w.Parent = c
			c.Parent = model
		end
		local gripR = handle:FindFirstChild("GripR")
		if gripR and gripR:IsA("Attachment") then
			gripL.Position = gripR.Position + shift.Position
		end
	end
end

return WeaponKits
