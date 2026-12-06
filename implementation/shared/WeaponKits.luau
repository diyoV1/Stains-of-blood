--!strict
-- WeaponKits (D-110): the runtime side of AttachmentConfig, used by the server (WeaponService, ThirdPersonGun) and the
-- client (WeaponController, Viewmodel, CAMOS preview).
--   kitOf(player, weaponId)  -> the attachment ids on that gun (from the replicated "Kits" attribute; forged guns use
--                               their plain gun's kit)
--   defFor(player, weaponId) -> the gun's def with the kit applied (cached per gun + kit)
--   addVisuals(model, ids)   -> small original parts on the gun model: sights, muzzle devices, barrel extension, grip,
--                               laser. Magazine / stock attachments change numbers only.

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
	-- barrel extension first, so a muzzle device sits on its tip
	if muzzle and has.long_barrel then
		local m = muzzle.Position
		local len = 0.35 * s
		part(
			model,
			handle,
			"Barrel",
			Vector3.new(len + OVERLAP * s, 0.07 * s, 0.07 * s),
			CFrame.new(m + Vector3.new(0, 0, -len / 2 + OVERLAP * s / 2)) * ALONG_Z,
			MID
		).Shape =
			Enum.PartType.Cylinder
		muzzle.Position = m + Vector3.new(0, 0, -len)
	end
	if muzzle and (has.hush_can or has.flash_cage or has.choke) then
		local m = muzzle.Position
		local len = (if has.hush_can then 0.55 elseif has.flash_cage then 0.2 else 0.14) * s
		local r = (if has.hush_can then 0.13 elseif has.flash_cage then 0.11 else 0.1) * s
		part(
			model,
			handle,
			"Muzzle",
			Vector3.new(len + OVERLAP * s, r, r),
			CFrame.new(m + Vector3.new(0, 0, -len / 2 + OVERLAP * s / 2)) * ALONG_Z,
			DARK
		).Shape =
			Enum.PartType.Cylinder
		if has.flash_cage then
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
		end
		muzzle.Position = m + Vector3.new(0, 0, -len)
	end
	if aim and has.pinpoint then
		-- an open frame round the aim line, so the view through it stays clear; a red dot glass
		-- the frame's middle on the aim line, its foot on the gun; a little ahead of the eye point
		local a0 = aim.Position
		local h = math.max((a0.Y - topY) * 2, 0.1 * s)
		local a = Vector3.new(a0.X, topY + h / 2, a0.Z - 0.25 * s)
		local w = math.max(0.16 * s, h * 1.1) -- wider than tall, like a reflex sight
		part(
			model,
			handle,
			"SightBase",
			Vector3.new(w, 0.03 * s, 0.2 * s),
			CFrame.new(a + Vector3.new(0, -h / 2 + 0.015 * s, 0)),
			DARK
		)
		part(
			model,
			handle,
			"SightL",
			Vector3.new(0.02 * s, h, 0.05 * s),
			CFrame.new(a + Vector3.new(-w / 2, 0, 0)),
			DARK
		)
		part(
			model,
			handle,
			"SightR",
			Vector3.new(0.02 * s, h, 0.05 * s),
			CFrame.new(a + Vector3.new(w / 2, 0, 0)),
			DARK
		)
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
			Color3.fromRGB(255, 60, 40)
		)
		glass.Material = Enum.Material.Glass
		glass.Transparency = 0.85
		local dot = part(
			model,
			handle,
			"SightDot",
			Vector3.one * 0.012,
			CFrame.new(a + Vector3.new(0, 0, -0.03)),
			Color3.fromRGB(255, 30, 20)
		)
		dot.Material = Enum.Material.Neon
	elseif aim and has.long_glass then
		-- a scope tube round the aim line (you look down it when aiming) with tinted lenses
		local a0 = aim.Position
		local len, r = 0.6 * s, 0.13 * s
		local a = Vector3.new(a0.X, a0.Y, a0.Z - len / 2 - 0.05 * s) -- the tube runs forward from the eye point
		local tube = part(model, handle, "ScopeTube", Vector3.new(len, r, r), CFrame.new(a) * ALONG_Z, DARK)
		tube.Shape = Enum.PartType.Cylinder
		tube.Transparency = 0.6 -- you look down the tube when aiming: see-through walls keep the view clear
		for _, z in { -len / 2, len / 2 } do
			local lens = part(
				model,
				handle,
				"ScopeLens",
				Vector3.new(0.01, r * 0.95, r * 0.95),
				CFrame.new(a + Vector3.new(0, 0, z)) * ALONG_Z,
				Color3.fromRGB(90, 140, 200)
			)
			lens.Shape = Enum.PartType.Cylinder
			lens.Material = Enum.Material.Glass
			lens.Transparency = 0.7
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
	if gripL and (has.fore_grip or has.snap_grip) then
		local g = gripL.Position
		part(
			model,
			handle,
			"Grip",
			Vector3.new(0.07 * s, (if has.snap_grip then 0.14 else 0.24) * s, 0.08 * s), -- Snap Grip: a stubby one
			CFrame.new(g + Vector3.new(0, 0.02 * s, 0)), -- the left hand holds it
			DARK
		)
	end
	if muzzle and has.laser_dot then
		local m = muzzle0
		part(
			model,
			handle,
			"Laser",
			Vector3.new(0.05 * s, 0.05 * s, 0.14 * s),
			CFrame.new(m + Vector3.new(0.07 * s, -0.08 * s, 0.25 * s)),
			DARK
		)
		local dot = part(
			model,
			handle,
			"LaserDot",
			Vector3.one * 0.02,
			CFrame.new(m + Vector3.new(0.07 * s, -0.08 * s, 0.17 * s)),
			Color3.fromRGB(255, 30, 20)
		)
		dot.Material = Enum.Material.Neon
	end
end

return WeaponKits
