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
function WeaponKits.defFor(player: Player?, weaponId: string): any
	local def = WeaponConfig.get(weaponId)
	if def == nil then
		return nil
	end
	local kit = WeaponKits.kitOf(player, weaponId)
	if #kit == 0 then
		return def
	end
	local key = weaponId .. "|" .. table.concat(kit, ",")
	local hit = cache[key]
	if hit == nil then
		hit = L.apply(def, kit)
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
	if muzzle and (has.laser_dot or has.steady_beam or has.twin_laser or has.tac_light) then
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
		if has.tac_light then
			local at = m + Vector3.new(0.08, -0.06, 0.22) * s
			tube("TacLight", at, 0.18 * s, 0.07 * s, DARK)
			local lens =
				tube("TacLens", at + Vector3.new(0, 0, -0.09 * s), 0.01, 0.065 * s, Color3.fromRGB(255, 250, 230))
			lens.Material = Enum.Material.Neon
			local light = Instance.new("SpotLight")
			light.Face = Enum.NormalId.Left -- the cylinder's X axis runs along the barrel; -X faces forward
			light.Angle = 40
			light.Range = 40
			light.Brightness = 2.5
			light.Color = Color3.fromRGB(255, 245, 225)
			light.Shadows = true
			light.Parent = lens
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
end

return WeaponKits
