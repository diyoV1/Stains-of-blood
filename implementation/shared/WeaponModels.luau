--!strict
-- WeaponModels: builds the in-house gun models from primitive Parts (D-016: all art in-house, no assets; architecture/weapons.md
-- section 6 "Gun model" code fallback). Original design, a few parts, Metal / SmoothPlastic. Used by the server (third-person copy
-- welded to the arm) and by the client (viewmodel clone).
-- Model contract: Handle (PrimaryPart, the receiver, at the model origin, barrel toward -Z, up = +Y), Magazine and Bolt (movable
-- parts), attachments on Handle: Muzzle, Ejection, AimPoint, GripR, GripL. Every other part is welded to Handle.
-- All parts: CanCollide / CanQuery / CanTouch false, Massless.

local WeaponModels = {}

WeaponModels.TEST_RIFLE_NAME = "TestRifle"
WeaponModels.TEST_PISTOL_NAME = "TestPistol"

-- Overall size factor (studs): the unscaled design is about 4 studs long; 0.75 fits an R6 arm and a first-person view.
local SCALE = 0.75

local METAL_DARK = Color3.fromRGB(45, 45, 50)
local METAL_MID = Color3.fromRGB(70, 72, 78)
local POLYMER = Color3.fromRGB(62, 54, 48)
local POLYMER_DARK = Color3.fromRGB(38, 36, 36)

local function addPart(
	model: Model,
	name: string,
	size: Vector3,
	pos: Vector3,
	color: Color3,
	material: Enum.Material,
	rotation: CFrame?,
	cylinder: boolean?
): Part
	local part = Instance.new("Part")
	part.Name = name
	if cylinder then
		part.Shape = Enum.PartType.Cylinder
	end
	part.Size = size * SCALE
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Anchored = false
	part.CFrame = CFrame.new(pos * SCALE) * (rotation or CFrame.identity)
	part.Parent = model
	return part
end

local function addAttachment(handle: BasePart, name: string, pos: Vector3): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.Position = pos * SCALE
	attachment.Parent = handle
	return attachment
end

-- Builds the test rifle. The model is not parented. Unanchored and welded (third-person use); the client viewmodel anchors it.
function WeaponModels.buildTestRifle(): Model
	local model = Instance.new("Model")
	model.Name = WeaponModels.TEST_RIFLE_NAME

	local handle = addPart(model, "Handle", Vector3.new(0.35, 0.45, 1.6), Vector3.zero, METAL_DARK, Enum.Material.Metal)
	model.PrimaryPart = handle

	local along = CFrame.Angles(0, math.rad(90), 0) -- turns a cylinder's X axis into the Z axis
	addPart(
		model,
		"Handguard",
		Vector3.new(0.32, 0.3, 1.0),
		Vector3.new(0, 0.03, -1.3),
		POLYMER,
		Enum.Material.SmoothPlastic
	)
	addPart(
		model,
		"Barrel",
		Vector3.new(1.6, 0.13, 0.13),
		Vector3.new(0, 0.06, -1.6),
		METAL_MID,
		Enum.Material.Metal,
		along,
		true
	)
	addPart(
		model,
		"MuzzleBrake",
		Vector3.new(0.25, 0.2, 0.2),
		Vector3.new(0, 0.06, -2.4),
		METAL_DARK,
		Enum.Material.Metal,
		along,
		true
	)
	addPart(
		model,
		"Stock",
		Vector3.new(0.28, 0.42, 0.9),
		Vector3.new(0, -0.04, 1.25),
		POLYMER,
		Enum.Material.SmoothPlastic
	)
	addPart(
		model,
		"Grip",
		Vector3.new(0.22, 0.55, 0.25),
		Vector3.new(0, -0.45, 0.4),
		POLYMER_DARK,
		Enum.Material.SmoothPlastic,
		CFrame.Angles(math.rad(-15), 0, 0)
	)
	addPart(
		model,
		"Magazine",
		Vector3.new(0.2, 0.7, 0.3),
		Vector3.new(0, -0.55, -0.25),
		METAL_MID,
		Enum.Material.Metal,
		CFrame.Angles(math.rad(8), 0, 0)
	)
	addPart(model, "Bolt", Vector3.new(0.1, 0.1, 0.28), Vector3.new(0.2, 0.12, -0.1), METAL_MID, Enum.Material.Metal)
	addPart(model, "SightRear", Vector3.new(0.12, 0.16, 0.14), Vector3.new(0, 0.3, 0.5), METAL_MID, Enum.Material.Metal)
	addPart(
		model,
		"SightFront",
		Vector3.new(0.06, 0.24, 0.06),
		Vector3.new(0, 0.26, -2.0),
		METAL_MID,
		Enum.Material.Metal
	)

	addAttachment(handle, "Muzzle", Vector3.new(0, 0.06, -2.55))
	addAttachment(handle, "Ejection", Vector3.new(0.18, 0.12, 0))
	addAttachment(handle, "AimPoint", Vector3.new(0, 0.4, 0.5))
	addAttachment(handle, "GripR", Vector3.new(0, -0.62, 0.4))
	addAttachment(handle, "GripL", Vector3.new(0, -0.15, -1.3))

	return WeaponModels._weld(model, handle)
