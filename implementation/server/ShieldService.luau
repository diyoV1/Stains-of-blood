--!strict
-- ShieldService (server, gap step 14, owner go 2026-12-05): the buildable Coffin Lid shield (ShieldConfig for rules).
--   * InteractSlot Kind "part" (ItemId shield_part_1..3): a part lies there; "Pick up" adds it to the team's parts
--     (GameState.ShieldParts). Kind "bench": the build bench. With all 3 parts, hold "Build" there once; after that
--     every player without a shield can "Take" one (free).
--   * The lid is worn on the back (welded to the torso). Zombie hits from behind are taken by the lid
--     (PlayerStateService.addDamageFilter + ShieldConfig.logic): Player attribute ShieldHealth counts down; at 0 it
--     breaks and comes off. Kept through going down and respawning; a new game takes everything back.
-- A hit counts as a zombie hit when the player's HitFromCount went up (ZombieAIService sets HitFrom just before the
-- damage), so trap shocks and other damage are never blocked.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PhoneConfig = require(Shared:WaitForChild("PhoneConfig"))
local Shield = require(Shared:WaitForChild("ShieldConfig"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local InteractionService = require(script.Parent:WaitForChild("InteractionService"))
local PlayerStateService = require(script.Parent:WaitForChild("PlayerStateService"))

local C = Shield.config
local L = Shield.logic

local ShieldService = {}

type Piece = { model: Model, prompt: ProximityPrompt, anchor: BasePart }
local pieces: { Piece } = {}
local bench: { anchor: BasePart, prompt: ProximityPrompt, label: TextLabel, lid: Model }? = nil
local found = 0
local built = false
local lastHitCount: { [Player]: number } = {}

local WOOD = Color3.fromRGB(70, 44, 30)
local DARK_WOOD = Color3.fromRGB(45, 28, 20)
local IRON = Color3.fromRGB(60, 58, 56)
local LEATHER = Color3.fromRGB(96, 58, 34)

-- Owner 2026-12-06 ("after getting it nothing happens"): every step now says so on screen (NoticeToast attribute).
local noticeN = 0
local function notice(player: Player?, text: string)
	noticeN += 1
	local list = if player then { player } else Players:GetPlayers()
	for _, p in list do
		p:SetAttribute("NoticeToast", text .. "|" .. noticeN)
	end
end

local function gameState(): Instance?
	return ReplicatedStorage:FindFirstChild("GameState")
end

-- Tracker phone (D-104 + mission pick, owner 2026-12-06): parts while lying there, then the bench until it is built.
local function trackable(p: BasePart, label: string, active: boolean)
	p:SetAttribute(PhoneConfig.LABEL_ATTR, label)
	p:SetAttribute(PhoneConfig.PRIORITY_ATTR, 3)
	p:SetAttribute(PhoneConfig.ACTIVE_ATTR, active)
	p:SetAttribute(PhoneConfig.MISSION_ATTR, C.DISPLAY_NAME)
	if not CollectionService:HasTag(p, PhoneConfig.TAG) then
		CollectionService:AddTag(p, PhoneConfig.TAG)
	end
end

local function publish()
	local s = gameState()
	if s then
		s:SetAttribute(C.PARTS_ATTRIBUTE, found)
		s:SetAttribute(C.BUILT_ATTRIBUTE, built)
	end
	for _, piece in pieces do
		trackable(piece.anchor, piece.prompt.ObjectText, piece.prompt.Enabled)
	end
	if bench then
		trackable(bench.anchor, "Build " .. C.DISPLAY_NAME, found >= C.PARTS_NEEDED and not built)
	end
	if bench then
		local b = bench
		b.lid:PivotTo(
			b.anchor.CFrame * CFrame.new(0, b.anchor.Size.Y / 2 + 0.2, 0) * CFrame.Angles(math.rad(-90), 0, 0)
		)
		for _, d in b.lid:GetDescendants() do
			if d:IsA("BasePart") then
				d.Transparency = if built then 0 else 1
			end
		end
		if built then
			b.label.Text = C.DISPLAY_NAME .. "  ready"
			b.prompt.ActionText = "Take " .. C.DISPLAY_NAME
			b.prompt.ObjectText = "Shield, free"
			b.prompt.HoldDuration = 0.3
			b.prompt.Enabled = true
		else
			b.label.Text = string.format("%s  %d / %d parts", C.DISPLAY_NAME, found, C.PARTS_NEEDED)
			b.prompt.ActionText = "Build " .. C.DISPLAY_NAME
			b.prompt.ObjectText = if found >= C.PARTS_NEEDED
				then "All parts found"
				else string.format("Needs %d more part(s)", C.PARTS_NEEDED - found)
			b.prompt.HoldDuration = if found >= C.PARTS_NEEDED then C.BUILD_TIME else 0.2
			b.prompt.Enabled = true -- always visible: it tells you how many parts are missing
		end
	end
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	anchored: boolean
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = anchored
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = parent
	return p
end

-- The lid: a long six-sided board of dark planks with two iron bands, built around `cf` (lies in its X/Y plane).
local function buildLid(cf: CFrame, anchored: boolean): Model
	local m = Instance.new("Model")
	m.Name = "CoffinLid"
	local main = part(m, "Board", Vector3.new(1.7, 3.2, 0.18), cf, WOOD, Enum.Material.WoodPlanks, anchored)
	m.PrimaryPart = main
	part(m, "Top", Vector3.new(1.25, 0.7, 0.18), cf * CFrame.new(0, 1.9, 0), WOOD, Enum.Material.WoodPlanks, anchored)
	part(m, "Foot", Vector3.new(1.0, 0.5, 0.18), cf * CFrame.new(0, -1.85, 0), WOOD, Enum.Material.WoodPlanks, anchored)
	for _, y in { 0.9, -0.9 } do
		part(m, "Band", Vector3.new(1.75, 0.16, 0.22), cf * CFrame.new(0, y, 0), IRON, Enum.Material.Metal, anchored)
	end
	part(m, "Cross", Vector3.new(0.14, 1.2, 0.24), cf * CFrame.new(0, 0.3, 0), DARK_WOOD, Enum.Material.Wood, anchored)
	part(
		m,
		"CrossBar",
		Vector3.new(0.7, 0.14, 0.24),
		cf * CFrame.new(0, 0.55, 0),
		DARK_WOOD,
		Enum.Material.Wood,
		anchored
	)
	return m
end

local function removeWorn(player: Player)
	local c = player.Character
	local old = c and c:FindFirstChild("SoB_CoffinLid")
	if old then
		old:Destroy()
	end
end

local function wear(player: Player)
	removeWorn(player)
	local c = player.Character
	local torso = c and (c:FindFirstChild("UpperTorso") or c:FindFirstChild("Torso"))
	if torso == nil or not torso:IsA("BasePart") then
		return
	end
	local lid = buildLid(torso.CFrame * CFrame.new(0, -0.1, 0.75) * CFrame.Angles(0, 0, 0), false)
	lid.Name = "SoB_CoffinLid"
	lid:ScaleTo(0.8)
	for _, d in lid:GetDescendants() do
		if d:IsA("BasePart") then
			local w = Instance.new("WeldConstraint")
			w.Part0 = torso
			w.Part1 = d
			w.Parent = d
		end
	end
	lid.Parent = c
end

local function give(player: Player)
	player:SetAttribute(C.HEALTH_ATTRIBUTE, C.MAX_HEALTH)
	wear(player)
end

local function breakShield(player: Player)
	player:SetAttribute(C.HEALTH_ATTRIBUTE, nil)
	removeWorn(player)
end

-- Damage filter: zombie hits from behind go into the lid.
local function filter(player: Player, amount: number): number
	local count = player:GetAttribute("HitFromCount")
	local n = if type(count) == "number" then count else 0
	local fresh = n ~= (lastHitCount[player] or 0)
	lastHitCount[player] = n
	local health = player:GetAttribute(C.HEALTH_ATTRIBUTE)
	if not fresh or type(health) ~= "number" or health <= 0 then
		return amount
	end
	local from = player:GetAttribute("HitFrom")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if typeof(from) ~= "Vector3" or root == nil or not root:IsA("BasePart") then
		return amount
	end
	local look = root.CFrame.LookVector
	local to = (from :: Vector3) - root.Position
	if not L.blocks(look.X, look.Z, to.X, to.Z) then
		return amount
	end
	local after, through = L.absorb(health, amount)
	if after <= 0 then
		breakShield(player)
		print(string.format("[ShieldService] %s's %s broke", player.Name, C.DISPLAY_NAME))
	else
		player:SetAttribute(C.HEALTH_ATTRIBUTE, after)
	end
	return through
end

local function buildPiece(slot: any, anchor: BasePart)
	anchor.Transparency = 1
	local model = Instance.new("Model")
	model.Name = "ShieldPart_" .. tostring(slot.itemId)
	local cf = anchor.CFrame * CFrame.new(0, -anchor.Size.Y / 2, 0)
	if slot.itemId == "shield_part_1" then
		part(
			model,
			"Plank",
			Vector3.new(1.6, 0.2, 3),
			cf * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0.4, 0.08),
			WOOD,
			Enum.Material.WoodPlanks,
			true
		)
	elseif slot.itemId == "shield_part_2" then
		part(model, "Hinge", Vector3.new(0.9, 0.12, 0.5), cf * CFrame.new(0, 0.08, 0), IRON, Enum.Material.Metal, true)
		part(
			model,
			"Pin",
			Vector3.new(0.8, 0.16, 0.16),
			cf * CFrame.new(0, 0.18, 0) * CFrame.Angles(0, 0, math.rad(90)),
			IRON,
			Enum.Material.Metal,
			true
		).Shape =
			Enum.PartType.Cylinder
	else
		part(
			model,
			"Strap",
			Vector3.new(0.35, 0.06, 2.4),
			cf * CFrame.new(0, 0.05, 0),
			LEATHER,
			Enum.Material.Fabric,
			true
		)
		part(
			model,
			"Buckle",
			Vector3.new(0.45, 0.08, 0.3),
			cf * CFrame.new(0, 0.09, 0.9),
			IRON,
			Enum.Material.Metal,
			true
		)
	end
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 200, 120)
	glow.Range = 6
	glow.Brightness = 0.8
	glow.Parent = model:FindFirstChildWhichIsA("BasePart")
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = "Pick up"
	pp.ObjectText = (C.PART_NAMES :: any)[slot.itemId] or "Shield part"
	pp.KeyboardKeyCode = Enum.KeyCode.F
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.HoldDuration = 0.4
	pp.RequiresLineOfSight = false
	pp.MaxActivationDistance = EconomyConfig.PROMPT_DISTANCE
	pp.Parent = anchor
	model.Parent = anchor.Parent
	local piece: Piece = { model = model, prompt = pp, anchor = anchor }
	pp.Triggered:Connect(function(player: Player)
		if not pp.Enabled or PlayerStateService.getState(player) ~= "Alive" then
			return
		end
		if not InteractionService.canBuy(player, anchor, EconomyConfig.PROMPT_DISTANCE + 3) then
			return
		end
		pp.Enabled = false
		model.Parent = nil
		found = math.min(C.PARTS_NEEDED, found + 1)
		print(string.format("[ShieldService] %s found %s (%d/%d)", player.Name, pp.ObjectText, found, C.PARTS_NEEDED))
		if found >= C.PARTS_NEEDED then
			notice(nil, string.format("All %s parts found - build it at the bench", C.DISPLAY_NAME))
		else
			notice(
				nil,
				string.format("%s found (%d/%d) - %s part", pp.ObjectText, found, C.PARTS_NEEDED, C.DISPLAY_NAME)
			)
		end
		publish()
	end)
	table.insert(pieces, piece)
