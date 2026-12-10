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

-- D-039 procedural stand-ins for the asset-drop weapons (used until the owner imports the real models, see importedFor).
local function ring(prefix: string, count: number, radius: number, size: Vector3, z: number, color: Color3): { Extra }
	local out: { Extra } = {}
	for i = 0, count - 1 do
		local a = i / count * math.pi * 2 + math.pi / 4
		table.insert(out, {
			name = prefix .. i,
			size = size,
			offset = Vector3.new(math.cos(a) * radius, math.sin(a) * radius, z),
			color = color,
			material = Enum.Material.Metal,
			cylinder = true,
		})
	end
	return out
end
local QUARTET_EXTRAS = ring("Barrel", 4, 0.14, Vector3.new(1.7, 0.14, 0.14), -1.7, METAL_DARK)
local SUPPRESSOR_EXTRAS: { Extra } = {
	{
		name = "Suppressor",
		size = Vector3.new(1.0, 0.24, 0.24),
		offset = Vector3.new(0, 0.06, -2.7),
		color = POLYMER_DARK,
		material = Enum.Material.Metal,
		cylinder = true,
	},
}
local LAUNCHER_EXTRAS: { Extra } = {
	{
		name = "Tube",
		size = Vector3.new(4.2, 0.55, 0.55),
		offset = Vector3.new(0, 0.25, -0.6),
		color = Color3.fromRGB(70, 76, 58),
		material = Enum.Material.Metal,
		cylinder = true,
	},
	{
		name = "Warhead",
		size = Vector3.new(0.7, 0.45, 0.45),
		offset = Vector3.new(0, 0.25, -2.9),
		color = Color3.fromRGB(96, 60, 40),
		material = Enum.Material.Metal,
		cylinder = true,
	},
}
local LANCE_EXTRAS = ring("Coil", 3, 0.2, Vector3.new(1.2, 0.1, 0.1), -1.6, Color3.fromRGB(90, 255, 170))
for _, e in LANCE_EXTRAS do
	e.material = Enum.Material.Neon
end
-- D-045 Arc Caster: three blue coils along the barrel and a glowing cell on top. Original design.
local ARC_EXTRAS = ring("ArcCoil", 3, 0.28, Vector3.new(1.35, 0.14, 0.14), -1.2, Color3.fromRGB(120, 200, 255))
table.insert(ARC_EXTRAS, {
	name = "ArcCell",
	size = Vector3.new(0.35, 0.35, 0.9),
	offset = Vector3.new(0, 0.45, -0.3),
	color = Color3.fromRGB(150, 220, 255),
	material = Enum.Material.Neon,
	cylinder = false,
})
for _, e in ARC_EXTRAS do
	e.material = Enum.Material.Neon
end
-- D-096 Bone Lance: bone rings along the barrel and a pale glowing tip. Original design.
local BONE_EXTRAS = ring("BoneRing", 4, 0.24, Vector3.new(0.5, 0.16, 0.16), -1.1, Color3.fromRGB(226, 214, 186))
table.insert(BONE_EXTRAS, {
	name = "BoneTip",
	size = Vector3.new(0.9, 0.22, 0.22),
	offset = Vector3.new(0, 0.02, -2.3),
	color = Color3.fromRGB(240, 228, 200),
	material = Enum.Material.Neon,
	cylinder = true,
})
-- D-096 Isotope Launcher: the launcher tube plus three glowing green rods on top. Original design.
local ISOTOPE_EXTRAS: { Extra } = table.clone(LAUNCHER_EXTRAS)
for i = 0, 2 do
	table.insert(ISOTOPE_EXTRAS, {
		name = "Rod" .. i,
		size = Vector3.new(0.7, 0.13, 0.13),
		offset = Vector3.new((i - 1) * 0.18, 0.42, -0.2),
		color = Color3.fromRGB(120, 255, 90),
		material = Enum.Material.Neon,
		cylinder = true,
	})
end

