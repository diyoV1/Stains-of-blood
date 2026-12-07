--!strict
-- ThirdPersonGun (server): the gun other players see (architecture/weapons.md section 6 "Others' view", decision 8).
-- A copy of the in-house rifle is welded to the character's "Right Arm" (R6) and the arm is raised by changing
-- "Right Shoulder".C0 (not Motor6D.Transform, which the Animate script / Animator rewrites every frame).
--
-- W-0 SPIKE (cannot be run outside Studio, UNVERIFIED): everything uncertain about the pose is isolated in this one module:
--   * the sign / axis of the raise: C0 * Angles(0, 0, +deg) is expected to swing the arm forward about the torso X axis
--     (the R6 shoulder frame has its Z axis on the torso's X axis). If the arm goes backward use a negative ARM_RAISE_DEG
--     in WeaponConfig; if it twists sideways change RAISE_AXIS below.
--   * the grip offset: the gun's GripR attachment is placed at the bottom of the arm (the hand).
--   * whether the raised arm survives the default Animate script (it should: Animate only writes Transform).
-- R15 characters (no "Right Arm") get the gun welded to RightHand without an arm pose.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local WeaponKits = require(Shared:WaitForChild("WeaponKits")) -- D-110
local CamoPaint = require(Shared:WaitForChild("CamoPaint")) -- D-100

local ThirdPersonGun = {}

export type Attached = {
	gun: Model,
	shoulder: Motor6D?,
	originalC0: CFrame?,
}

ThirdPersonGun.MODEL_NAME = "Gun_TP" -- the equipped gun, whatever it is (D-019); the client hides its own copy by this name

-- Axis of the raise rotation inside the shoulder frame. UNVERIFIED (see header).
local function raise(degrees: number): CFrame
	return CFrame.Angles(0, 0, math.rad(degrees))
end

-- Adds the gun to a character and raises the right arm. Returns nil when the character has no arm yet.
function ThirdPersonGun.attach(character: Model, armRaiseDeg: number, weaponId: string): Attached?
	local arm = character:FindFirstChild("Right Arm")
	local isR6 = arm ~= nil and arm:IsA("BasePart")
	if not isR6 then
		arm = character:FindFirstChild("RightHand")
	end
	if arm == nil or not arm:IsA("BasePart") then
		return nil
	end
	local old = character:FindFirstChild(ThirdPersonGun.MODEL_NAME)
	if old then
		old:Destroy()
	end

	local gun = WeaponModels.build(weaponId)
	-- D-110: the owner's attachments show on the gun in their hand too
	WeaponKits.addVisuals(gun, WeaponKits.kitOf(Players:GetPlayerFromCharacter(character), weaponId))
	-- D-100: the camo the player wears on this gun
	local owner = Players:GetPlayerFromCharacter(character)
	local camo = if owner then CamoPaint.tierFor(owner, weaponId) else 0
	if camo > 0 then
		CamoPaint.apply(gun, camo)
	end
	gun.Name = ThirdPersonGun.MODEL_NAME
	gun:SetAttribute("WeaponId", weaponId) -- D-120: clients put the blade skin on a held katana
	local handle = gun.PrimaryPart :: BasePart
	local gripR = handle:FindFirstChild("GripR") :: Attachment

	-- Hand = bottom of the (raised) arm. The handle is rotated so its -Z (barrel) follows the arm's -Y, and shifted so the GripR
	-- attachment sits at the hand.
	local weld = Instance.new("Weld")
	weld.Name = "GunHandWeld"
	weld.Part0 = arm :: BasePart
	weld.Part1 = handle
	weld.C0 = CFrame.new(0, if isR6 then -1 else -0.3, 0) * CFrame.Angles(math.rad(-90), 0, 0)
	weld.C1 = CFrame.new(gripR.Position)
	weld.Parent = handle
	gun.Parent = character

	local attached: Attached = { gun = gun, shoulder = nil, originalC0 = nil }
	if isR6 then
		local torso = character:FindFirstChild("Torso")
		local shoulder = torso and torso:FindFirstChild("Right Shoulder")
		if shoulder and shoulder:IsA("Motor6D") then
			attached.shoulder = shoulder
			attached.originalC0 = shoulder.C0
			shoulder.C0 = shoulder.C0 * raise(armRaiseDeg)
		end
	end
	return attached
end

-- Removes the gun and restores the arm. Safe to call after the character is gone.
function ThirdPersonGun.detach(attached: Attached)
	if attached.shoulder and attached.originalC0 and attached.shoulder.Parent then
		attached.shoulder.C0 = attached.originalC0
	end
	attached.gun:Destroy()
end

return ThirdPersonGun
