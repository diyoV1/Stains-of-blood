--!strict
-- PerkService (server): perk machines and perk effects (D-028). Research: research/zombies/perks.md.
--   * Every InteractSlot with Kind "perk" (ItemId = perk id, CostKey = price) gets a machine (a coloured block built on
--     the slot) and a "Buy" prompt. Server checks: alive, distance, rate limit, power (if PerkConfig.REQUIRE_POWER),
--     not owned, under the 4-perk limit, solo Second Wind bought fewer than 3 times; then spends the price.
--   * Effects (Player attributes, server written; the weapon code and HUD read them):
--       Iron Vial    Humanoid.MaxHealth = 100 + 100
--       Second Wind  ReviveTimeMult 0.5 (reviving others, client-side prompt time); solo: self-revive once when downed
--       Quickhands   ReloadMult 0.5
--       Twin Fang    FireRateMult 1.33
--     Perks = "id,id" (HUD).
--   * All perks are lost when the player goes down (PlayerStateService.Downed), and on a fresh character.
-- Base max health 100 = `player_base_health` [DECOMP] (last-stand.md) = Roblox's default.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local PerkConfig = require(Shared:WaitForChild("PerkConfig"))
local PerkLogic = require(Shared:WaitForChild("PerkLogic"))
local PerkExtraConfig = require(Shared:WaitForChild("PerkExtraConfig"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local PlayerStateService = require(script.Parent:WaitForChild("PlayerStateService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

local BASE_HEALTH = 100 -- `player_base_health` — [DECOMP] STRONGLY SUPPORTED

type Machine = {
	slotId: string,
	perkId: string,
	cost: number,
	anchor: BasePart,
	prompt: ProximityPrompt,
	model: Model,
	spinning: boolean?, -- Bone Dice (D-087): bottles cycling
	offer: { player: Player, perkId: string, token: number }?, -- Bone Dice: perk waiting to be taken
}

-- D-087 Bone Dice (random perk machine): a slot with ItemId "perk_random" (perks-extra.md)
local DICE_DEF: PerkConfig.PerkDef = {
	id = PerkExtraConfig.DICE_PERK_ID,
	displayName = "Bone Dice",
	short = "BD",
	color = { 222, 206, 170 },
	symbol = "⚄",
}
local function defOf(perkId: string): PerkConfig.PerkDef?
	return if perkId == PerkExtraConfig.DICE_PERK_ID then DICE_DEF else PerkConfig.PERKS[perkId]
end

local PerkService = {}
local initialised = false
local started = false
local machines: { Machine } = {}
local owned: { [Player]: { string } } = {}
local soloRevivesBought = 0
local lastBuy: { [Player]: number } = {}
local connections: { RBXScriptConnection } = {}

local function isSolo(): boolean
	return #Players:GetPlayers() == 1
end

-- 2026-12-04 Hexball gums (GumService): extra multipliers / health stacked on top of the perks, per player.
export type GumBoost = { reload: number, rate: number, health: number }
local gumBoost: { [Player]: GumBoost } = {}
local extraSelfRevive: ((player: Player) -> number?)? = nil

-- Gap step 9: WeaponService.setSlotLimit (wired in Main), told the gun limit whenever perks change.
local slotLimitHook: ((player: Player, limit: number) -> ())? = nil
function PerkService.setSlotLimitHook(fn: ((player: Player, limit: number) -> ())?)
	slotLimitHook = fn
end

local function apply(player: Player)
	local perks = owned[player] or {}
	local bonus, reload, rate, revive = PerkLogic.effects(perks, PerkConfig)
	local gb = gumBoost[player]
	if gb then
		bonus += gb.health
		reload *= gb.reload
		rate *= gb.rate
	end
	player:SetAttribute("Perks", PerkLogic.encode(perks))
	player:SetAttribute("ReloadMult", reload)
	player:SetAttribute("FireRateMult", rate)
	player:SetAttribute("ReviveTimeMult", revive)
	-- gap step 9: Long Stride (multiplies on top of MoveSpeedMult / MoveStaminaMult, which the adrenaline shot owns)
	local stride = table.find(perks, "perk_stamina") ~= nil
	player:SetAttribute("PerkSpeedMult", if stride then PerkConfig.STAMINA_SPEED_MULT else nil)
	player:SetAttribute("PerkStaminaMult", if stride then PerkConfig.STAMINA_POOL_MULT else nil)
	local limit = if table.find(perks, "perk_thirdgun") then PerkConfig.THIRD_GUN_SLOTS else 2
	if slotLimitHook then
		slotLimitHook(player, limit)
	else
		player:SetAttribute("SlotLimit", limit)
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local newMax = BASE_HEALTH + bonus
		local gained = newMax - humanoid.MaxHealth
		humanoid.MaxHealth = newMax
		-- [HYPOTHESIS] the extra health is granted at once; losing it clamps current health
		humanoid.Health = math.clamp(humanoid.Health + math.max(0, gained), 0, newMax)
	end
end

-- D-087: called when a player goes down, before their perks are removed.
local downedHook: ((player: Player) -> ())? = nil
function PerkService.setDownedHook(fn: ((player: Player) -> ())?)
	downedHook = fn
end

function PerkService.hasPerk(player: Player, perkId: string): boolean
	return table.find(owned[player] or {}, perkId) ~= nil
end

function PerkService.clear(player: Player)
	owned[player] = {}
	if player.Parent then
		apply(player)
	end
end

-- New game: every player loses their perks and the solo Second Wind counter restarts.
function PerkService.resetGame()
	soloRevivesBought = 0
	for _, player in Players:GetPlayers() do
		PerkService.clear(player)
	end
end

-- Gap step 10: perks need power, only on maps with a power switch.
local mapHasPower = false
local function powered(): boolean
	return not (PerkConfig.REQUIRE_POWER and mapHasPower) or ZoneService.hasFlag("power_on")
end

local function price(m: Machine): number
	return PerkLogic.price(m.perkId, m.cost, isSolo(), PerkConfig.REVIVE_SOLO_COST)
end

local function refreshPrompts()
	for _, m in machines do
		local def = defOf(m.perkId) :: PerkConfig.PerkDef
		if m.spinning or m.offer then
			continue -- Bone Dice shows its own text while busy
		end
		local on = powered()
		m.prompt.ObjectText = if on
			then string.format("%s  %d %s", def.displayName, price(m), EconomyConfig.CURRENCY_NAME)
			else def.displayName .. "  (needs power)"
		m.prompt.ActionText = if on then "Buy" else "No power"
		-- power-on feedback: the panel lights up (dark glass while off)
		local panel = m.model:FindFirstChild("Panel")
		if panel and panel:IsA("BasePart") then
			panel.Material = if on then Enum.Material.Neon else Enum.Material.Glass
			panel.Transparency = if on then 0 else 0.35
			local light = panel:FindFirstChildOfClass("PointLight")
			if light then
				light.Enabled = on
			end
		end
	end
end

-- Perks this player could get right now (inside the limit, not owned, solo-revive cap respected).
local function candidatesFor(player: Player): { string }
	local perks = owned[player] or {}
	local out: { string } = {}
	for id in PerkConfig.PERKS :: any do
		if
			PerkLogic.refusal(id, perks, PerkConfig.LIMIT, isSolo(), soloRevivesBought, PerkConfig.REVIVE_SOLO_MAX)
			== nil
		then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

local function givePerk(player: Player, perkId: string)
	local perks = owned[player] or {}
	if table.find(perks, perkId) then
		return
	end
	if perkId == "perk_revive" and isSolo() then
		soloRevivesBought += 1
	end
	table.insert(perks, perkId)
	owned[player] = perks
	apply(player)
end

-- Bone Dice: pay, 4 s of cycling, then the offered perk can be taken for 10 s by the buyer
-- (`_zm_perk_random.gsc :: machine_think`, [DECOMP]). One spot per map, so it never moves.
local diceToken = 0
local function onDice(m: Machine, player: Player)
	local offer = m.offer
	if offer then
		if offer.player == player then
			m.offer = nil
			if table.find(candidatesFor(player), offer.perkId) then
				givePerk(player, offer.perkId)
				print(string.format("[PerkService] %s took %s from the Bone Dice", player.Name, offer.perkId))
			end
			refreshPrompts()
		end
		return
	end
	if m.spinning or #candidatesFor(player) == 0 then
		return
	end
	if not EconomyService.trySpend(player, m.cost, "perk:random") then
		return
	end
	m.spinning = true
	m.prompt.ActionText = "..."
	m.prompt.ObjectText = "Bone Dice  rolling"
	task.delay(PerkExtraConfig.DICE_SPIN, function()
		m.spinning = false
		local order = candidatesFor(player)
		local rng = Random.new()
		for i = #order, 2, -1 do
			local j = rng:NextInteger(1, i)
			order[i], order[j] = order[j], order[i]
		end
		local perkId = PerkExtraConfig.logic.pickPerk(order, owned[player] or {})
		if perkId == nil or not player.Parent then
			EconomyService.award(player, m.cost, "perk:random_refund")
			refreshPrompts()
			return
		end
		diceToken += 1
		local token = diceToken
		m.offer = { player = player, perkId = perkId, token = token }
		local def = PerkConfig.PERKS[perkId]
		m.prompt.ActionText = "Take"
		m.prompt.ObjectText = string.format("%s (for %s)", def.displayName, player.DisplayName)
		task.delay(PerkExtraConfig.DICE_GRAB, function()
			local o = m.offer
			if o and o.token == token then
				m.offer = nil
				refreshPrompts()
			end
		end)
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
	if ((root :: BasePart).Position - m.anchor.Position).Magnitude > reach then
		return
	end
	if not powered() then
		return
	end
	if m.perkId == PerkExtraConfig.DICE_PERK_ID then
		onDice(m, player)
		return
	end
	local perks = owned[player] or {}
	local solo = isSolo()
	if
		PerkLogic.refusal(m.perkId, perks, PerkConfig.LIMIT, solo, soloRevivesBought, PerkConfig.REVIVE_SOLO_MAX)
		~= nil
	then
		return
	end
	if not EconomyService.trySpend(player, price(m), "perk:" .. m.perkId) then
		return
	end
	if m.perkId == "perk_revive" and solo then
		soloRevivesBought += 1
	end
	table.insert(perks, m.perkId)
	owned[player] = perks
	apply(player)
	print(string.format("[PerkService] %s bought %s", player.Name, m.perkId))
end

local function buildMachine(anchor: BasePart, def: PerkConfig.PerkDef): Model
	local model = Instance.new("Model")
	model.Name = "PerkMachine_" .. def.id
	local color = Color3.fromRGB(def.color[1], def.color[2], def.color[3])
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Anchored = true
	body.Size = anchor.Size
	body.CFrame = anchor.CFrame
	body.Color = Color3.fromRGB(40, 40, 44)
	body.Material = Enum.Material.Metal
	body.Parent = model
	local panel = Instance.new("Part")
	panel.Name = "Panel"
	panel.Anchored = true
	panel.CanCollide = false
	panel.Size = Vector3.new(anchor.Size.X * 0.7, anchor.Size.Y * 0.45, 0.2)
	panel.CFrame = anchor.CFrame * CFrame.new(0, anchor.Size.Y * 0.12, -anchor.Size.Z / 2 - 0.1)
	panel.Color = color
	panel.Material = Enum.Material.Neon
	panel.Parent = model
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 10
	light.Brightness = 1.2
	light.Parent = panel
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(20, 16, 14)
	label.Text = string.upper(def.displayName)
	label.Parent = gui
	gui.Parent = panel
	-- 2026-12-05 (owner: "a ball with a logo on it"): a glowing orb in the perk's colour floats and bobs above the
	-- machine, its symbol facing the players (our own symbols, PerkConfig.symbol).
	local orb = Instance.new("Part")
	orb.Name = "Orb"
	orb.Shape = Enum.PartType.Ball
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanQuery = false
	orb.CanTouch = false
	orb.CastShadow = false
	orb.Size = Vector3.one * 1.7
	orb.Material = Enum.Material.Glass
	orb.Color = color
	orb.Transparency = 0.2
	local top = anchor.CFrame * CFrame.new(0, anchor.Size.Y / 2 + 1.4, 0)
	orb.CFrame = top
	orb.Parent = model
	local core = Instance.new("PointLight")
	core.Color = color
	core.Range = 8
	core.Brightness = 1.5
	core.Parent = orb
	local sign = Instance.new("BillboardGui")
	sign.Name = "Symbol"
	sign.Size = UDim2.fromScale(1.5, 1.5)
	sign.LightInfluence = 0
	sign.MaxDistance = 80
	sign.Parent = orb
	local glyph = Instance.new("TextLabel")
	glyph.Size = UDim2.fromScale(1, 1)
	glyph.BackgroundTransparency = 1
	glyph.Font = Enum.Font.GothamBlack
	glyph.TextScaled = true
	glyph.TextColor3 = Color3.new(1, 1, 1)
	glyph.TextStrokeColor3 = color:Lerp(Color3.new(0, 0, 0), 0.6)
	glyph.TextStrokeTransparency = 0.2
	glyph.Text = def.symbol or def.short
	glyph.Parent = sign
	local ring = Instance.new("Part")
	ring.Name = "OrbRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Size = Vector3.new(0.08, 2.3, 2.3)
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.55
	ring.CFrame = top * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = model
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	TweenService:Create(orb, info, { CFrame = top * CFrame.new(0, 0.35, 0) }):Play()
	TweenService:Create(ring, TweenInfo.new(4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), {
		CFrame = top * CFrame.Angles(0, math.rad(180), 0) * CFrame.Angles(0, 0, math.rad(90)),
	}):Play()
	model.PrimaryPart = body
	model.Parent = anchor.Parent
	return model
end

-- Hexball gums: set (or clear with nil) a player's gum boost; perks are re-applied at once.
function PerkService.setGumBoost(player: Player, boost: GumBoost?)
	gumBoost[player] = boost
	if player.Parent then
		apply(player)
	end
end

-- Hexball "Free Sample": gives one random perk the player does not have (inside the perk limit, no solo-revive cap
-- bypass). Returns the perk id or nil when none can be given.
function PerkService.grantRandom(player: Player, r: number): string?
	local perks = owned[player] or {}
	local candidates = candidatesFor(player)
	if #candidates == 0 then
		return nil
	end
	local id = candidates[math.min(#candidates, math.floor(r * #candidates) + 1)]
	table.insert(perks, id)
	owned[player] = perks
	apply(player)
	return id
end

-- Hexball "Second Chance": a check asked first when a player goes down (returns a self-revive time to use, or nil).
function PerkService.setExtraSelfRevive(fn: ((player: Player) -> number?)?)
	extraSelfRevive = fn
end

-- Second Wind in solo: PlayerStateService asks this when the player goes down. Returns the self-revive time or nil.
function PerkService.selfReviveTime(player: Player): number?
	if extraSelfRevive then
		local t = extraSelfRevive(player)
		if t then
			return t
		end
	end
	if isSolo() and PerkService.hasPerk(player, "perk_revive") then
		return PerkConfig.SELF_REVIVE_TIME
	end
	return nil
end

function PerkService.init()
	if initialised then
		return
	end
	initialised = true
	for _, slot in MapMarkers.getInteractSlots() do
		if slot.kind ~= "perk" then
			continue
		end
		local anchor = slot.ref :: Instance?
		local perkId = slot.itemId or ""
		local def = defOf(perkId)
		local cost = (Config :: any)[slot.costKey]
		if anchor == nil or not anchor:IsA("BasePart") or def == nil or type(cost) ~= "number" then
			warn(string.format("[PerkService] perk slot %s skipped (bad part, perk '%s' or cost)", slot.slotId, perkId))
			continue
		end
		local a = anchor :: BasePart
		local model = buildMachine(a, def)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "PerkPrompt"
		prompt.ActionText = "Buy"
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = EconomyConfig.PROMPT_DISTANCE
		prompt.KeyboardKeyCode = Enum.KeyCode.F
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.Parent = a
		table.insert(
			machines,
			{ slotId = slot.slotId, perkId = perkId, cost = cost, anchor = a, prompt = prompt, model = model }
		)
	end
	for _, slot in MapMarkers.getInteractSlots() do
		if slot.kind == "power" then
			mapHasPower = true
		end
	end
	refreshPrompts()
	-- the power switch flips GameState.PowerOn (InteractionService): relight the machines
	task.spawn(function()
		local state = game:GetService("ReplicatedStorage"):WaitForChild("GameState", 30)
		if state then
			state:GetAttributeChangedSignal("PowerOn"):Connect(refreshPrompts)
		end
	end)
end

function PerkService.start()
	assert(initialised, "[PerkService] start() called before init()")
	if started then
		return
	end
	started = true
	for _, m in machines do
		table.insert(
			connections,
			m.prompt.Triggered:Connect(function(player: Player)
				onBuy(m, player)
			end)
		)
	end
	PlayerStateService.Downed.connect(function(player: Player)
		local hook = downedHook
		if hook then
			hook(player) -- D-087: Static Coil's down shock needs the perk still owned
		end
		if PerkConfig.LOSE_ON_DOWN then
			PerkService.clear(player)
		end
	end)
	local function track(player: Player)
		owned[player] = {}
		table.insert(
			connections,
			player.CharacterAdded:Connect(function()
				task.defer(PerkService.clear, player) -- fresh body, no perks (after the Humanoid exists)
			end)
		)
		refreshPrompts()
	end
	table.insert(connections, Players.PlayerAdded:Connect(track))
	for _, player in Players:GetPlayers() do
		track(player)
	end
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			owned[player] = nil
			lastBuy[player] = nil
			task.defer(refreshPrompts)
		end)
	)
	print(string.format("[PerkService] %d perk machine(s)", #machines))
end

-- Disconnects every listener (teardown / tests).
function PerkService.stop()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	started = false
end

return PerkService