-- Katana stand-in: grip, guard and a long thin blade along -Z. Same contract as the guns (Handle = grip; Magazine and Bolt
-- are tiny hidden parts so the reload / bolt animations have something to move; Muzzle = blade tip).
function WeaponModels.buildBlade(): Model
	local model = Instance.new("Model")
	model.Name = "Nightcleaver"
	local handle =
		addPart(model, "Handle", Vector3.new(0.2, 0.22, 1.1), Vector3.zero, POLYMER_DARK, Enum.Material.Fabric)
	model.PrimaryPart = handle
	addPart(model, "Guard", Vector3.new(0.5, 0.45, 0.08), Vector3.new(0, 0, -0.6), METAL_DARK, Enum.Material.Metal)
	local blade = addPart(
		model,
		"Blade",
		Vector3.new(0.05, 0.24, 3.4),
		Vector3.new(0, 0.02, -2.35),
		Color3.fromRGB(196, 200, 206),
		Enum.Material.Metal
	)
	blade.Reflectance = 0.15
	for _, name in { "Magazine", "Bolt" } do
		local hidden =
			addPart(model, name, Vector3.new(0.05, 0.05, 0.05), Vector3.zero, METAL_DARK, Enum.Material.Metal)
		hidden.Transparency = 1
	end
	addAttachment(handle, "Muzzle", Vector3.new(0, 0.02, -4.0))
	addAttachment(handle, "Ejection", Vector3.new(0, 0, 0))
	addAttachment(handle, "AimPoint", Vector3.new(0, 0.6, 0.2))
	addAttachment(handle, "GripR", Vector3.new(0, 0, 0.25))
	addAttachment(handle, "GripL", Vector3.new(0, 0, -0.25))
	return WeaponModels._weld(model, handle)
end

local BUILDERS: { [string]: () -> Model } = {
	test_rifle = WeaponModels.buildTestRifle,
	test_pistol = WeaponModels.buildTestPistol,
	cinder_p9 = variantOf(WeaponModels.buildTestPistol, "CinderP9", 1, Color3.fromRGB(70, 40, 32)),
	ember_38 = variantOf(WeaponModels.buildTestPistol, "Ember38", 1, Color3.fromRGB(60, 58, 56)),
	harrow_smg = variantOf(WeaponModels.buildTestRifle, "HarrowSMG", 0.8, Color3.fromRGB(45, 52, 40)),
	bastion_ar = variantOf(WeaponModels.buildTestRifle, "BastionAR", 1, Color3.fromRGB(88, 74, 52)),
	gravel_12 = variantOf(WeaponModels.buildTestRifle, "Gravel12", 1.05, Color3.fromRGB(92, 58, 34), SHOTGUN_EXTRAS),
	bulwark_lmg = variantOf(WeaponModels.buildTestRifle, "BulwarkLMG", 1.2, Color3.fromRGB(58, 62, 46), LMG_EXTRAS),
	warden_dmr = variantOf(WeaponModels.buildTestRifle, "WardenDMR", 1.15, Color3.fromRGB(30, 30, 34)),
	thresher_rx = variantOf(WeaponModels.buildTestRifle, "ThresherRX", 1.3, Color3.fromRGB(110, 30, 24), ROTARY_EXTRAS),
	wasp_mp = variantOf(WeaponModels.buildTestPistol, "WaspMP", 1.1, Color3.fromRGB(46, 46, 50)),
	ridgeback_ar = variantOf(WeaponModels.buildTestRifle, "RidgebackAR", 1, Color3.fromRGB(112, 64, 36)),
	hushline_pdw = variantOf(
		WeaponModels.buildTestRifle,
		"HushlinePDW",
		0.85,
		Color3.fromRGB(70, 66, 56),
		SUPPRESSOR_EXTRAS
	),
	quartet_sg = variantOf(WeaponModels.buildTestRifle, "Quartet", 1, Color3.fromRGB(78, 44, 30), QUARTET_EXTRAS),
	sunder_rl = variantOf(WeaponModels.buildTestRifle, "SunderRL", 1.1, Color3.fromRGB(70, 76, 58), LAUNCHER_EXTRAS),
	nightcleaver = WeaponModels.buildBlade,
	lumen_lance = variantOf(WeaponModels.buildTestRifle, "LumenLance", 1.1, Color3.fromRGB(40, 48, 46), LANCE_EXTRAS),
	arc_caster = variantOf(WeaponModels.buildTestRifle, "ArcCaster", 1.05, Color3.fromRGB(34, 40, 58), ARC_EXTRAS),
	bone_lance = variantOf(WeaponModels.buildTestRifle, "BoneLance", 1.1, Color3.fromRGB(58, 48, 40), BONE_EXTRAS),
	isotope_launcher = variantOf(
		WeaponModels.buildTestRifle,
		"IsotopeLauncher",
		1.1,
		Color3.fromRGB(46, 58, 44),
		ISOTOPE_EXTRAS
	),
}

