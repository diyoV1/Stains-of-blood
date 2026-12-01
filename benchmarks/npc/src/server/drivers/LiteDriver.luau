--!strict
-- LiteDriver: drives the lightweight physics rig L (no Humanoid) (architecture/npc-benchmark.md §1, D-009).
--
-- LinearVelocity in Plane mode (RelativeTo = World, tangent axes = world X and Z) sets the horizontal
-- velocity; Y is left free so gravity applies. AlignOrientation in OneAttachment mode keeps the root
-- upright and facing its heading.
-- Property names checked against the Roblox engine API reference YAML (Roblox/creator-docs, main,
-- read 2026-12-01): LinearVelocity.VelocityConstraintMode / PlaneVelocity (Vector2) / PrimaryTangentAxis /
-- SecondaryTangentAxis / RelativeTo / ForceLimitsEnabled / ForceLimitMode / MaxForce;
-- AlignOrientation.Mode (Enum.OrientationAlignmentMode.OneAttachment) / CFrame / Responsiveness /
-- MaxTorque / RigidityEnabled.
-- UNCONFIRMED (needs a Studio run): that Plane mode leaves the Y axis fully unconstrained so the rig
-- falls/settles under gravity as expected.

local DriverTypes = require(script.Parent.DriverTypes)

export type Driver = DriverTypes.Driver

export type Params = {
	maxForce: number,
	responsiveness: number,
}

local LiteDriver = {}

function LiteDriver.new(root: BasePart, params: Params): Driver
	local attachment = Instance.new("Attachment")
	attachment.Name = "DriveAttachment"
	attachment.Parent = root

	local velocity = Instance.new("LinearVelocity")
	velocity.Name = "Drive"
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	velocity.PrimaryTangentAxis = Vector3.xAxis
	velocity.SecondaryTangentAxis = Vector3.zAxis
	velocity.ForceLimitsEnabled = true
	velocity.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	velocity.MaxForce = params.maxForce
	velocity.PlaneVelocity = Vector2.zero
	velocity.Parent = root

	local align = Instance.new("AlignOrientation")
	align.Name = "Upright"
	align.Attachment0 = attachment
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.RigidityEnabled = false
	align.Responsiveness = params.responsiveness
	align.MaxTorque = math.huge
	local initialLook = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if initialLook.Magnitude < 0.05 then
		initialLook = -Vector3.zAxis
	end
	local lastHeading = initialLook.Unit
	align.CFrame = CFrame.lookAt(Vector3.zero, lastHeading)
	align.Parent = root

	local lastPlane = Vector2.zero

	local function setHeading(flatDir: Vector3)
		-- skip tiny heading changes to avoid replicating a property write every tick
		if lastHeading:Dot(flatDir) > 0.999 then
			return
		end
		lastHeading = flatDir
		align.CFrame = CFrame.lookAt(Vector3.zero, flatDir)
	end

	local function setPlane(plane: Vector2)
		if plane ~= lastPlane then
			lastPlane = plane
			velocity.PlaneVelocity = plane
		end
	end

	local function setGoal(goal: Vector3, speed: number)
		local pos = root.Position
		local flat = Vector3.new(goal.X - pos.X, 0, goal.Z - pos.Z)
		local dist = flat.Magnitude
		if dist < 0.05 then
			setPlane(Vector2.zero)
			return
		end
		local dir = flat / dist
		setPlane(Vector2.new(dir.X * speed, dir.Z * speed))
		setHeading(dir)
	end

	local function stop()
		setPlane(Vector2.zero)
	end

	local function face(point: Vector3)
		local pos = root.Position
		local flat = Vector3.new(point.X - pos.X, 0, point.Z - pos.Z)
		if flat.Magnitude < 0.05 then
			return
		end
		setHeading(flat.Unit)
	end

	local function getPosition(): Vector3
		return root.Position
	end

	local function destroy()
		velocity:Destroy()
		align:Destroy()
		attachment:Destroy()
	end

	return {
		setGoal = setGoal,
		stop = stop,
		face = face,
		getPosition = getPosition,
		destroy = destroy,
	}
end

return LiteDriver
