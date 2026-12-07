--!strict
-- LoreService (server, D-125): places this map's lore pieces (LoreConfig) and handles reading them.
--   * One piece per zone (zones sorted by id, so the same zone always holds the same piece), on the floor a little off
--     the zone centre: a note (paper), a tape (cassette) or a radio (small set), our own part shapes, with a soft glow.
--   * Prompt (hold F 0.3 s): Lore.Found (S->C, that player: id, isNew) shows it; the first time a player finds a piece it
--     is saved (ProfileService.markLore) and pays FIRST_XP. The client reads its saved list from Life_Lore.
-- Zombie maps only (Main.server). Map id from ReplicatedStorage.CurrentMap (MapSelect).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Lore = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LoreConfig"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))
local C, L = Lore.config, Lore.logic

local LoreService = {}

local found: RemoteEvent? = nil
local lastRead: { [Player]: number } = {}
local started = false

local function piece(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Parent = parent
	return p
end

local function floorAt(at: Vector3): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	local zombies = Workspace:FindFirstChild("Zombies")
	if zombies then
		table.insert(ignore, zombies)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(at, Vector3.new(0, -60, 0), params)
	return if hit then hit.Position else nil
end

local function build(entry: Lore.Entry, at: Vector3, yaw: number): Model
	local m = Instance.new("Model")
	m.Name = "SoB_Lore_" .. entry.id
	local base = CFrame.new(at) * CFrame.Angles(0, yaw, 0)
	local main: Part
	if entry.kind == "tape" then
		main = piece(
			m,
			"Tape",
			Vector3.new(0.9, 0.16, 0.6),
			base * CFrame.new(0, 0.08, 0),
			Color3.fromRGB(30, 28, 26),
			Enum.Material.SmoothPlastic
		)
		piece(
			m,
			"Label",
			Vector3.new(0.6, 0.02, 0.3),
			base * CFrame.new(0, 0.17, 0),
			Color3.fromRGB(220, 200, 160),
			Enum.Material.SmoothPlastic
		)
	elseif entry.kind == "radio" then
		main = piece(
			m,
			"Radio",
			Vector3.new(1, 0.7, 0.45),
			base * CFrame.new(0, 0.35, 0),
			Color3.fromRGB(70, 60, 48),
			Enum.Material.Metal
		)
		piece(
			m,
			"Antenna",
			Vector3.new(0.05, 1.2, 0.05),
			base * CFrame.new(0.38, 1.25, 0) * CFrame.Angles(0, 0, math.rad(-15)),
			Color3.fromRGB(40, 40, 40),
			Enum.Material.Metal
		)
		piece(
			m,
			"Dial",
			Vector3.new(0.22, 0.22, 0.04),
			base * CFrame.new(-0.25, 0.4, -0.24),
			Color3.fromRGB(255, 170, 70),
			Enum.Material.Neon
		)
	else
		main = piece(
			m,
			"Paper",
			Vector3.new(0.8, 0.03, 1.05),
			base * CFrame.new(0, 0.02, 0) * CFrame.Angles(0, math.rad(12), 0),
			Color3.fromRGB(226, 214, 186),
			Enum.Material.SmoothPlastic
		)
		piece(
			m,
			"Stain",
			Vector3.new(0.3, 0.032, 0.25),
			base * CFrame.new(0.15, 0.025, 0.2),
			Color3.fromRGB(110, 20, 18),
			Enum.Material.SmoothPlastic
		)
	end
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 210, 150)
	glow.Range = 6
	glow.Brightness = 0.7
	glow.Parent = main
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Rate = 2
	sparkle.Lifetime = NumberRange.new(0.8, 1.4)
	sparkle.Speed = NumberRange.new(0.2, 0.6)
	sparkle.Size = NumberSequence.new(0.18, 0)
	sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 220, 160))
	sparkle.LightEmission = 1
	sparkle.Parent = main
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = C.KIND_ACTION[entry.kind] or "Read"
	pp.ObjectText = entry.title
	pp.KeyboardKeyCode = Enum.KeyCode.F
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.HoldDuration = 0.3
	pp.RequiresLineOfSight = false
	pp.MaxActivationDistance = C.PROMPT_DISTANCE
	pp.Parent = main
	pp.Triggered:Connect(function(player: Player)
		local now = os.clock()
		if now - (lastRead[player] or -math.huge) < 0.5 then
			return
		end
		lastRead[player] = now
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if
			root == nil
			or not root:IsA("BasePart")
			or (root.Position - main.Position).Magnitude > C.PROMPT_DISTANCE + 4
		then
			return
		end
		local isNew = ProfileService.markLore(player, entry.bit)
		if isNew then
			ProfileService.addXp(player, C.FIRST_XP)
		end
		local r = found
		if r then
			r:FireClient(player, entry.id, isNew)
		end
	end)
	m.PrimaryPart = main
	return m
end

local function place()
	if not MapMarkers.hasMap() then
		return
	end
	local map = ReplicatedStorage:GetAttribute("CurrentMap")
	local entries = L.ofMap(map)
	if #entries == 0 then
		return
	end
	local zones = {}
	for _, z in MapMarkers.getZones() do
		if typeof(z.ref) == "Instance" and z.ref:IsA("BasePart") then
			table.insert(zones, z)
		end
	end
	table.sort(zones, function(a, b)
		return a.zoneId < b.zoneId
	end)
	if #zones == 0 then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "SoB_Lore"
	for i, entry in entries do
		local z = zones[(i - 1) % #zones + 1]
		local ref = z.ref :: BasePart
		-- spread pieces that share a zone; stay inside the volume
		local k = (i - 1) // #zones
		local off = Vector3.new(
			math.min(ref.Size.X * 0.3, 6) * (if k % 2 == 0 then 1 else -1),
			0,
			math.min(ref.Size.Z * 0.3, 6) * (if k < 2 then 0.5 else -0.5)
		)
		local top = (ref.CFrame * CFrame.new(off)).Position + Vector3.new(0, ref.Size.Y * 0.4, 0)
		local floor = floorAt(top)
		if floor then
			build(entry, floor, i * 1.3).Parent = folder
		end
	end
	folder.Parent = Workspace
end

function LoreService.init()
	local folder = Instance.new("Folder")
	folder.Name = C.REMOTES_FOLDER
	local f = Instance.new("RemoteEvent")
	f.Name = "Found"
	f.Parent = folder
	found = f
	folder.Parent = ReplicatedStorage
	Players.PlayerRemoving:Connect(function(p: Player)
		lastRead[p] = nil
	end)
end

function LoreService.start()
	if started then
		return
	end
	started = true
	place()
end

return LoreService