-- D-039 imported models. The owner imports a model in Studio (3D Importer), names it after the weapon id and puts it
-- in ReplicatedStorage > Folder "SoBWeapons" (content/weapon-import.md). Two ways in:
--   authored: the model already has a BasePart "Handle" with the Muzzle / AimPoint / GripR / GripL / Ejection
--             attachments (full control; Magazine / Bolt parts optional);
--   auto-fit: anything else. The longest side of the bounding box becomes the barrel (-Z), the second longest is up,
--             the model is scaled to IMPORT_FIT[id].length studs and the attachments are placed from the bounding box.
--             flip = true turns it round if the barrel ends up backwards; roll = degrees if it comes in on its side.
-- [ROBLOX] HYPOTHESIS: auto-fit guesses; check every gun in Studio and set flip / roll / length here.
WeaponModels.IMPORT_FOLDER = "SoBWeapons"
-- Sketchfab models uploaded through Open Cloud (2026-12-04, all moderation "Approved"; sources and CC BY credits in
-- content/asset-register.md). The server's WeaponAssetLoader inserts them into ReplicatedStorage.SoBWeapons at start-up,
-- so nothing has to be imported by hand and Rojo rebuilds keep them. A model the owner put in that folder by hand wins.
WeaponModels.IMPORT_ASSET_IDS = table.freeze({
	ember_38 = 90106725419234, -- "GameReady: Colt Python Revolver" HYQQM CC BY 4.0
	-- 2026-12-06 v2 (owner: grenade had no model, knife was poor): replaced, Sketchfab CC BY 4.0
	frag_grenade = 120604977917931, -- "M69 Frag Grenade" Riley Lewand — thrown frag (Grenade*), not a gun
	slash_knife = 71883857637549, -- "Fighting Ka-Bar knifes" vitvitskyi — melee knife (MeleeController KNIFE_KEEP)
	-- 2026-12-06: guns that only had the block stand-in (Sketchfab CC BY 4.0, uploaded and Approved)
	cinder_p9 = 89351128533526, -- "Pistol 9mm - semi auto" Hitansh 3D
	bulwark_lmg = 107867206076136, -- "Low-Poly M249 SAW" TastyTony
	warden_dmr = 100999702383887, -- "Low-Poly SR-25" TastyTony
	thresher_rx = 70993893147517, -- "Minigun M-134" Nik Vega (also the Grinder power-up)
	wasp_mp = 91228148302588,
	harrow_smg = 86315399478693,
	bastion_ar = 81411866016150,
	gravel_12 = 114674729484657,
	hushline_pdw = 112439411722025,
	quartet_sg = 105662605350448,
	sunder_rl = 76902454889843,
	lumen_lance = 73928306953246,
	nightcleaver = 139300556948299,
	ridgeback_ar = 133757841950955,
	-- 2026-12-06 wonder weapons (owner: "arc caster and bone lance isotope launcher have no model"), CC BY 4.0
	arc_caster = 96088944624429, -- "Electric Rifle" Jerd
	bone_lance = 96226119318317, -- "Bio-Raygun" 3D_Kalakar
	isotope_launcher = 123073741088576, -- "Makeshift Metal Plasma Launcher" ChampComputings
}) :: { [string]: number }
WeaponModels.IMPORT_FIT = {
	harrow_smg = { length = 2.6, flip = false, roll = 0 },
	bastion_ar = { length = 3.1, flip = false, roll = 0 },
	gravel_12 = { length = 3.4, flip = true, roll = 0, gripL = -0.12 },
	hushline_pdw = { length = 2.7, flip = true, roll = 0 },
	ridgeback_ar = { length = 3.1, flip = true, roll = 0 },
	wasp_mp = { length = 1.4, flip = false, roll = 0 },
	ember_38 = { length = 1.3, flip = true, roll = 0 },
	quartet_sg = { length = 3.0, flip = true, roll = 0 },
	sunder_rl = { length = 4.0, flip = false, roll = 0 },
	nightcleaver = { length = 3.8, flip = true, roll = 0, grip = 0.36, gripL = 0.24 },
	lumen_lance = { length = 3.2, flip = false, roll = 0 },
	-- 2026-12-06 flips checked in Studio (side view, barrel vs stock)
	cinder_p9 = { length = 1.2, flip = true, roll = 0 },
	bulwark_lmg = { length = 3.7, flip = true, roll = 0 },
	warden_dmr = { length = 3.6, flip = true, roll = 0 },
	thresher_rx = { length = 3.0, flip = false, roll = 0, grip = 0.2, gripL = -0.05 },
	-- 2026-12-06 wonder weapons (flips checked in Studio)
	arc_caster = { length = 3.0, flip = false, roll = 0 },
	bone_lance = { length = 2.4, flip = false, roll = 0 },
	isotope_launcher = { length = 3.4, flip = false, roll = 0 },
} :: { [string]: { length: number, flip: boolean, roll: number, grip: number?, gripL: number? } }
-- grip = where the right hand goes, as a fraction of the length behind the centre (default 0.12; the katana handle is at the back);
-- gripL = the same for the left hand (default grip - 0.37, i.e. under the barrel).
-- flip values checked in Studio 2026-12-04 (muzzle marker vs barrel) on the uploaded Sketchfab models.

