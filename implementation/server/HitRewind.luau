--!strict
-- HitRewind (server, D-135): where every player stood over the last half second, for PvP lag compensation
-- (RewindLogic). Runs only while a PvP match does (DeathmatchService starts it).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local L = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("RewindLogic"))

local HitRewind = {}

local history: { [Player]: { { t: number, p: L.V } } } = {}
local running = false

local function rootOf(player: Player): BasePart?
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart")
	return if h and h.Health > 0 and root and root:IsA("BasePart") then root else nil
end

-- The nearest other player this ray hit where the shooter saw them: player, part name, distance.
function HitRewind.test(shooter: Player, origin: Vector3, dir: Vector3, maxDist: number): (Player?, string, number)
	if not running then
		return nil, "", 0
	end
	local t = os.clock() - L.rewind(shooter:GetNetworkPing())
	local o, d = { origin.X, origin.Y, origin.Z }, { dir.X, dir.Y, dir.Z }
	local best: Player? = nil
	local bestName, bestDist = "", maxDist
	for p, samples in history do
		if p ~= shooter and rootOf(p) then
			local pos = L.at(samples, t)
			if pos then
				local name, dist = L.hitBody(o, d, pos)
				if name and dist < bestDist then
					best, bestName, bestDist = p, name, dist
				end
			end
		end
	end
	return best, bestName, bestDist
end

function HitRewind.start()
	if running then
		return
	end
	running = true
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, p in Players:GetPlayers() do
			local root = rootOf(p)
			local list = history[p]
			if root == nil then
				history[p] = nil -- dead: no hits on a ghost, and a respawn starts a new history
				continue
			end
			if list == nil then
				list = {}
				history[p] = list
			end
			local at = (root :: BasePart).Position
			table.insert(list :: any, { t = now, p = { at.X, at.Y, at.Z } })
			while #list > 2 and now - list[1].t > L.KEEP do
				table.remove(list, 1)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		history[p] = nil
	end)
end

return HitRewind