end

-- Classic Weld with an explicit offset (deterministic, unlike a WeldConstraint made before the model is parented).
function WeaponModels._weld(model: Model, handle: BasePart): Model
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child ~= handle then
			local weld = Instance.new("Weld")
			weld.Name = "GunWeld"
			weld.Part0 = handle
			weld.Part1 = child
			weld.C0 = handle.CFrame:ToObjectSpace(child.CFrame)
			weld.Parent = child
		end
	end
	return model
end

-- Builds the test pistol (D-019): same contract as the rifle. "Bolt" is the slide (moves back on an empty reload), "Magazine"
-- sits in the grip. Original blocky design, in-house (D-016).
function WeaponModels.buildTestPistol(): Model
	local model = Instance.new("Model")
	model.Name = WeaponModels.TEST_PISTOL_NAME

	local handle = addPart(model, "Handle", Vector3.new(0.3, 0.3, 1.0), Vector3.zero, METAL_DARK, Enum.Material.Metal)
	model.PrimaryPart = handle
	local along = CFrame.Angles(0, math.rad(90), 0)
	addPart(
		model,
		"Barrel",
		Vector3.new(0.5, 0.12, 0.12),
		Vector3.new(0, 0.02, -0.55),
		METAL_MID,
		Enum.Material.Metal,
		along,
		true
	)
	addPart(model, "Bolt", Vector3.new(0.32, 0.18, 1.05), Vector3.new(0, 0.23, -0.05), METAL_MID, Enum.Material.Metal)
	addPart(
		model,
		"Grip",
		Vector3.new(0.26, 0.7, 0.34),
		Vector3.new(0, -0.45, 0.32),
		POLYMER_DARK,
		Enum.Material.SmoothPlastic,
		CFrame.Angles(math.rad(-12), 0, 0)
	)
	addPart(
		model,
		"Magazine",
		Vector3.new(0.18, 0.6, 0.26),
		Vector3.new(0, -0.5, 0.33),
		METAL_MID,
		Enum.Material.Metal,
		CFrame.Angles(math.rad(-12), 0, 0)
	)
	addPart(
		model,
		"TriggerGuard",
		Vector3.new(0.08, 0.06, 0.4),
		Vector3.new(0, -0.27, -0.05),
		POLYMER,
		Enum.Material.SmoothPlastic
	)
	addPart(
		model,
		"SightRear",
		Vector3.new(0.2, 0.08, 0.06),
		Vector3.new(0, 0.36, 0.42),
		METAL_DARK,
		Enum.Material.Metal
	)
	addPart(
		model,
		"SightFront",
		Vector3.new(0.05, 0.08, 0.05),
		Vector3.new(0, 0.36, -0.5),
		METAL_DARK,
		Enum.Material.Metal
	)

	addAttachment(handle, "Muzzle", Vector3.new(0, 0.05, -0.85))
	addAttachment(handle, "Ejection", Vector3.new(0.17, 0.25, -0.05))
	addAttachment(handle, "AimPoint", Vector3.new(0, 0.42, 0.42))
	addAttachment(handle, "GripR", Vector3.new(0, -0.6, 0.38))
	addAttachment(handle, "GripL", Vector3.new(-0.12, -0.55, 0.25))
	return WeaponModels._weld(model, handle)
