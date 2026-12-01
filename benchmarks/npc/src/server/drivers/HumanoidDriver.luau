--!strict
-- HumanoidDriver: drives Humanoid rigs H6 / H15 (architecture/npc-benchmark.md §1, D-009).
-- Humanoid:MoveTo is re-issued each AI tick; per the Humanoid API reference (read 2026-12-01)
-- MoveTo times out after 8 s, and re-issuing resets that timeout.

local DriverTypes = require(script.Parent.DriverTypes)

export type Driver = DriverTypes.Driver

local HumanoidDriver = {}

-- Only turn the root in `face` when the heading error exceeds this angle (cos of 30 deg).
-- Avoids writing CFrame every tick while standing in melee range. HYPOTHESIS.
local FACE_COS_THRESHOLD = math.cos(math.rad(30))

function HumanoidDriver.new(humanoid: Humanoid, root: BasePart): Driver
	local currentSpeed = -1

	local function setGoal(goal: Vector3, speed: number)
		if speed ~= currentSpeed then
			currentSpeed = speed
			humanoid.WalkSpeed = speed
		end
		humanoid:MoveTo(goal)
	end

	local function stop()
		humanoid:MoveTo(root.Position)
	end

	local function face(point: Vector3)
		local pos = root.Position
		local flat = Vector3.new(point.X - pos.X, 0, point.Z - pos.Z)
		if flat.Magnitude < 0.05 then
			return
		end
		local look = root.CFrame.LookVector
		local heading = Vector3.new(look.X, 0, look.Z)
		if heading.Magnitude > 0.05 and heading.Unit:Dot(flat.Unit) >= FACE_COS_THRESHOLD then
			return
		end
		root.CFrame = CFrame.lookAt(pos, pos + flat)
	end

	local function getPosition(): Vector3
		return root.Position
	end

	local function destroy() end

	return {
		setGoal = setGoal,
		stop = stop,
		face = face,
		getPosition = getPosition,
		destroy = destroy,
	}
end

return HumanoidDriver