-- Parts removed from an imported model before it is fitted (exact part names from the uploaded file):
-- sunder_rl ships a spare rocket floating above the tube; nightcleaver ships a sheathed and a bare katana (the bare one,
-- with the pointed tip, is kept; checked in Studio 2026-12-04).
-- Moving parts of each imported model (exact part names from the uploaded file, picked in Studio 2026-12-04 by position
-- and size): Magazine drops out on a reload, Bolt slides back (charging handle; pump forend on gravel_12; the
-- break-open latch on quartet_sg). gravel_12's "Magazine" is its loose shell, so the shell-by-shell reload shows it.
-- Models with no separate part keep a hidden stand-in, so only the hands and the gun move. pumpHand = the left hand
-- holds the Bolt part (pump forend) and rides with it (model attribute PumpHand, read by the client Viewmodel).
WeaponModels.IMPORT_PARTS = table.freeze({
	ember_38 = { Magazine = "wheel_low.001_M_WP_Revolver_0", Bolt = "Hammer_low.001_M_WP_Revolver_0" },
	wasp_mp = { Magazine = "Object_8", Bolt = "Object_3" },
	harrow_smg = { Magazine = "Cube.013_Cartridge_0" },
	hushline_pdw = { Magazine = "Object_24" },
	ridgeback_ar = { Magazine = "Cube_Material.011_0" },
	bastion_ar = { Magazine = "clip_lo_Scope_0", Bolt = "charge_lo_ADD_0" },
	gravel_12 = { Magazine = "12ge_low_12ge_0", Bolt = "action_low_remington_0", pumpHand = true },
	quartet_sg = { Bolt = "release_low_realese_low_0" },
	cinder_p9 = { Magazine = "GL_Magazine_GL19_Metal_0", Bolt = "GL_Slide_GL19_Metal_0" },
}) :: { [string]: { Magazine: string?, Bolt: string?, pumpHand: boolean? } }

-- Imported models whose file has no colour texture come in pale grey: their MeshParts get this colour instead.
WeaponModels.IMPORT_TINT = table.freeze({
	wasp_mp = Color3.fromRGB(48, 48, 52),
	ember_38 = Color3.fromRGB(58, 58, 62), -- textures did not come through the upload
	hushline_pdw = Color3.fromRGB(52, 50, 46),
	ridgeback_ar = Color3.fromRGB(50, 50, 48),
	bulwark_lmg = Color3.fromRGB(46, 46, 44), -- 2026-12-06: no texture in the file
	warden_dmr = Color3.fromRGB(52, 50, 46),
}) :: { [string]: Color3 }

WeaponModels.IMPORT_DROP = table.freeze({
	sunder_rl = { "pCylinder8_rocket_0" },
	cinder_p9 = { "Bullet_Casing_Bullet_0", "Bullet.017_Bullet_0" }, -- loose rounds beside the pistol
	nightcleaver = { "Cube.005_0", "Cube.010_0", "Cube.011_0", "Cube.012_0", "Cube.013_0", "Cylinder.001_0" },
}) :: { [string]: { string } }