end

-- D-025: the real guns are re-proportioned, re-coloured copies of the two blocky test models (in-house, D-016).
-- Polymer (SmoothPlastic) parts take the accent colour so each gun reads differently on the wall and in hand.
-- Run item 4: `extras` adds class-specific silhouette parts (pump, box magazine, barrel cluster) welded to the Handle with
-- plain Welds (the viewmodel strips Welds and positions everything by CFrame), and every gun gets an optional maker logo
-- decal on the receiver (WeaponConfig.MAKERS[...].LOGO, empty = none; passed in by the caller-free table below).
type Extra =
	{ name: string, size: Vector3, offset: Vector3, color: Color3, material: Enum.Material, cylinder: boolean? }

local ALONG = CFrame.Angles(0, math.rad(90), 0) -- cylinder X axis -> Z axis

local function addExtras(model: Model, extras: { Extra })
	local handle = model.PrimaryPart :: BasePart
	for _, e in extras do
		local part = addPart(model, e.name, e.size, Vector3.zero, e.color, e.material, nil, e.cylinder)
		part.CFrame = handle.CFrame * CFrame.new(e.offset * SCALE) * (if e.cylinder then ALONG else CFrame.identity)
		local weld = Instance.new("Weld")
		weld.Part0 = handle
		weld.Part1 = part
		weld.C0 = handle.CFrame:ToObjectSpace(part.CFrame)
		weld.Parent = part
	end
end

local function variantOf(
	base: () -> Model,
	name: string,
	scale: number,
	accent: Color3,
	extras: { Extra }?
): () -> Model
	return function(): Model
		local model = base()
		model.Name = name
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Material == Enum.Material.SmoothPlastic then
				d.Color = accent
			end
		end
		if extras then
			addExtras(model, extras)
		end
		if scale ~= 1 then
			model:ScaleTo(scale)
		end
		return model
	end
end

local SHOTGUN_EXTRAS: { Extra } = {
	{
		name = "Pump",
		size = Vector3.new(0.38, 0.3, 0.9),
		offset = Vector3.new(0, -0.22, -1.25),
		color = POLYMER_DARK,
		material = Enum.Material.SmoothPlastic,
	},
	{
		name = "Tube",
		size = Vector3.new(1.6, 0.16, 0.16),
		offset = Vector3.new(0, -0.12, -1.9),
		color = METAL_MID,
		material = Enum.Material.Metal,
		cylinder = true,
	},
}
local LMG_EXTRAS: { Extra } = {
	{
		name = "BoxMag",
		size = Vector3.new(0.55, 0.6, 0.6),
		offset = Vector3.new(-0.15, -0.55, 0.1),
		color = Color3.fromRGB(64, 70, 52),
		material = Enum.Material.Metal,
	},
	{
		name = "Bipod",
		size = Vector3.new(0.5, 0.08, 0.08),
		offset = Vector3.new(0, -0.25, -2.0),
		color = METAL_DARK,
		material = Enum.Material.Metal,
	},
	{
		name = "HeatShield",
		size = Vector3.new(0.3, 0.08, 1.0),
		offset = Vector3.new(0, 0.22, -1.5),
		color = METAL_MID,
		material = Enum.Material.DiamondPlate,
	},
}
local ROTARY_EXTRAS: { Extra } = {}
for i = 0, 5 do
	local a = i / 6 * math.pi * 2
	table.insert(ROTARY_EXTRAS, {
		name = "Barrel" .. i,
		size = Vector3.new(2.0, 0.09, 0.09),
		offset = Vector3.new(math.cos(a) * 0.14, math.sin(a) * 0.14, -1.9),
		color = METAL_DARK,
		material = Enum.Material.Metal,
		cylinder = true,
	})
