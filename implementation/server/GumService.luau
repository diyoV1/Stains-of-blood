--!strict
-- GumService (owner request 2026-12-04): the Hexball machine (our original take on a gum machine with perk-like effects).
--   * Every InteractSlot of Kind "gum" gets a machine (glass globe full of coloured balls on a cabinet) and a prompt.
--   * Each player has a pack of GumConfig.PACK_SIZE hexballs, chosen in the main menu (LOADOUT) and sent once on
--     GumRemotes.SetPack ({ string }); the server re-validates it (GumConfig.sanitizePack) and stores it in the Player
--     attribute GumPack. No pack sent = GumConfig.DEFAULT_PACK.
--   * Buying: price 500 / 1000 / 2000 within a round, 3 per round, reset each round (GumConfig.price). The machine hands
--     a random hexball from the pack (never the same one twice in a row) and its effect starts at once.
--   * Effects: instant (ammo refill, free perk, purge), timed in rounds (double points, +100 health, faster reload,
--     faster fire; through PerkService.setGumBoost and the GumPointMult attribute), until used (Second Chance:
--     PerkService.setExtraSelfRevive). All effects end on a new game.
-- Clients only ever send their pack and trigger the prompt; everything else is decided here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GumConfig = require(Shared:WaitForChild("GumConfig"))
local Config = require(Shared:WaitForChild("Config"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local WeaponService = require(script.Parent:WaitForChild("WeaponService"))
local PerkService = require(script.Parent:WaitForChild("PerkService"))
local PowerupService = require(script.Parent:WaitForChild("PowerupService"))
local PlayerStateService = require(script.Parent:WaitForChild("PlayerStateService"))

local GumService = {}

type Machine = { slotId: string, anchor: BasePart, cost: number, prompt: ProximityPrompt, tray: BasePart }

local machines: { Machine } = {}
local boughtThisRound: { [Player]: number } = {}
local lastGum: { [Player]: string } = {}
local lastBuy: { [Player]: number } = {}
local lastPackSet: { [Player]: number } = {}
local buyCounter: { [Player]: number } = {}
-- active timed gums: id -> rounds left (0 = until used)
local active: { [Player]: { [string]: number } } = {}
local rng = Random.new()

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function packOf(player: Player): { string }
	local raw = player:GetAttribute(GumConfig.PACK_ATTRIBUTE)
	if type(raw) == "string" then
		local list = string.split(raw, ",")
		local clean = GumConfig.sanitizePack(list)
		if clean then
			return clean
		end
	end
	return table.clone(GumConfig.DEFAULT_PACK) :: { string }
end

-- Recomputes the boosts from the active gums and publishes them.
local function refresh(player: Player)
	local a = active[player] or {}
	local reload, rate, health = 1, 1, 0
	if a.nimble_fingers then
		reload = GumConfig.RELOAD_MULT
	end
	if a.hair_trigger then
		rate = GumConfig.FIRE_RATE_MULT
	end
	if a.thick_skin then
		health = GumConfig.HEALTH_BONUS
	end
	PerkService.setGumBoost(player, { reload = reload, rate = rate, health = health })
	player:SetAttribute("GumPointMult", if a.blood_money then GumConfig.POINT_MULT else nil)
	local names: { string } = {}
	for id in a do
		table.insert(names, id)
	end
	table.sort(names)
	player:SetAttribute(GumConfig.ACTIVE_ATTRIBUTE, table.concat(names, ","))
end

local function applyGum(player: Player, id: string)
	local gum = GumConfig.get(id)
	if gum == nil then
		return
	end
	if id == "deep_pockets" then
		for weaponId in WeaponService.ownedIds(player) do
			WeaponService.refillAmmo(player, weaponId)
		end
	elseif id == "free_sample" then
		if PerkService.grantRandom(player, rng:NextNumber()) == nil then
			-- every perk already owned: fall back to an ammo refill so the buy is never wasted
			for weaponId in WeaponService.ownedIds(player) do
				WeaponService.refillAmmo(player, weaponId)
			end
		end
	elseif id == "last_rites" then
		PowerupService.triggerPurge()
	else
		local a = active[player] or {}
		a[id] = if gum.kind == "rounds" then gum.rounds else 0
		active[player] = a
		refresh(player)
	end
	buyCounter[player] = (buyCounter[player] or 0) + 1
	player:SetAttribute(GumConfig.LAST_ATTRIBUTE, id .. "|" .. tostring(buyCounter[player]))
end

local function dispense(m: Machine, id: string)
	local gum = GumConfig.get(id)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * 0.7
	ball.Material = Enum.Material.Neon
	ball.Color = if gum then rgb(gum.color) else Color3.new(1, 1, 1)
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CFrame = m.tray.CFrame * CFrame.new(0, 0.3, 0)
	ball.Parent = m.tray.Parent
	local up = TweenService:Create(
		ball,
		TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ CFrame = m.tray.CFrame * CFrame.new(0, 1.6, -0.6) }
	)
	up:Play()
	task.delay(1.6, function()
		ball:Destroy()
	end)
end

local function onBuy(m: Machine, player: Player)
	local now = os.clock()
	if now - (lastBuy[player] or -math.huge) < EconomyConfig.PURCHASE_MIN_INTERVAL then
		return
	end
	lastBuy[player] = now
	if PlayerStateService.getState(player) ~= "Alive" then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local reach = EconomyConfig.PROMPT_DISTANCE + EconomyConfig.PURCHASE_DISTANCE_SLACK + m.anchor.Size.Magnitude / 2
	if (root.Position - m.anchor.Position).Magnitude > reach then
		return
	end
	local bought = boughtThisRound[player] or 0
	local price = GumConfig.price(m.cost, bought)
	if price == nil then
		return -- sold out for this round
	end
	if not EconomyService.trySpend(player, price, "gum") then
		return
	end
	boughtThisRound[player] = bought + 1
	local id = GumConfig.pick(packOf(player), lastGum[player], rng:NextNumber())
	lastGum[player] = id
	dispense(m, id)
	applyGum(player, id)
	print(string.format("[GumService] %s got %s for %d", player.Name, id, price))
end

local function buildMachine(anchor: BasePart): BasePart
	local model = Instance.new("Model")
	model.Name = "HexballMachine"
	local cf = anchor.CFrame
	local size = anchor.Size
	local function part(
		name: string,
		s: Vector3,
		at: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = s
		p.CFrame = at
		p.Color = color
		p.Material = material
		p.Shape = shape or Enum.PartType.Block
		p.Parent = model
		return p
	end
	local baseH = size.Y * 0.45
	part(
		"Cabinet",
		Vector3.new(size.X * 0.8, baseH, size.Z * 0.8),
		cf * CFrame.new(0, -size.Y / 2 + baseH / 2, 0),
		Color3.fromRGB(60, 14, 18),
		Enum.Material.Wood
	)
	local d = math.min(size.X, size.Z) * 0.95
	local globeY = -size.Y / 2 + baseH + d / 2
	local globe = part(
		"Globe",
		Vector3.one * d,
		cf * CFrame.new(0, globeY, 0),
		Color3.fromRGB(200, 220, 255),
		Enum.Material.Glass,
		Enum.PartType.Ball
	)
	globe.Transparency = 0.6
	globe.CanCollide = false
	for i = 1, 14 do
		local g = GumConfig.GUMS[(i - 1) % #GumConfig.GUMS + 1]
		local a = i * 2.4
		local r = d * 0.28 * math.sqrt((i % 5 + 1) / 5)
		local ball = part(
			"Ball",
			Vector3.one * d * 0.2,
			cf * CFrame.new(math.cos(a) * r, globeY - d * 0.22 + (i % 3) * d * 0.09, math.sin(a) * r),
			rgb(g.color),
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		ball.CanCollide = false
	end
	part(
		"Cap",
		Vector3.new(d * 0.5, 0.4, d * 0.5),
		cf * CFrame.new(0, globeY + d / 2, 0),
		Color3.fromRGB(150, 120, 40),
		Enum.Material.Metal
	)
	local tray = part(
		"Tray",
		Vector3.new(size.X * 0.4, 0.3, 0.6),
		cf * CFrame.new(0, -size.Y / 2 + baseH * 0.55, -size.Z * 0.4 - 0.3),
		Color3.fromRGB(150, 120, 40),
		Enum.Material.Metal
	)
	local sign = part(
		"Sign",
		Vector3.new(size.X * 0.75, baseH * 0.3, 0.15),
		cf * CFrame.new(0, -size.Y / 2 + baseH * 0.78, -size.Z * 0.4 - 0.08),
		Color3.fromRGB(120, 20, 90),
		Enum.Material.Neon
	)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(220, 60, 170)
	light.Range = 12
	light.Brightness = 1.4
	light.Parent = globe
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Creepster
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 235, 245)
	label.Text = "HEXBALLS"
	label.Parent = gui
	gui.Parent = sign
	model.PrimaryPart = globe
	model.Parent = anchor.Parent
	anchor.Transparency = 1
	return tray
end

function GumService.init()
	local folder = ReplicatedStorage:FindFirstChild(GumConfig.REMOTES_FOLDER)
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = GumConfig.REMOTES_FOLDER
		folder.Parent = ReplicatedStorage
	end
	local setPack = Instance.new("RemoteEvent")
	setPack.Name = GumConfig.SET_PACK_REMOTE
	setPack.Parent = folder
	setPack.OnServerEvent:Connect(function(player: Player, pack: any)
		local now = os.clock()
		if now - (lastPackSet[player] or -math.huge) < 1 then
			return
		end
		lastPackSet[player] = now
		local clean = GumConfig.sanitizePack(pack)
		if clean then
			player:SetAttribute(GumConfig.PACK_ATTRIBUTE, table.concat(clean, ","))
		end
	end)

	for _, slot in MapMarkers.getInteractSlots() do
		if slot.kind ~= "gum" then
			continue
		end
		local anchor = slot.ref :: Instance?
		local cost = (Config :: any)[slot.costKey]
		if anchor == nil or not anchor:IsA("BasePart") or type(cost) ~= "number" then
			continue
		end
		local a = anchor :: BasePart
		local tray = buildMachine(a)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Buy Hexball"
		prompt.ObjectText = string.format("%d / %d / %d %s", cost, cost * 2, cost * 4, EconomyConfig.CURRENCY_NAME)
		prompt.KeyboardKeyCode = Enum.KeyCode.F
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = EconomyConfig.PROMPT_DISTANCE
		prompt.RequiresLineOfSight = false
		prompt.Parent = a
		local m: Machine = { slotId = slot.slotId, anchor = a, cost = cost, prompt = prompt, tray = tray }
		prompt.Triggered:Connect(function(player: Player)
			onBuy(m, player)
		end)
		table.insert(machines, m)
	end
	print(string.format("[GumService] %d hexball machine(s)", #machines))

	PerkService.setExtraSelfRevive(function(player: Player): number?
		local a = active[player]
		if a and a.second_chance ~= nil then
			a.second_chance = nil
			refresh(player)
			return GumConfig.SELF_REVIVE_TIME
		end
		return nil
	end)
end

function GumService.start()
	Players.PlayerRemoving:Connect(function(p: Player)
		boughtThisRound[p], lastGum[p], lastBuy[p], lastPackSet[p], active[p], buyCounter[p] =
			nil, nil, nil, nil, nil, nil
	end)
end

-- New round: buy counters reset, timed gums count down.
function GumService.onRoundStarted()
	table.clear(boughtThisRound)
	for player, a in active do
		local changed = false
		for id, left in a do
			if left > 0 then
				if left <= 1 then
					a[id] = nil
				else
					a[id] = left - 1
				end
				changed = true
			end
		end
		if changed and player.Parent then
			refresh(player)
		end
	end
end

-- New game: every effect ends.
function GumService.resetGame()
	table.clear(boughtThisRound)
	table.clear(lastGum)
	for player in active do
		active[player] = {}
		if player.Parent then
			refresh(player)
		end
	end
end

return GumService