local function setupImportedPart(part: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = true
end

local function hiddenPart(model: Model, name: string, cf: CFrame)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.one * 0.05
	p.Transparency = 1
	setupImportedPart(p)
	p.CFrame = cf
	p.Parent = model
end

-- Flattens every BasePart of `src` into a new contract model built around an invisible Handle.
local function autoFit(src: Model, weaponId: string): Model
	local fit = WeaponModels.IMPORT_FIT[weaponId] or { length = 3, flip = false, roll = 0 }
	local bbCF, bbSize = src:GetBoundingBox()
	local axes = {
		{ v = bbCF.RightVector, len = bbSize.X },
		{ v = bbCF.UpVector, len = bbSize.Y },
		{ v = bbCF.LookVector, len = bbSize.Z },
	}
	table.sort(axes, function(a, b)
		return a.len > b.len
	end)
	local front = if fit.flip then -axes[1].v else axes[1].v
	local up = axes[2].v
	local right = front:Cross(up).Unit
	up = right:Cross(front).Unit
	local k = fit.length / math.max(axes[1].len, 1e-3)
	-- Scale with Model:ScaleTo, not by writing each MeshPart's Size: on some uploaded GLB models (ridgeback_ar, checked
	-- in Studio 2026-12-04) a hand-written Size leaves the mesh invisible, while ScaleTo renders correctly.
	src:ScaleTo(src:GetScale() * k)
	local center = src:GetBoundingBox().Position
	-- frame whose LookVector = front: object space of it puts the barrel on -Z, up on +Y
	local frame = CFrame.fromMatrix(center, right, up, -front) * CFrame.Angles(0, 0, math.rad(fit.roll))

	local model = Instance.new("Model")
	model.Name = src.Name
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.one * 0.1
	handle.Transparency = 1
	setupImportedPart(handle)
	handle.CFrame = CFrame.identity
	handle.Parent = model
	model.PrimaryPart = handle
	local foundMag, foundBolt = false, false
	local named = WeaponModels.IMPORT_PARTS[weaponId]
	for _, d in src:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = frame:ToObjectSpace(d.CFrame)
			d.Parent = model
			d.CFrame = rel
			setupImportedPart(d)
			local lower = string.lower(d.Name)
			-- IMPORT_PARTS names win; models without an entry fall back to guessing from the part name
			local isMag, isBolt
			if named then
				isMag, isBolt = d.Name == named.Magazine, d.Name == named.Bolt
			else
				isMag = string.find(lower, "mag") ~= nil and string.find(lower, "empty") == nil
				isBolt = string.find(lower, "bolt") ~= nil or string.find(lower, "pump") ~= nil
			end
			if isMag and not foundMag then
				d.Name = "Magazine"
				foundMag = true
			elseif isBolt and not foundBolt then
				d.Name = "Bolt"
				foundBolt = true
			end
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy() -- never run code that came with a model
		end
	end
	if named and named.pumpHand then
		model:SetAttribute("PumpHand", true)
	end
	if not foundMag then
		hiddenPart(model, "Magazine", CFrame.new(0, -0.3, -0.2))
	end
	if not foundBolt then
		hiddenPart(model, "Bolt", CFrame.new(0.1, 0.1, 0))
	end
	-- attachments from the fitted box (length L along Z, height H along Y)
	local L = fit.length
	local H = axes[2].len * k
	local W = axes[3].len * k
	local function attach(name: string, pos: Vector3)
		local a = Instance.new("Attachment")
		a.Name = name
		a.Position = pos
		a.Parent = handle
	end
	attach("Muzzle", Vector3.new(0, H * 0.15, -L / 2))
	attach("Ejection", Vector3.new(W / 2, H * 0.15, 0))
	attach("AimPoint", Vector3.new(0, H / 2 + 0.05, L * 0.1))
	local grip = fit.grip or 0.12
	attach("GripR", Vector3.new(0, -H * 0.35, L * grip))
	attach("GripL", Vector3.new(0, -H * 0.15, L * (fit.gripL or (grip - 0.37))))
	return WeaponModels._weld(model, handle)
end