end
table.insert(ROTARY_EXTRAS, {
	name = "Motor",
	size = Vector3.new(0.5, 0.5, 0.6),
	offset = Vector3.new(0, -0.05, 0.4),
	color = Color3.fromRGB(120, 34, 26),
	material = Enum.Material.Metal,
})
table.insert(ROTARY_EXTRAS, {
	name = "AmmoDrum",
	size = Vector3.new(0.6, 0.6, 0.6),
	offset = Vector3.new(-0.45, -0.45, 0.2),
	color = Color3.fromRGB(52, 54, 48),
	material = Enum.Material.Metal,
	cylinder = true,
})

local BUILDERS: { [string]: () -> Model } = {
	test_rifle = WeaponModels.buildTestRifle,
	test_pistol = WeaponModels.buildTestPistol,
	cinder_p9 = variantOf(WeaponModels.buildTestPistol, "CinderP9", 1, Color3.fromRGB(70, 40, 32)),
	harrow_smg = variantOf(WeaponModels.buildTestRifle, "HarrowSMG", 0.8, Color3.fromRGB(45, 52, 40)),
	bastion_ar = variantOf(WeaponModels.buildTestRifle, "BastionAR", 1, Color3.fromRGB(88, 74, 52)),
	gravel_12 = variantOf(WeaponModels.buildTestRifle, "Gravel12", 1.05, Color3.fromRGB(92, 58, 34), SHOTGUN_EXTRAS),
	bulwark_lmg = variantOf(WeaponModels.buildTestRifle, "BulwarkLMG", 1.2, Color3.fromRGB(58, 62, 46), LMG_EXTRAS),
	warden_dmr = variantOf(WeaponModels.buildTestRifle, "WardenDMR", 1.15, Color3.fromRGB(30, 30, 34)),
	thresher_rx = variantOf(WeaponModels.buildTestRifle, "ThresherRX", 1.3, Color3.fromRGB(110, 30, 24), ROTARY_EXTRAS),
}

-- Maker logo (run item 4): a Decal on the receiver's left side when `logoId` is a non-empty asset id.
function WeaponModels.addLogo(model: Model, logoId: string)
	if logoId == "" then
		return
	end
	local handle = model.PrimaryPart
	if handle == nil then
		return
	end
	local decal = Instance.new("Decal")
	decal.Name = "MakerLogo"
	decal.Texture = logoId
	decal.Face = Enum.NormalId.Left
	decal.Parent = handle
end

-- Builds the model for a weapon id (WeaponConfig ids). Unknown ids get the rifle so nothing ever breaks visually.
function WeaponModels.build(weaponId: string): Model
	local builder = BUILDERS[weaponId] or WeaponModels.buildTestRifle
	local model = builder()
	-- maker logo from WeaponConfig (required lazily: WeaponConfig is pure data and never requires this module)
	local ok, WeaponConfig = pcall(require, (script.Parent :: Instance):FindFirstChild("WeaponConfig") :: ModuleScript)
	if ok and WeaponConfig then
		local def = WeaponConfig.get(weaponId)
		local maker = def and WeaponConfig.MAKERS[def.MAKER]
		if maker then
			WeaponModels.addLogo(model, maker.LOGO)
		end
	end
	return model
end

return table.freeze(WeaponModels)