end

local function buildBench(anchor: BasePart)
	anchor.Transparency = 1
	local model = Instance.new("Model")
	model.Name = "BuildBench"
	local cf, size = anchor.CFrame, anchor.Size
	local top = part(
		model,
		"Top",
		Vector3.new(size.X, 0.3, size.Z),
		cf * CFrame.new(0, size.Y / 2 - 0.15, 0),
		DARK_WOOD,
		Enum.Material.Wood,
		true
	)
	top.CanCollide = true
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(
				model,
				"Leg",
				Vector3.new(0.3, size.Y - 0.3, 0.3),
				cf * CFrame.new(sx * (size.X / 2 - 0.3), -0.15, sz * (size.Z / 2 - 0.3)),
				DARK_WOOD,
				Enum.Material.Wood,
				true
			)
		end
	end
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(240, 36)
	sign.StudsOffset = Vector3.new(0, 2.2, 0)
	sign.MaxDistance = 40
	sign.AlwaysOnTop = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(235, 220, 200)
	label.TextStrokeTransparency = 0.3
	label.Parent = sign
	sign.Parent = top
	local lid = buildLid(cf, true)
	lid.Parent = model
	local pp = Instance.new("ProximityPrompt")
	pp.KeyboardKeyCode = Enum.KeyCode.F
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.RequiresLineOfSight = false
	pp.MaxActivationDistance = EconomyConfig.PROMPT_DISTANCE
	pp.Parent = top
	model.Parent = anchor.Parent
	bench = { anchor = anchor, prompt = pp, label = label, lid = lid }
	pp.Triggered:Connect(function(player: Player)
		if PlayerStateService.getState(player) ~= "Alive" then
			return
		end
		if not InteractionService.canBuy(player, anchor, EconomyConfig.PROMPT_DISTANCE + 3) then
			return
		end
		if not built then
			if found < C.PARTS_NEEDED then
				notice(
					player,
					string.format(
						"%s needs %d more part(s) - your phone shows where",
						C.DISPLAY_NAME,
						C.PARTS_NEEDED - found
					)
				)
				return
			end
			built = true
			notice(nil, string.format("%s built - take one at the bench", C.DISPLAY_NAME))
			print(string.format("[ShieldService] %s built the %s", player.Name, C.DISPLAY_NAME))
			publish()
			return
		end
		local h = player:GetAttribute(C.HEALTH_ATTRIBUTE)
		if type(h) == "number" and h > 0 then
			notice(player, "You already wear the " .. C.DISPLAY_NAME)
			return
		end
		give(player)
		notice(player, C.DISPLAY_NAME .. " on your back - it blocks hits from behind")
	end)
