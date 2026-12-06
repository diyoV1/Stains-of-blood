--!strict
-- ArmoryService (server, D-041): the Reliquary (random weapon box) and the Blood Forge (weapon upgrade), on the map's
-- InteractSlot markers of kind "box" and "upgrade". Original names and looks; rules are [ROBLOX] HYPOTHESIS
-- (ArmoryConfig; BO3's box / upgrade rules are not researched yet).
--
-- Reliquary: one box spot is active per game (random). Pay Config[CostKey] -> the lid opens, guns spin above it for
--   BOX_CYCLE_TIME, then it settles on a weighted roll (ArmoryLogic.rollWeapon: rarity weights, never a gun you hold).
--   Only the buyer can take it within BOX_TAKE_TIME. From the BOX_MIN_ROLLS_BEFORE_MOVE-th roll at a spot, each roll may
--   instead turn up the ash idol: the price is refunded and the box reappears at another spot after BOX_MOVE_TIME.
-- Blood Forge: pay Config[CostKey] while holding a weapon that has a forged twin -> FORGE_TIME later (still alive, still
--   holding it) the held gun becomes "<id>_forged" with full ammo. Needs the power switch on maps that have one.
-- Every purchase goes through InteractionService.canBuy (rate limit + alive + distance) and EconomyService.trySpend.
-- Presentation (chest, lid, spinning guns, forge glow) is built here from primitive parts and replicates to clients.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArmoryConfig = require(Shared:WaitForChild("ArmoryConfig"))
local ArmoryLogic = require(Shared:WaitForChild("ArmoryLogic"))
local Config = require(Shared:WaitForChild("Config"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local InteractionService = require(script.Parent:WaitForChild("InteractionService"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local WeaponService = require(script.Parent:WaitForChild("WeaponService"))

local ArmoryService = {}

type Spot = { slotId: string, anchor: BasePart, cost: number }
type Box = {
	spots: { Spot },
	active: number,
	rollsHere: number,
	movedBefore: boolean, -- gap step 11: has the box left a spot this game (BO3 move table, fire-sale rule)
	busy: boolean,
	model: Model?,
	lid: BasePart?,
	prompt: ProximityPrompt?,
	token: number,
}

local initialised = false
local rng = Random.new()
local box: Box = {
	spots = {},
	active = 0,
	rollsHere = 0,
	movedBefore = false,
	busy = false,
	model = nil,
	lid = nil,
	prompt = nil,
	token = 0,
}
local candidates: { ArmoryLogic.Candidate } = {}
-- Gap step 8 (2026-12-05): non-gun box results (the Wailing Doll), registered by Main. Rolled with the guns by rarity.
export type ExtraItem = {
	rarity: string,
	displayName: string,
	build: () -> Model,
	canTake: (player: Player) -> boolean, -- false: not rolled for this player (already full)
	give: (player: Player) -> boolean,
}
local extras: { [string]: ExtraItem } = {}

-- Gap step 15 (2026-12-05): re-forging an already forged gun (RiteService, set by Main): price + what it does.
type RepackHook = { cost: number, apply: (player: Player, weaponId: string) -> string }
local repack: RepackHook? = nil
function ArmoryService.setRepackHook(hook: RepackHook?)
	repack = hook
end

function ArmoryService.addExtraItem(id: string, item: ExtraItem)
	if extras[id] == nil then
		table.insert(candidates, { id = id, rarity = item.rarity })
	end
	extras[id] = item
end
local forges: { { anchor: BasePart, cost: number, prompt: ProximityPrompt, busy: boolean, glow: PointLight } } = {}
local mapHasPower = false

local IRON = Color3.fromRGB(38, 36, 34)
local RAD = Color3.fromRGB(70, 235, 175)
local EMBER = Color3.fromRGB(255, 110, 40)

-- Gap step 11: Open Reliquary (fire sale) power-up. PowerupService tells us through a check set in Main.
local FIRE_SALE_COST = 10 -- `_zm_powerup_fire_sale.gsc` — [DECOMP] STRONGLY SUPPORTED
local fireSaleCheck: (() -> boolean)? = nil
function ArmoryService.setFireSaleCheck(fn: (() -> boolean)?)
	fireSaleCheck = fn
end
local function fireSaleActive(): boolean
	return fireSaleCheck ~= nil and fireSaleCheck()
end
-- True once the box has moved this game (fire sale only drops after that).
function ArmoryService.boxHasMoved(): boolean
	return box.movedBefore
end

local function rand01(): number
	return rng:NextNumber()
end

local function reach(anchor: BasePart): number
	return EconomyConfig.PROMPT_DISTANCE
		+ math.max(anchor.Size.X, anchor.Size.Z) / 2
		+ EconomyConfig.PURCHASE_DISTANCE_SLACK
end

local function part(
	model: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = name == "Body"
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function prompt(parent: Instance, action: string, object: string, hold: number): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.KeyboardKeyCode = Enum.KeyCode.F
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.HoldDuration = hold
	pp.RequiresLineOfSight = false
	pp.MaxActivationDistance = EconomyConfig.PROMPT_DISTANCE
	pp.Parent = parent
	return pp
end

local function anchoredCopy(weaponId: string): Model
	local extra = extras[weaponId]
	local m = if extra then extra.build() else WeaponModels.build(weaponId)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	return m
end

-- Reliquary ------------------------------------------------------------------------------------------------------

-- Ids the box must not give this player: guns they hold + extras they cannot take.
local function blockedFor(player: Player): { [string]: boolean }
	local blocked = table.clone(WeaponService.ownedIds(player))
	for id, item in extras do
		if not item.canTake(player) then
			blocked[id] = true
		end
	end
	return blocked
end

local function boxText(): string
	local spot = box.spots[box.active]
	if fireSaleActive() then
		return string.format("Reliquary  OPEN SALE %d %s", FIRE_SALE_COST, EconomyConfig.CURRENCY_NAME)
	end
	return string.format("Reliquary  %d %s", if spot then spot.cost else 0, EconomyConfig.CURRENCY_NAME)
end

-- Re-reads the price (the fire sale starts / ends).
function ArmoryService.refreshText()
	if box.prompt then
		box.prompt.ObjectText = boxText()
	end
end

local function buildBox(spot: Spot): Model
	local a = spot.anchor
	local base = a.CFrame * CFrame.new(0, -a.Size.Y / 2, 0)
	local model = Instance.new("Model")
	model.Name = "Reliquary"
	local body = part(
		model,
		"Body",
		Vector3.new(a.Size.X, 2.2, a.Size.Z),
		base * CFrame.new(0, 1.1, 0),
		IRON,
		Enum.Material.CorrodedMetal
	)
	model.PrimaryPart = body
	for _, x in { -1, 1 } do
		part(
			model,
			"Seam",
			Vector3.new(0.12, 2.25, a.Size.Z + 0.05),
			base * CFrame.new(x * a.Size.X * 0.3, 1.1, 0),
			RAD,
			Enum.Material.Neon
		)
	end
	local lid = part(
		model,
		"Lid",
		Vector3.new(a.Size.X + 0.2, 0.4, a.Size.Z + 0.2),
		base * CFrame.new(0, 2.4, 0),
		IRON,
		Enum.Material.DiamondPlate
	)
	local light = Instance.new("PointLight")
	light.Color = RAD
	light.Range = 10
	light.Brightness = 1.2
	light.Parent = body
	box.lid = lid
	box.prompt = prompt(body, "Open", boxText(), 0)
	model.Parent = a
	return model
end

local function placeBox(index: number)
	if box.model then
		box.model:Destroy()
		box.model = nil
	end
	box.active = index
	box.rollsHere = 0
	local spot = box.spots[index]
	if spot == nil then
		return
	end
	local model = buildBox(spot)
	box.model = model
	local pp = box.prompt :: ProximityPrompt
	pp.Triggered:Connect(function(player: Player)
		ArmoryService._onBoxTriggered(player)
	end)
end

-- A 3D sound at `at` (server-made, so every player hears it). Returns it so a loop can be stopped early.
local function sfx(at: BasePart?, id: string, volume: number, looped: boolean?, life: number?): Sound?
	if at == nil or id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.Looped = looped == true
	s.RollOffMaxDistance = 140
	s.TimePosition = SoundConfig.startOf(id)
	s.Parent = at
	s:Play()
	task.delay(life or 8, function()
		s:Destroy()
	end)
	return s
end

local function setLid(open: boolean)
	local lid = box.lid
	local spot = box.spots[box.active]
	if lid == nil or spot == nil then
		return
	end
	local a = spot.anchor
	local closed = a.CFrame * CFrame.new(0, -a.Size.Y / 2 + 2.4, 0)
	local goal = if open
		then closed * CFrame.new(0, 0.4, a.Size.Z / 2) * CFrame.Angles(math.rad(-100), 0, 0) * CFrame.new(
			0,
			0,
			-a.Size.Z / 2
		)
		else closed
	TweenService:Create(lid, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { CFrame = goal }):Play()
end

local function displayAt(weaponId: string?, height: number, spin: number): Model?
	local spot = box.spots[box.active]
	if spot == nil or box.model == nil then
		return nil
	end
	local m: Model
	if weaponId then
		m = anchoredCopy(weaponId)
	else
		-- ash idol: the box is leaving (original token)
		m = Instance.new("Model")
		local idol = part(
			m,
			"AshIdol",
			Vector3.new(0.9, 1.6, 0.9),
			CFrame.identity,
			Color3.fromRGB(30, 28, 28),
			Enum.Material.Slate
		)
		m.PrimaryPart = idol
		local fire = Instance.new("Fire")
		fire.Color = EMBER
		fire.SecondaryColor = Color3.fromRGB(40, 20, 10)
		fire.Size = 3
		fire.Parent = idol
	end
	m.Name = "Offer"
	local a = spot.anchor
	m:PivotTo(a.CFrame * CFrame.new(0, -a.Size.Y / 2 + 2.6 + height, 0) * CFrame.Angles(0, spin, 0))
	m.Parent = box.model
	return m
end

function ArmoryService._onBoxTriggered(player: Player)
	local spot = box.spots[box.active]
	local pp = box.prompt
	if box.busy or spot == nil or pp == nil then
		return
	end
	if
		not InteractionService.canBuy(player, spot.anchor, reach(spot.anchor)) or not WeaponService.hasWeapon(player)
	then
		return
	end
	-- gap step 11: BO3 move table; never moves while an Open Reliquary (fire sale) runs
	local leaving = not fireSaleActive()
		and #box.spots > 1
		and rand01() < ArmoryLogic.moveChance(box.rollsHere + 1, box.movedBefore)
	local result = if leaving
		then nil
		else ArmoryLogic.rollWeapon(candidates, ArmoryConfig.BOX_WEIGHTS, blockedFor(player), rand01)
	if not leaving and result == nil then
		return -- nothing left to roll for this player (holds everything): no charge
	end
	if not EconomyService.trySpend(player, if fireSaleActive() then FIRE_SALE_COST else spot.cost, "box") then
		return
	end
	box.busy = true
	box.token += 1
	local token = box.token
	box.rollsHere += 1
	pp.Enabled = false
	setLid(true)
	sfx(spot.anchor, SoundConfig.MISC.BOX_OPEN, 0.8)
	local jingle = sfx(spot.anchor, SoundConfig.MISC.BOX_JINGLE, 0.5, true, ArmoryConfig.BOX_CYCLE_TIME + 1)
	task.spawn(function()
		-- spin through random guns, slowing down
		local started = os.clock()
		local shown: Model? = nil
		local spin = 0
		while os.clock() - started < ArmoryConfig.BOX_CYCLE_TIME do
			local t = (os.clock() - started) / ArmoryConfig.BOX_CYCLE_TIME
			if shown then
				shown:Destroy()
			end
			spin += 0.6
			local c = candidates[rng:NextInteger(1, #candidates)]
			shown = displayAt(c.id, t * 1.5, spin)
			task.wait(ArmoryLogic.cycleInterval(t))
			if token ~= box.token then
				if shown then
					shown:Destroy()
				end
				return
			end
		end
		if shown then
			shown:Destroy()
		end
		if jingle then
			jingle:Stop()
		end
		local final = displayAt(result, 1.5, 0)
		if leaving then
			EconomyService.award(player, spot.cost, "box_refund")
			task.wait(3)
			if final then
				final:Destroy()
			end
			setLid(false)
			task.wait(0.6)
			if token ~= box.token then
				return
			end
			if box.model then
				box.model:Destroy()
				box.model = nil
			end
			sfx(spot.anchor, SoundConfig.MISC.BOX_MOVE, 0.9)
			print("[ArmoryService] the Reliquary leaves " .. spot.slotId)
			task.wait(ArmoryConfig.BOX_MOVE_TIME)
			if token ~= box.token then
				return
			end
			placeBox(ArmoryLogic.nextSpot(box.active, #box.spots, rand01))
			box.movedBefore = true
			box.busy = false
			return
		end
		-- offer the gun to the buyer only
		local offerId = result :: string
		local def = WeaponConfig.get(offerId)
		local take = prompt(
			if final and final.PrimaryPart then final.PrimaryPart else spot.anchor,
			"Take",
			if def then def.displayName elseif extras[offerId] then extras[offerId].displayName else offerId,
			0
		)
		local taken = false
		take.Triggered:Connect(function(who: Player)
			if who ~= player or taken then
				return
			end
			if not InteractionService.canBuy(who, spot.anchor, reach(spot.anchor)) then
				return
			end
			local extra = extras[offerId]
			taken = if extra then extra.give(who) else WeaponService.giveWeapon(who, offerId)
		end)
		local deadline = os.clock() + ArmoryConfig.BOX_TAKE_TIME
		while not taken and os.clock() < deadline and token == box.token do
			task.wait(0.1)
		end
		take:Destroy()
		if final then
			final:Destroy()
		end
		if token ~= box.token then
			return
		end
		setLid(false)
		task.wait(0.5)
		box.busy = false
		if box.prompt then
			box.prompt.Enabled = true
			box.prompt.ObjectText = boxText()
		end
	end)
end

-- New game: the box goes to a random spot.
function ArmoryService.resetBox()
	box.token += 1
	box.busy = false
	box.movedBefore = false
	if #box.spots > 0 then
		placeBox(rng:NextInteger(1, #box.spots))
	end
end

-- Blood Forge ----------------------------------------------------------------------------------------------------

local function powered(): boolean
	return not ArmoryConfig.FORGE_NEEDS_POWER or not mapHasPower or InteractionService.isPowerOn()
end

local function buildForge(anchor: BasePart, cost: number)
	local base = anchor.CFrame * CFrame.new(0, -anchor.Size.Y / 2, 0)
	local model = Instance.new("Model")
	model.Name = "BloodForge"
	local body = part(
		model,
		"Body",
		Vector3.new(anchor.Size.X, anchor.Size.Y * 0.7, anchor.Size.Z),
		base * CFrame.new(0, anchor.Size.Y * 0.35, 0),
		Color3.fromRGB(48, 30, 26),
		Enum.Material.CorrodedMetal
	)
	model.PrimaryPart = body
	local mouth = part(
		model,
		"Mouth",
		Vector3.new(anchor.Size.X * 0.5, anchor.Size.Y * 0.25, 0.2),
		base * CFrame.new(0, anchor.Size.Y * 0.35, -anchor.Size.Z / 2 - 0.05),
		Color3.fromRGB(120, 20, 10),
		Enum.Material.Neon
	)
	part(
		model,
		"Chimney",
		Vector3.new(1, anchor.Size.Y * 0.6, 1),
		base * CFrame.new(anchor.Size.X * 0.3, anchor.Size.Y * 0.95, 0),
		IRON,
		Enum.Material.Metal
	)
	local glow = Instance.new("PointLight")
	glow.Color = EMBER
	glow.Range = 12
	glow.Brightness = 0.6
	glow.Parent = mouth
	local pp = prompt(
		body,
		"Forge",
		string.format(
			"Blood Forge  %d %s  (forged gun: new rite %d)",
			cost,
			EconomyConfig.CURRENCY_NAME,
			if repack then (repack :: RepackHook).cost else 2500
		),
		0.4
	)
	model.Parent = anchor
	local entry = { anchor = anchor, cost = cost, prompt = pp, busy = false, glow = glow }
	table.insert(forges, entry)
	pp.Triggered:Connect(function(player: Player)
		if entry.busy or not powered() then
			return
		end
		if not InteractionService.canBuy(player, anchor, reach(anchor)) then
			return
		end
		local held = WeaponService.equippedId(player)
		local forgedId = if held then WeaponConfig.forgedOf(held) else nil
		local heldDef = if held then WeaponConfig.get(held) else nil
		local hook = repack
		if held and heldDef and (heldDef :: any).FORGED == true and hook then
			-- gap step 15: a forged gun gets a new rite
			if not EconomyService.trySpend(player, hook.cost, "reforge:" .. held) then
				return
			end
			entry.busy = true
			pp.Enabled = false
			glow.Brightness = 4
			mouth.Color = EMBER
			sfx(anchor, SoundConfig.MISC.FORGE_RUN, 0.7, true, ArmoryConfig.FORGE_TIME)
			task.delay(ArmoryConfig.FORGE_TIME, function()
				if player.Parent and WeaponService.equippedId(player) == held then
					local name = hook.apply(player, held)
					player:SetAttribute("RiteToast", name .. "|" .. tostring(os.clock()))
				elseif player.Parent then
					EconomyService.award(player, hook.cost, "forge_refund")
				end
				glow.Brightness = 0.6
				mouth.Color = Color3.fromRGB(120, 20, 10)
				entry.busy = false
				pp.Enabled = true
			end)
			return
		end
		if held == nil or not ArmoryLogic.canForge(forgedId) then
			return -- nothing to forge (forged already, or no twin): no charge
		end
		if not EconomyService.trySpend(player, cost, "forge:" .. (held :: string)) then
			return
		end
		entry.busy = true
		pp.Enabled = false
		glow.Brightness = 4
		mouth.Color = EMBER
		sfx(anchor, SoundConfig.MISC.FORGE_RUN, 0.7, true, ArmoryConfig.FORGE_TIME)
		task.delay(ArmoryConfig.FORGE_TIME, function()
			local ok = player.Parent ~= nil and WeaponService.replaceWeapon(player, held :: string, forgedId :: string)
			if not ok and player.Parent then
				EconomyService.award(player, cost, "forge_refund") -- dropped / swapped the gun meanwhile
			end
			glow.Brightness = 0.6
			mouth.Color = Color3.fromRGB(120, 20, 10)
			entry.busy = false
			pp.Enabled = true
		end)
	end)
end

-- Lifecycle ------------------------------------------------------------------------------------------------------

function ArmoryService.init()
	if initialised then
		return
	end
	initialised = true
	for _, id in WeaponConfig.ids() do
		local def = WeaponConfig.get(id)
		if def and not def.FORGED and string.sub(id, 1, 5) ~= "test_" then
			table.insert(candidates, { id = id, rarity = def.RARITY })
		end
	end
	for _, slot in MapMarkers.getInteractSlots() do
		local cost = (Config :: any)[slot.costKey]
		local anchor = slot.ref :: Instance?
		if slot.kind == "power" then
			mapHasPower = true
		end
		if anchor == nil or not anchor:IsA("BasePart") or type(cost) ~= "number" then
			continue
		end
		if slot.kind == "box" then
			table.insert(box.spots, { slotId = slot.slotId, anchor = anchor :: BasePart, cost = cost })
		elseif slot.kind == "upgrade" then
			buildForge(anchor :: BasePart, cost)
		end
	end
end

function ArmoryService.start()
	ArmoryService.resetBox()
	print(string.format("[ArmoryService] %d box spot(s), %d forge(s)", #box.spots, #forges))
end

return ArmoryService
