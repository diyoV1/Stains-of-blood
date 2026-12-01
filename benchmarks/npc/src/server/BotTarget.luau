--!strict
-- BotTarget: server-moved anchored target that follows the autopilot loop
-- (architecture/npc-benchmark.md §3 "Targets", TargetMode = "bot", used for Run mode / O1, D-009).

local Workspace = game:GetService("Workspace")

export type BotTarget = {
	step: (dt: number) -> (),
	getPosition: () -> Vector3,
	destroy: () -> (),
}

local BOT_SIZE = Vector3.new(2, 5, 1)

local BotTarget = {}

function BotTarget.new(loop: { Vector3 }, speed: number): BotTarget
	assert(#loop >= 2, "[NpcBench] bot loop needs at least 2 points")
	local part = Instance.new("Part")
	part.Name = "BenchBot"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = BOT_SIZE
	part.Color = Color3.fromRGB(230, 200, 40)
	local halfHeight = Vector3.new(0, BOT_SIZE.Y / 2, 0)

	local position = loop[1]
	local nextIndex = 2
	part.CFrame = CFrame.new(position + halfHeight)
	part.Parent = Workspace

	local function step(dt: number)
		local remaining = speed * dt
		-- guard against a zero-length loop segment spinning forever
		for _ = 1, #loop + 1 do
			if remaining <= 0 then
				break
			end
			local goal = loop[nextIndex]
			local delta = goal - position
			local dist = delta.Magnitude
			if dist <= remaining then
				position = goal
				remaining -= dist
				nextIndex = (nextIndex % #loop) + 1
			else
				position += delta / dist * remaining
				remaining = 0
			end
		end
		local ahead = loop[nextIndex] - position
		if ahead.Magnitude > 0.05 then
			part.CFrame = CFrame.lookAt(position + halfHeight, position + halfHeight + ahead)
		else
			part.CFrame = CFrame.new(position + halfHeight)
		end
	end

	-- centre of the bot (comparable to a character root position)
	local function getPosition(): Vector3
		return position + halfHeight
	end

	local function destroy()
		part:Destroy()
	end

	return { step = step, getPosition = getPosition, destroy = destroy }
end

return BotTarget