end

-- New game: parts back, bench empty, every lid off.
function ShieldService.resetGame()
	found = 0
	built = false
	for _, piece in pieces do
		piece.model.Parent = piece.anchor.Parent
		piece.prompt.Enabled = true
	end
	for _, p in Players:GetPlayers() do
		breakShield(p)
	end
	publish()
end

function ShieldService.init()
	for _, slot in MapMarkers.getInteractSlots() do
		local ref = slot.ref :: Instance?
		if ref and ref:IsA("BasePart") then
			if slot.kind == "part" then
				buildPiece(slot, ref)
			elseif slot.kind == "bench" and bench == nil then
				buildBench(ref)
			end
		end
	end
	PlayerStateService.addDamageFilter(filter)
	publish() -- labels the bench and puts the parts on the tracker phone
	print(string.format("[ShieldService] %d shield part(s), bench %s", #pieces, if bench then "yes" else "no"))
end

function ShieldService.start()
	local function hook(player: Player)
		player.CharacterAdded:Connect(function()
			task.wait(0.5)
			local h = player:GetAttribute(C.HEALTH_ATTRIBUTE)
			if type(h) == "number" and h > 0 then
				wear(player) -- keeps the lid through a respawn
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerAdded:Connect(hook)
	Players.PlayerRemoving:Connect(function(p)
		lastHitCount[p] = nil
	end)
	task.spawn(function()
		ReplicatedStorage:WaitForChild("GameState", 30)
		publish()
	end)
end

return ShieldService
