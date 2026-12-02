--!strict
-- WeaponModels: builds the in-house gun models from primitive Parts (D-016: all art in-house, no assets; architecture/weapons.md
-- section 6 "Gun model" code fallback). Original design, a few parts, Metal / SmoothPlastic. Used by the server (third-person copy
-- welded to the arm) and by the client (viewmodel clone).
-- Model contract: Handle (PrimaryPart, the receiver, at the model origin, barrel toward -Z, up = +Y), Magazine and Bolt (movable
-- parts), attachments on Handle: Muzzle, Ejection, AimPoint, GripR, GripL. Every other part is welded to Handle.
-- All parts: CanCollide / CanQuery / CanTouch false, Massless.

local WeaponModels = {}

WeaponModels.TEST_RIFLE_NAME = "TestRifle"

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

	-- Classic Weld with an explicit offset (deterministic, unlike a WeldConstraint made before the model is parented).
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

return table.freeze(WeaponModels)
