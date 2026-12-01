--!strict
-- AnchoredDriver: optional rig A — anchored model moved by the server (architecture/npc-benchmark.md §1, D-009).
-- Each setGoal moves the root by speed x tickDt towards the goal; positions are batched and applied once
-- per AI tick with workspace:BulkMoveTo (AnchoredDriver.flush). No physics, no collision avoidance.
-- The cosmetic parts are welded to the anchored root, so they follow it as one assembly.
-- UNCONFIRMED (needs a Studio run): that BulkMoveTo on the anchored root moves the welded (unanchored,
-- massless) cosmetic parts with it and replicates to clients like a normal CFrame write.

local Workspace = game:GetService("Workspace")

local DriverTypes = require(script.Parent.DriverTypes)

export type Driver = DriverTypes.Driver

local AnchoredDriver = {}

local batchParts: { BasePart } = {}
local batchCFrames: { CFrame } = {}

-- Applies every pending move in one BulkMoveTo call. Called once per AI tick by BenchAI.
function AnchoredDriver.flush()
	if #batchParts == 0 then
		return
	end
	Workspace:BulkMoveTo(batchParts, batchCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(batchParts)
	table.clear(batchCFrames)
end

function AnchoredDriver.new(root: BasePart, tickDt: number): Driver
	local current = root.CFrame

	local function queue(cf: CFrame)
		current = cf
		table.insert(batchParts, root)
		table.insert(batchCFrames, cf)
	end

	local function setGoal(goal: Vector3, speed: number)
		local pos = current.Position
		local flat = Vector3.new(goal.X - pos.X, 0, goal.Z - pos.Z)
		local dist = flat.Magnitude
		if dist < 0.05 then
			return
		end
		local dir = flat / dist
		local step = math.min(speed * tickDt, dist)
		local newPos = pos + dir * step
		queue(CFrame.lookAt(newPos, newPos + dir))
	end

	local function stop() end

	local function face(point: Vector3)
		local pos = current.Position
		local flat = Vector3.new(point.X - pos.X, 0, point.Z - pos.Z)
		if flat.Magnitude < 0.05 then
			return
		end
		queue(CFrame.lookAt(pos, pos + flat))
	end

	local function getPosition(): Vector3
		return current.Position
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

return AnchoredDriver