-- The imported model for a weapon (a fresh contract-ready copy), or nil when none is in ReplicatedStorage.SoBWeapons.
function WeaponModels.importedFor(weaponId: string): Model?
	local ok, found = pcall(function()
		local rs = game:GetService("ReplicatedStorage")
		local folder = rs:FindFirstChild(WeaponModels.IMPORT_FOLDER)
		return if folder then folder:FindFirstChild(weaponId) else nil
	end)
	if not ok or found == nil or not found:IsA("Model") then
		return nil
	end
	local copy = (found :: Model):Clone()
	local drop = WeaponModels.IMPORT_DROP[weaponId]
	if drop then
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") and table.find(drop, d.Name) then
				d:Destroy()
			end
		end
	end
	local tint = WeaponModels.IMPORT_TINT[weaponId]
	if tint then
		for _, d in copy:GetDescendants() do
			if d:IsA("MeshPart") then
				d.Color = tint
			elseif d:IsA("SurfaceAppearance") then
				d:Destroy() -- a broken / white texture would hide the tint
			end
		end
	end
	local handle = copy:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") and handle:FindFirstChild("Muzzle") then
		-- authored: only enforce the part rules and the hidden Magazine / Bolt fallbacks
		copy.PrimaryPart = handle
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				setupImportedPart(d)
			elseif d:IsA("Script") or d:IsA("LocalScript") then
				d:Destroy()
			end
		end
		for _, name in { "Magazine", "Bolt" } do
			if copy:FindFirstChild(name) == nil then
				hiddenPart(copy, name, handle.CFrame)
			end
		end
		return WeaponModels._weld(copy, handle)
	end
	return autoFit(copy, weaponId)
end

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

-- D-041 Blood Forge look: untextured parts darken toward blood red and a glowing ember strip runs along the top.
function WeaponModels.addForgedLook(model: Model)
	local handle = model.PrimaryPart
	if handle == nil then
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local textured = d:IsA("MeshPart") and d.TextureID ~= ""
			if not textured then
				d.Color = d.Color:Lerp(Color3.fromRGB(120, 18, 12), 0.45)
			end
		end
	end
	local _, size = model:GetBoundingBox()
	local length = math.max(size.X, size.Y, size.Z)
	local strip = Instance.new("Part")
	strip.Name = "ForgeStrip"
	strip.Size = Vector3.new(0.05, 0.05, length * 0.6)
	strip.Material = Enum.Material.Neon
	strip.Color = Color3.fromRGB(255, 90, 30)
	strip.CanCollide = false
	strip.CanQuery = false
	strip.CanTouch = false
	strip.Massless = true
	strip.CFrame = handle.CFrame * CFrame.new(0, 0.2, -length * 0.15)
	local weld = Instance.new("Weld")
	weld.Part0 = handle
	weld.Part1 = strip
	weld.C0 = handle.CFrame:ToObjectSpace(strip.CFrame)
	weld.Parent = strip
	strip.Parent = model
end

-- D-137: guns that borrow another gun's model, in their own colour (nil = as it is).
local MODEL_OF: { [string]: { id: string, tint: Color3? } } = {
	grinder = { id = "thresher_rx" }, -- gap step 12 power-up gun
	grave_howler = { id = "gravel_12" }, -- gap step 17 Wrath specialist
	longnail_sr = { id = "warden_dmr", tint = Color3.fromRGB(74, 62, 44) },
	mourner_smg = { id = "harrow_smg", tint = Color3.fromRGB(58, 34, 34) },
	gospel_sg = { id = "ember_38", tint = Color3.fromRGB(150, 128, 84) },
	cinder_maw = { id = "isotope_launcher", tint = Color3.fromRGB(96, 46, 26) },
}

-- Builds the model for a weapon id (WeaponConfig ids). Unknown ids get the rifle so nothing ever breaks visually.
function WeaponModels.build(weaponId: string): Model
	-- D-041: "<id>_forged" = the plain model with the forged look on top
	local suffix = "_forged"
	local forged = #weaponId > #suffix and string.sub(weaponId, -#suffix) == suffix
	local baseId = if forged then string.sub(weaponId, 1, #weaponId - #suffix) else weaponId
	local borrow = MODEL_OF[baseId]
	if borrow then
		baseId = borrow.id
	end
	local model = WeaponModels.importedFor(baseId) -- D-039: the owner's imported model wins
	if model == nil then
		local builder = BUILDERS[baseId] or WeaponModels.buildTestRifle
		model = builder()
	end
	assert(model, "unreachable")
	if borrow and borrow.tint then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				d.Color = borrow.tint
			end
			if d:IsA("SurfaceAppearance") then
				d.Color = (borrow.tint :: Color3):Lerp(Color3.new(1, 1, 1), 0.35)
			end
		end
	end
	if forged then
		WeaponModels.addForgedLook(model)
	end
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
