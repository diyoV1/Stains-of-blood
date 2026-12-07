--!strict
-- Viewmodel (client): the first-person gun and two simple arm parts, parented to the Camera (architecture/weapons.md section 6).
-- A clone of the in-house rifle (WeaponModels) with every part anchored and all collision / query / shadow flags off; ~12 parts.
-- Presentation only. WeaponController decides the gun's camera-relative CFrame and the animation pose each frame; this module
-- places the parts, moves the magazine / bolt from the pose, keeps the arms reaching the grips and drives the muzzle flash.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponAnim = require(Shared:WaitForChild("WeaponAnim"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local WeaponKits = require(Shared:WaitForChild("WeaponKits")) -- D-110
local CamoPaint = require(Shared:WaitForChild("CamoPaint")) -- D-100
local CharacterConfig = require(Shared:WaitForChild("CharacterConfig"))

export type VM = {
	model: Model,
	handle: BasePart,
	magazine: BasePart,
	bolt: BasePart,
	restMag: CFrame,
	restBolt: CFrame,
	pumpHand: boolean, -- left hand rides the Bolt (pump forend), model attribute PumpHand
	magBaseT: number, -- the magazine's own transparency (1 = hidden stand-in, never shown)
	muzzle: Attachment,
	ejection: Attachment,
	aimLocal: Vector3, -- AimPoint position in handle space
	gripR: Attachment,
	gripL: Attachment,
	armR: BasePart,
	armL: BasePart,
	handR: BasePart?, -- built-in gloves (nil when imported arms are used: their mesh includes the hand)
	handL: BasePart?,
	armThick: Vector2, -- arm cross-section kept while the length stretches
	flash: Part,
	light: PointLight,
	smoke: ParticleEmitter,
	flashUntil: number,
	visible: boolean,
}

local Viewmodel = {}

local A = CharacterConfig.ARM
local SLEEVE = Color3.fromRGB(A.SLEEVE[1], A.SLEEVE[2], A.SLEEVE[3])
local GLOVE = Color3.fromRGB(A.GLOVE[1], A.GLOVE[2], A.GLOVE[3])
local ARM_THICKNESS = A.THICKNESS
local HAND_SIZE = Vector3.new(A.HAND_SIZE[1], A.HAND_SIZE[2], A.HAND_SIZE[3])
-- Where the arms start, in camera space (below and behind the screen edge) — [ROBLOX] presentation
local ARM_ANCHOR_R = Vector3.new(1.3, -1.7, 0.8)
local ARM_ANCHOR_L = Vector3.new(-1.1, -1.7, 0.8)
local FLASH_SECONDS = 0.04

local function setupPart(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

-- Run item 3: imported first-person arms (ReplicatedStorage.SoBCharacters.ViewmodelArms.ArmR / ArmL), else nil.
local function importedArm(name: string): BasePart?
	local folder = ReplicatedStorage:FindFirstChild(CharacterConfig.ASSET_FOLDER)
	local arms = folder and folder:FindFirstChild(CharacterConfig.VIEWMODEL_ARMS)
	local template = arms and arms:FindFirstChild(name)
	if template and template:IsA("BasePart") then
		return template:Clone()
	end
	return nil
end

local function newArm(name: string, parent: Instance): (BasePart, BasePart?)
	local imported = importedArm(name)
	if imported then
		setupPart(imported)
		imported.Name = name
		imported.Parent = parent
		return imported, nil
	end
	local arm = Instance.new("Part")
	arm.Name = name
	arm.Size = Vector3.new(ARM_THICKNESS, ARM_THICKNESS, 1)
	arm.Color = SLEEVE
	arm.Material = Enum.Material.Fabric
	arm.TopSurface = Enum.SurfaceType.Smooth
	arm.BottomSurface = Enum.SurfaceType.Smooth
	setupPart(arm)
	arm.Parent = parent
	-- built-in glove at the grip end (less "stick arm" than a single block)
	local hand = Instance.new("Part")
	hand.Name = name .. "Hand"
	hand.Size = HAND_SIZE
	hand.Color = GLOVE
	hand.Material = Enum.Material.Leather
	setupPart(hand)
	hand.Parent = parent
	return arm, hand
end

-- Builds the viewmodel for weaponId under `parent` (the Camera). setVisible(vm, false, ...) unparents it (two-slot loadout).
function Viewmodel.create(parent: Instance, weaponId: string): VM
	local model = WeaponModels.build(weaponId)
	WeaponKits.addVisuals(model, WeaponKits.kitOf(Players.LocalPlayer, weaponId)) -- D-110 attachments
	-- D-100: wear this gun's camo
	local camo = CamoPaint.tierFor(Players.LocalPlayer, weaponId)
	if camo > 0 then
		CamoPaint.apply(model, camo)
	end
	-- D-120: the katana wears your blade skin
	local skinMod = (script.Parent.Parent :: Instance):FindFirstChild("Cosmetics")
	local skin = skinMod and skinMod:FindFirstChild("BladeSkin")
	if skin and skin:IsA("ModuleScript") then
		local BladeSkin = require(skin) :: any
		if BladeSkin.isKatana(weaponId) then
			BladeSkin.apply(model, Players.LocalPlayer:GetAttribute("Cos_blade"))
		end
	end
	model.Name = "Viewmodel"
	for _, d in model:GetDescendants() do
		if d:IsA("Weld") then
			d:Destroy() -- parts are positioned by CFrame every frame
		elseif d:IsA("BasePart") then
			setupPart(d)
		end
	end
	local handle = model.PrimaryPart :: BasePart
	local magazine = model:FindFirstChild("Magazine") :: BasePart
	local bolt = model:FindFirstChild("Bolt") :: BasePart
	local muzzle = handle:FindFirstChild("Muzzle") :: Attachment
	local aim = handle:FindFirstChild("AimPoint") :: Attachment

	local flash = Instance.new("Part")
	flash.Name = "MuzzleFlash"
	flash.Shape = Enum.PartType.Ball
	flash.Size = Vector3.new(0.45, 0.45, 0.45)
	flash.Color = Color3.fromRGB(255, 200, 90)
	flash.Material = Enum.Material.Neon
	flash.Transparency = 1
	setupPart(flash)
	flash.Parent = model

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 70)
	light.Range = 9
	light.Brightness = 3
	light.Enabled = false
	light.Parent = flash

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Enabled = false
	smoke.Rate = 0
	smoke.Lifetime = NumberRange.new(0.35, 0.7)
	smoke.Speed = NumberRange.new(1, 3)
	smoke.SpreadAngle = Vector2.new(25, 25)
	smoke.Color = ColorSequence.new(Color3.fromRGB(170, 170, 170))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.45) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	smoke.LightEmission = 0.1
	smoke.Parent = muzzle

	local armR, handR = newArm("ArmR", model)
	local armL, handL = newArm("ArmL", model)
	model.Parent = parent

	return {
		model = model,
		handle = handle,
		magazine = magazine,
		bolt = bolt,
		restMag = handle.CFrame:ToObjectSpace(magazine.CFrame),
		restBolt = handle.CFrame:ToObjectSpace(bolt.CFrame),
		magBaseT = magazine.Transparency,
		pumpHand = model:GetAttribute("PumpHand") == true,
		muzzle = muzzle,
		ejection = handle:FindFirstChild("Ejection") :: Attachment,
		aimLocal = aim.Position,
		gripR = handle:FindFirstChild("GripR") :: Attachment,
		gripL = handle:FindFirstChild("GripL") :: Attachment,
		armR = armR,
		armL = armL,
		handR = handR,
		handL = handL,
		armThick = Vector2.new(armR.Size.X, armR.Size.Y),
		flash = flash,
		light = light,
		smoke = smoke,
		flashUntil = 0,
		visible = true,
	}
end

-- Starts a muzzle flash (1-2 frames), light pulse and a puff of smoke.
function Viewmodel.fireEffects(vm: VM, now: number, rollRad: number)
	vm.flashUntil = now + FLASH_SECONDS
	vm.flash.Transparency = 0.1
	vm.flash.Size = Vector3.one * (0.35 + 0.2 * (rollRad % 1))
	vm.light.Enabled = true
	vm.smoke:Emit(3)
end

local function reach(arm: BasePart, hand: BasePart?, thick: Vector2, from: Vector3, to: Vector3)
	local delta = to - from
	local length = delta.Magnitude
	if length < 0.05 then
		return
	end
	local sleeveEnd = if hand then to - delta.Unit * (HAND_SIZE.Z * 0.6) else to
	local sleeve = sleeveEnd - from
	arm.Size = Vector3.new(thick.X, thick.Y, sleeve.Magnitude + 0.25)
	arm.CFrame = CFrame.lookAt(from + sleeve / 2, sleeveEnd)
	if hand then
		hand.CFrame = CFrame.lookAt(to - delta.Unit * (HAND_SIZE.Z * 0.2), to + delta)
	end
end

-- Places everything. gunCF = the handle's world CFrame (camera x local pose); pose = animation pose (magazine / bolt channels).
function Viewmodel.update(vm: VM, cameraCF: CFrame, gunCF: CFrame, pose: WeaponAnim.Pose, now: number)
	vm.model:PivotTo(gunCF)
	-- offsets in the gun's own axes (down / back), not the part's: imported meshes have arbitrary part axes
	vm.magazine.CFrame = gunCF * CFrame.new(0, pose.magY, 0) * vm.restMag
	vm.magazine.Transparency = if pose.magVis < 0.5 then 1 else vm.magBaseT
	vm.bolt.CFrame = gunCF * CFrame.new(0, 0, pose.boltZ) * vm.restBolt

	reach(vm.armR, vm.handR, vm.armThick, cameraCF:PointToWorldSpace(ARM_ANCHOR_R), vm.gripR.WorldPosition)
	-- gun animations pass: while the magazine is pulled (magY below rest) the left hand rides on it
	local leftTarget = vm.gripL.WorldPosition
	if vm.pumpHand and pose.boltZ ~= 0 then
		leftTarget += gunCF:VectorToWorldSpace(Vector3.new(0, 0, pose.boltZ))
	end
	local onMag = math.clamp(-pose.magY / 0.25, 0, 1)
	if onMag > 0 then
		leftTarget = leftTarget:Lerp(vm.magazine.Position, onMag)
	end
	reach(vm.armL, vm.handL, vm.armThick, cameraCF:PointToWorldSpace(ARM_ANCHOR_L), leftTarget)

	if vm.flashUntil > 0 then
		if now >= vm.flashUntil then
			vm.flashUntil = 0
			vm.flash.Transparency = 1
			vm.light.Enabled = false
		else
			vm.flash.CFrame = vm.muzzle.WorldCFrame * CFrame.Angles(0, 0, now * 40)
		end
	end
end

-- Shows / hides a viewmodel by parenting it to `parent` or nil (no per-part transparency to restore). Hiding also ends a flash.
function Viewmodel.setVisible(vm: VM, visible: boolean, parent: Instance)
	if vm.visible == visible then
		return
	end
	vm.visible = visible
	if not visible then
		vm.flashUntil = 0
		vm.flash.Transparency = 1
		vm.light.Enabled = false
	end
	vm.model.Parent = if visible then parent else nil
end

function Viewmodel.destroy(vm: VM)
	vm.model:Destroy()
end

return Viewmodel
