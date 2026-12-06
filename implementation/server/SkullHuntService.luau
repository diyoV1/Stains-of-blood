--!strict
-- SkullHuntService (server, D-097): "The Watching Skulls" (SkullHuntConfig). At every game start it places COUNT small
-- skulls (hand-placed SecretSpot parts first, else high on a wall seen from the centre of different zones, the start
-- zone last). A validated shot that hits one (DamageService world-hit hook) breaks it: everyone gets a whisper line and
-- a red flash at the skull (ReplicatedStorage.SkullHuntFx: "whisper", text, position). The last one rewards every
-- player once per game: REWARD_POINTS and one random perk they do not have (PerkService.grantRandom).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SkullHuntConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkullHuntConfig"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))

local C = SkullHuntConfig
local L = SkullHuntConfig.logic

export type Deps = {
	award: (player: Player, amount: number, reason: string?) -> any,
	grantPerk: ((player: Player, r: number) -> string?)?,
}

local SkullHuntService = {}
local deps: Deps? = nil
local rng = Random.new()
local fx: RemoteEvent
local folder: Folder? = nil
local broken: { [number]: boolean } = {}
local rewarded = false

local function mapIgnore(): { Instance }
	local out: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(out, p.Character)
		end
	end
	local z = Workspace:FindFirstChild("Zombies")
	if z then
		table.insert(out, z)
	end
	if folder then
		table.insert(out, folder)
	end
	return out
end

local function params(): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.FilterDescendantsInstances = mapIgnore()
	return p
end

-- A spot on a wall seen from the zone part's centre: (position, outward normal) or nil.
local function wallSpot(zone: BasePart): (Vector3?, Vector3?)
	local rp = params()
	local down = Workspace:Raycast(zone.Position + Vector3.new(0, 2, 0), Vector3.new(0, -60, 0), rp)
	local floor = if down then down.Position else zone.Position - Vector3.new(0, zone.Size.Y / 2, 0)
	local start = rng:NextNumber(0, math.pi * 2)
	for k = 0, 15 do
		local a = start + k * (math.pi * 2 / 16)
		local from = floor + Vector3.new(0, L.height(rng:NextNumber()), 0)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local hit = Workspace:Raycast(from, dir * C.WALL_MAX, rp)
		if
			hit
			and hit.Distance >= C.WALL_MIN
			and math.abs(hit.Normal.Y) < 0.3
			and hit.Instance.CanCollide
			and hit.Instance.Transparency < 0.5
		then
			return hit.Position, hit.Normal
		end
	end
	return nil, nil
end

local function makeSkull(index: number, at: Vector3, normal: Vector3)
	local f = folder :: Folder
	local model = Instance.new("Model")
	model.Name = "WatchingSkull"
	local face = CFrame.lookAt(at + normal * (C.SIZE * 0.45), at + normal * 5)
	local skull = Instance.new("Part")
	skull.Name = "Skull"
	skull.Shape = Enum.PartType.Ball
	skull.Size = Vector3.one * C.SIZE
	skull.Color = Color3.fromRGB(214, 204, 180)
	skull.Material = Enum.Material.SmoothPlastic
	skull.CFrame = face
	skull.Parent = model
	local jaw = Instance.new("Part")
	jaw.Name = "Jaw"
	jaw.Size = Vector3.new(C.SIZE * 0.6, C.SIZE * 0.3, C.SIZE * 0.5)
	jaw.Color = skull.Color
	jaw.Material = Enum.Material.SmoothPlastic
	jaw.CFrame = face * CFrame.new(0, -C.SIZE * 0.42, -C.SIZE * 0.1)
	jaw.Parent = model
	for side = -1, 1, 2 do
		local eye = Instance.new("Part")
		eye.Name = "Eye"
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.one * C.SIZE * 0.2
		eye.Color = Color3.fromRGB(255, 30, 20)
		eye.Material = Enum.Material.Neon
		eye.CFrame = face * CFrame.new(side * C.SIZE * 0.18, C.SIZE * 0.05, -C.SIZE * 0.42)
		eye.Parent = model
	end
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 40, 30)
	glow.Range = 4
	glow.Brightness = 0.6
	glow.Parent = skull
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = true -- shots must find it
			d.CastShadow = false
			d:SetAttribute(C.TARGET_ATTRIBUTE, index)
		end
	end
	model.Parent = f
