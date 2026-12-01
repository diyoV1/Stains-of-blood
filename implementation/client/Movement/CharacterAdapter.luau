--!strict
-- CharacterAdapter: the ONLY place where scripted movement is applied to the Roblox character (architecture/movement.md
-- section 13, step M-1). MovementController decides WHAT should happen (pure state machine); this module decides HOW it is
-- pushed into the Humanoid / root part, so the technique can be swapped without touching the controller.
--
-- Current approach (the one the spec recommends): the Humanoid stays in charge on the ground (WalkSpeed + Move each frame);
-- slides, jumps and air movement set the root part's AssemblyLinearVelocity directly; mantles are a scripted pivot with the
-- Humanoid in the Physics state. UNVERIFIED in Studio: the Humanoid may fight the scripted velocity (see the hand-off).
-- Fallback if it does: replace setHorizontalVelocity / launch with a LinearVelocity constraint (spec section 13) - only the
-- bodies of the functions below change.
--
-- Client only: the owning client has network ownership of its character, so these writes replicate.

local CharacterAdapter = {}

export type Rig = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
}

local ZERO = Vector3.zero

-- One-time setup per character: take over jumping (our own jump replaces the Humanoid's JumpHeight jump).
function CharacterAdapter.prepare(rig: Rig)
	rig.humanoid.UseJumpPower = false
	rig.humanoid.JumpHeight = 0
end

-- Ground drive: let the Humanoid walk toward `dir` at `speed` (dir is a world-space unit vector or zero).
function CharacterAdapter.drive(rig: Rig, dir: Vector3, speed: number)
	rig.humanoid.WalkSpeed = speed
	rig.humanoid:Move(dir, false)
end

-- Replace the horizontal part of the root velocity, keeping the vertical part (gravity / jump arc stays physical).
function CharacterAdapter.setHorizontalVelocity(rig: Rig, dir: Vector3, speed: number)
	local v = rig.root.AssemblyLinearVelocity
	rig.root.AssemblyLinearVelocity = Vector3.new(dir.X * speed, v.Y, dir.Z * speed)
end

-- Leave the ground: horizontal carry plus an upward speed.
function CharacterAdapter.launch(rig: Rig, dir: Vector3, horizontalSpeed: number, upSpeed: number)
	rig.humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	rig.root.AssemblyLinearVelocity = Vector3.new(dir.X * horizontalSpeed, upSpeed, dir.Z * horizontalSpeed)
end

-- Freeze all motion (used when locked).
function CharacterAdapter.halt(rig: Rig)
	rig.humanoid.WalkSpeed = 0
	rig.humanoid:Move(ZERO, false)
end

-- Mantle: the Humanoid stops simulating, the controller moves the character along its path with setMantlePose.
function CharacterAdapter.beginMantle(rig: Rig)
	rig.humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	rig.root.AssemblyLinearVelocity = ZERO
end

-- position = where the HumanoidRootPart centre should be.
function CharacterAdapter.setMantlePose(rig: Rig, position: Vector3)
	rig.root.AssemblyLinearVelocity = ZERO
	local cf = rig.root.CFrame
	rig.root.CFrame = CFrame.new(position) * (cf - cf.Position) -- keep the facing, move the whole welded assembly
end

function CharacterAdapter.endMantle(rig: Rig, dir: Vector3, exitSpeed: number)
	rig.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	rig.root.AssemblyLinearVelocity = Vector3.new(dir.X * exitSpeed, 0, dir.Z * exitSpeed)
end

return table.freeze(CharacterAdapter)
