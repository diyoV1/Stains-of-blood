--!strict
-- LureModel (gap step 8, 2026-12-05): the Wailing Doll look, built from parts (original design, no imported asset):
-- a stitched burlap doll with a pale cloth head, black button eyes, a red ribbon and a small brass bell on its head.
-- `build(height)` returns an anchored, non-colliding Model of that height, pivot at its centre (PrimaryPart "Body").
-- Used by the box display (ArmoryService), the thrown doll (GrenadeService) and the first-person view (client).

local LureModel = {}

local BURLAP = Color3.fromRGB(122, 92, 62)
local CLOTH = Color3.fromRGB(214, 200, 176)
local BUTTON = Color3.fromRGB(16, 14, 14)
local RIBBON = Color3.fromRGB(150, 18, 22)
local BRASS = Color3.fromRGB(196, 152, 62)

function LureModel.build(height: number): Model
	local k = height / 1.0 -- designed 1 stud tall
	local model = Instance.new("Model")
	model.Name = "WailingDoll"
	local function part(
		name: string,
		size: Vector3,
		at: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size * k
		p.CFrame = CFrame.new(at.Position * k) * at.Rotation
		p.Color = color
		p.Material = material
		if shape then
			p.Shape = shape
		end
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = model
		return p
	end
	local body = part("Body", Vector3.new(0.34, 0.42, 0.24), CFrame.new(0, -0.12, 0), BURLAP, Enum.Material.Fabric)
	model.PrimaryPart = body
	part("Head", Vector3.new(0.34, 0.34, 0.34), CFrame.new(0, 0.24, 0), CLOTH, Enum.Material.Fabric, Enum.PartType.Ball)
	for _, side in { -1, 1 } do
		part(
			"Eye",
			Vector3.new(0.02, 0.07, 0.07),
			CFrame.new(0.07 * side, 0.26, -0.16) * CFrame.Angles(0, math.rad(90), 0),
			BUTTON,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		)
		part(
			"Arm",
			Vector3.new(0.09, 0.3, 0.09),
			CFrame.new(0.22 * side, -0.08, 0) * CFrame.Angles(0, 0, math.rad(-25 * side)),
			BURLAP,
			Enum.Material.Fabric
		)
		part("Leg", Vector3.new(0.1, 0.22, 0.1), CFrame.new(0.09 * side, -0.42, 0), BURLAP, Enum.Material.Fabric)
	end
	part("Mouth", Vector3.new(0.12, 0.015, 0.02), CFrame.new(0, 0.16, -0.165), RIBBON, Enum.Material.SmoothPlastic)
	part("Ribbon", Vector3.new(0.36, 0.05, 0.26), CFrame.new(0, 0.07, 0), RIBBON, Enum.Material.Fabric)
	part("Bell", Vector3.new(0.12, 0.12, 0.12), CFrame.new(0, 0.45, 0), BRASS, Enum.Material.Metal, Enum.PartType.Ball)
	return model
end

return LureModel