end

local function place()
	if folder then
		folder:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "SoB_Secrets"
	f.Parent = Workspace
	folder = f
	table.clear(broken)
	rewarded = false
	if not MapMarkers.hasMap() then
		return
	end
	local placed = 0
	-- hand-placed spots first
	local map = Workspace:FindFirstChild("Map")
	if map then
		for _, d in map:GetDescendants() do
			if placed < C.COUNT and d:IsA("BasePart") and d:GetAttribute(C.ATTRIBUTE) == true then
				placed += 1
				makeSkull(placed, d.Position, d.CFrame.LookVector)
			end
		end
	end
	-- then walls of different zones (start zone last)
	local others, starts = {}, {}
	for _, z in MapMarkers.getZones() do
		local ref = z.ref
		if typeof(ref) == "Instance" and ref:IsA("BasePart") then
			table.insert(if z.isStartZone then starts else others, ref)
		end
	end
	for i = #others, 2, -1 do
		local j = rng:NextInteger(1, i)
		others[i], others[j] = others[j], others[i]
	end
	local order = others
	for _, s in starts do
		table.insert(order, s)
	end
	local tries = 0
	while placed < C.COUNT and #order > 0 and tries < C.COUNT * 4 do
		tries += 1
		local zone = order[((tries - 1) % #order) + 1]
		local at, normal = wallSpot(zone)
		if at and normal then
			placed += 1
			makeSkull(placed, at, normal)
		end
	end
	if placed < C.COUNT then
		warn(string.format("[SkullHuntService] only %d of %d skulls placed", placed, C.COUNT))
	end
end

local function reward()
	if rewarded then
		return
	end
	rewarded = true
	local d = deps
	for _, p in Players:GetPlayers() do
		if d then
			d.award(p, C.REWARD_POINTS, "secret")
			if C.REWARD_PERK and d.grantPerk then
				d.grantPerk(p, rng:NextNumber())
			end
		end
	end
	fx:FireAllClients("reward", C.REWARD_LINE)
	print("[SkullHuntService] the Watching Skulls are broken: reward given")
end

-- DamageService world-hit hook.
function SkullHuntService.onWorldHit(player: Player, instance: Instance, position: Vector3)
	local f = folder
	if f == nil or not instance:IsDescendantOf(f) then
		return
	end
	local index = instance:GetAttribute(C.TARGET_ATTRIBUTE)
	if type(index) ~= "number" then
		return
	end
	local count, last = L.breakSkull(broken, index, C.COUNT)
	local model = instance:FindFirstAncestorOfClass("Model")
	if model then
		model:Destroy()
	end
	if last then
		fx:FireAllClients("whisper", "", position)
		reward()
	elseif count >= 1 then
		fx:FireAllClients("whisper", C.WHISPERS[math.min(count, #C.WHISPERS)], position)
	end
	print(string.format("[SkullHuntService] %s broke a skull (%d/%d)", player.Name, count, C.COUNT))
end

function SkullHuntService.resetGame()
	task.defer(place)
end

function SkullHuntService.setDeps(d: Deps)
	deps = d
end

function SkullHuntService.init()
	local old = ReplicatedStorage:FindFirstChild("SkullHuntFx")
	if old then
		old:Destroy()
	end
	local r = Instance.new("RemoteEvent")
	r.Name = "SkullHuntFx"
	r.Parent = ReplicatedStorage
	fx = r
end

function SkullHuntService.start()
	place()
end

return SkullHuntService
