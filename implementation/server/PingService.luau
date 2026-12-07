--!strict
-- PingService (server, 2026-12-07): ping to mark (PingConfig). Remote PingRemotes.Ping (C->S: wish, point, hit).
--   wish "auto" = a smart ping at `point` (the client's camera raycast) with `hit` = the instance it hit (or nil);
--   wish "help" = a help call at the player's own position (point / hit ignored).
-- Server checks: alive, rate (PingConfig.logic.allow), finite point within MAX_RANGE of the head, `hit` really near the
-- point. The server decides the kind (zombie / item / spot) and the label (the prompt's ObjectText or ActionText), then
-- PingRemotes.Show (S->C, all: pingerName, kind, position, target Model?, text, lifetime) tells every client.
-- Zombie maps only (Main.server).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Ping = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PingConfig"))
local C, L = Ping.config, Ping.logic

local PingService = {}

local limits: { [Player]: any } = {}
local show: RemoteEvent? = nil

local function finite(v: Vector3): boolean
	return v.X == v.X
		and v.Y == v.Y
		and v.Z == v.Z
		and math.abs(v.X) < 1e6
		and math.abs(v.Y) < 1e6
		and math.abs(v.Z) < 1e6
end

-- the zombie model `inst` belongs to (a model directly under Workspace.Zombies), or nil
local function zombieOf(inst: Instance): Model?
	local zombies = Workspace:FindFirstChild("Zombies")
	if zombies == nil then
		return nil
	end
	local cur: Instance? = inst
	while cur and cur.Parent and cur.Parent ~= zombies do
		cur = cur.Parent
	end
	if cur and cur.Parent == zombies and cur:IsA("Model") and cur:GetAttribute("Dead") ~= true then
		return cur
	end
	return nil
end

-- the nearest prompt on the hit part or its small model (stops at big containers like the map itself)
local function promptOf(inst: Instance): ProximityPrompt?
	local cur: Instance? = inst
	for _ = 1, 3 do
		if cur == nil or cur == Workspace or cur:IsA("Folder") then
			return nil
		end
		if #cur:GetDescendants() > 300 then
			return nil
		end
		local p = cur:FindFirstChildWhichIsA("ProximityPrompt", true)
		if p and p.Enabled then
			return p
		end
		cur = cur.Parent
	end
	return nil
end

local function onPing(player: Player, wish: any, point: any, hit: any)
	if wish ~= "auto" and wish ~= "help" then
		return
	end
	local state = player:GetAttribute("LifeState")
	if wish == "auto" and state ~= nil and state ~= "Alive" then
		return -- downed players can still call for help
	end
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if head == nil or root == nil or not head:IsA("BasePart") or not root:IsA("BasePart") then
		return
	end
	local limit = limits[player]
	if limit == nil then
		limit = L.newLimit()
		limits[player] = limit
	end
	if not L.allow(limit, os.clock()) then
		return
	end
	local kind, position, target, label = "help", root.Position + Vector3.new(0, 3, 0), nil :: Model?, ""
	if wish == "auto" then
		if typeof(point) ~= "Vector3" or not finite(point) then
			return
		end
		if (point - head.Position).Magnitude > C.MAX_RANGE + C.ORIGIN_SLACK then
			return
		end
		local zombie: Model? = nil
		local prompt: ProximityPrompt? = nil
		if typeof(hit) == "Instance" and hit:IsA("BasePart") and hit:IsDescendantOf(Workspace) then
			local near = (hit.Position - point).Magnitude <= hit.Size.Magnitude / 2 + 3
			if near then
				zombie = zombieOf(hit)
				if zombie == nil then
					prompt = promptOf(hit)
				end
			end
		end
		kind = L.kind(wish, zombie ~= nil, prompt ~= nil)
		position = point
		target = zombie
		if prompt then
			label = L.label(if prompt.ObjectText ~= "" then prompt.ObjectText else prompt.ActionText)
		end
	end
	local remote = show
	if remote then
		remote:FireAllClients(player.Name, kind, position, target, L.text(kind, label), L.lifetime(kind))
	end
end

function PingService.init()
	local folder = Instance.new("Folder")
	folder.Name = C.REMOTES_FOLDER
	local ping = Instance.new("RemoteEvent")
	ping.Name = "Ping"
	ping.Parent = folder
	local s = Instance.new("RemoteEvent")
	s.Name = "Show"
	s.Parent = folder
	show = s
	folder.Parent = ReplicatedStorage
	ping.OnServerEvent:Connect(onPing)
	Players.PlayerRemoving:Connect(function(p: Player)
		limits[p] = nil
	end)
end

function PingService.start() end

return PingService
