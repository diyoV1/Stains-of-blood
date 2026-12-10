--!strict
-- InteractionService (server): buyable doors (D-023) and wall guns (D-025) (architecture/game-systems.md row, D-003).
-- Every Door marker (MapMarkers.getDoors) gets a server-created ProximityPrompt showing its price (Config[CostKey]).
-- On trigger the server re-checks everything (the prompt is only a hint):
--   alive character, distance to the door (+ slack), door still closed, rate limit, EconomyService.trySpend(cost).
-- Then: ZoneService.setFlag(flag, true) (zones behind it start spawning) and the door is hidden (no collision / query).
-- resetDoors() closes every door and clears its flag (RoundService.GameStarted, wired in Main.server).
-- Wall guns (D-025): every InteractSlot with Kind "wallbuy" gets a gun model on the wall and a prompt
--   "<gun>  <price> Blood  (ammo <ammo price>)". Not owned -> pay the price, WeaponService.giveWeapon (empty slot, else
--   replaces the equipped gun). Owned -> pay the ammo price (WeaponConfig.AMMO_COST_SHARE), refill; nothing is charged
--   when the ammo is already full. Same server checks as doors (alive, distance, rate limit).
-- Power (D-027): the InteractSlot with Kind "power" gets a "Turn on power" prompt (free). It sets the zone flag
--   POWER_FLAG and the GameState attribute PowerOn = true (presentation, perks). A door with RequiresFlag (e.g. the
--   Zone-7 blast door) cannot be bought until that flag is set. resetDoors() also turns the power off.
-- Perks are PerkService; box / upgrade slots have no service yet (D-027).

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local SoundConfig = require(Shared:WaitForChild("SoundConfig"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local EconomyLogic = require(Shared:WaitForChild("EconomyLogic"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local ArmoryConfig = require(Shared:WaitForChild("ArmoryConfig"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local WeaponService = require(script.Parent:WaitForChild("WeaponService"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type PartState = { part: BasePart, transparency: number, canCollide: boolean, canQuery: boolean }
type DoorState = {
	id: string,
	requiresFlag: string,
	flag: string,
	cost: number,
	anchor: BasePart,
	reach: number, -- studs: prompt distance + half the door's largest size + slack
	parts: { PartState },
	prompt: ProximityPrompt,
	open: boolean,
}

type WallBuy = {
	id: string,
	weaponId: string,
	cost: number,
	ammoCost: number,
	anchor: BasePart,
	reach: number,
	prompt: ProximityPrompt,
}

local economyLogic = EconomyLogic.new(EconomyConfig)

local InteractionService = {}
local wallBuys: { WallBuy } = {}
local initialised = false
local started = false
local doors: { DoorState } = {}
local lastPurchase: { [Player]: number } = {}
local connections: { RBXScriptConnection } = {}

local function collectParts(ref: Instance): { PartState }
	local list: { PartState } = {}
	local function add(p: Instance)
		if p:IsA("BasePart") then
			table.insert(
				list,
				{ part = p, transparency = p.Transparency, canCollide = p.CanCollide, canQuery = p.CanQuery }
			)
		end
	end
	add(ref)
	for _, d in ref:GetDescendants() do
		add(d)
	end
	return list
end

local function setOpen(door: DoorState, open: boolean)
	if open and not door.open and door.parts[1] then
		-- D-133: creak, from an invisible point (the door parts themselves vanish)
		local at = Instance.new("Attachment")
		at.Parent = Workspace.Terrain
		at.WorldPosition = door.parts[1].part.Position
		local s = Instance.new("Sound")
		s.SoundId = SoundConfig.MISC.DOOR_OPEN
		s.Volume = 1
		s.PlaybackSpeed = 0.8
		s.RollOffMaxDistance = 90
		s.Parent = at
		s:Play()
		Debris:AddItem(at, 6)
	end
	door.open = open
	for _, s in door.parts do
		s.part.Transparency = if open then 1 else s.transparency
		s.part.CanCollide = if open then false else s.canCollide
		s.part.CanQuery = if open then false else s.canQuery
	end
	door.prompt.Enabled = not open
	ZoneService.setFlag(door.flag, open)
end

local function alive(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil
	end
	if player:GetAttribute("LifeState") ~= nil and player:GetAttribute("LifeState") ~= "Alive" then
		return nil
	end
	return root
end

-- Rate limit + alive + distance, shared by every purchase. Returns true when the player may buy now.
local function mayBuy(player: Player, anchor: BasePart, reach: number): boolean
	local now = os.clock()
	if now - (lastPurchase[player] or -math.huge) < EconomyConfig.PURCHASE_MIN_INTERVAL then
		return false
	end
	lastPurchase[player] = now
	local root = alive(player)
	return root ~= nil and (root.Position - anchor.Position).Magnitude <= reach
end

-- D-041: the same purchase gate for the Reliquary / Blood Forge (ArmoryService).
function InteractionService.canBuy(player: Player, anchor: BasePart, reach: number): boolean
	return mayBuy(player, anchor, reach)
end

local function onTriggered(door: DoorState, player: Player)
	if door.requiresFlag ~= "" and not ZoneService.hasFlag(door.requiresFlag) then
		return -- e.g. the power is still off
	end
	if door.open or not mayBuy(player, door.anchor, door.reach) then
		return
	end
	if not EconomyService.trySpend(player, door.cost, "door:" .. door.id) then
		return -- not enough points (the prompt shows the price)
	end
	setOpen(door, true)
	print(string.format("[InteractionService] %s opened %s for %d", player.Name, door.id, door.cost))
end

local function onWallBuy(wall: WallBuy, player: Player)
	if not mayBuy(player, wall.anchor, wall.reach) or not WeaponService.hasWeapon(player) then
		return
	end
	-- D-041: holding the forged version of this wall gun buys forged ammo (ArmoryConfig.FORGED_AMMO_MULT x the price)
	local forgedId = WeaponConfig.forgedOf(wall.weaponId)
	if forgedId and WeaponService.slotOf(player, forgedId) ~= nil then
		if WeaponService.isAmmoFull(player, forgedId) then
			return
		end
		if EconomyService.trySpend(player, wall.ammoCost * ArmoryConfig.FORGED_AMMO_MULT, "ammo:" .. forgedId) then
			WeaponService.refillAmmo(player, forgedId)
		end
		return
	end
	if WeaponService.slotOf(player, wall.weaponId) ~= nil then
		if WeaponService.isAmmoFull(player, wall.weaponId) then
			return -- nothing to buy
		end
		if EconomyService.trySpend(player, wall.ammoCost, "ammo:" .. wall.weaponId) then
			WeaponService.refillAmmo(player, wall.weaponId)
		end
		return
	end
	if EconomyService.trySpend(player, wall.cost, "weapon:" .. wall.weaponId) then
		if not WeaponService.giveWeapon(player, wall.weaponId) then
			EconomyService.award(player, wall.cost, "refund") -- should not happen; never keep points for nothing
		end
	end
end

-- Gun model shown on the wall in front of the slot (presentation only).
local function mountDisplay(anchor: BasePart, weaponId: string)
	local model = WeaponModels.build(weaponId)
	model.Name = "WallGun"
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	-- side-on, a little in front of the slot face (front face = LookVector)
	model:PivotTo(anchor.CFrame * CFrame.new(0, 0, -anchor.Size.Z / 2 - 0.3) * CFrame.Angles(0, math.rad(90), 0))
	model.Parent = anchor
end

local function initWallBuys()
	for _, slot in MapMarkers.getInteractSlots() do
		if slot.kind ~= "wallbuy" then
			continue
		end
		local anchor = slot.ref :: Instance?
		local weaponId = slot.itemId
		local def = if weaponId then WeaponConfig.get(weaponId) else nil
		-- D-039: the price comes from the gun's rarity tier (WeaponConfig.RARITY). The map's cost key is only used for guns
		-- with no wall price (legendary = box only), e.g. the test arena's debug slots.
		local cost = if weaponId then WeaponConfig.priceOf(weaponId) else 0
		if cost <= 0 then
			cost = (Config :: any)[slot.costKey]
		end
		if anchor == nil or not anchor:IsA("BasePart") or def == nil or type(cost) ~= "number" or cost < 0 then
			warn(
				string.format(
					"[InteractionService] wall gun %s skipped (bad part, item %s or cost)",
					slot.slotId,
					tostring(weaponId)
				)
			)
			continue
		end
		local a = anchor :: BasePart
		local d = def :: WeaponConfig.WeaponDef
		local ammoCost = economyLogic.roundUpScore(cost * WeaponConfig.AMMO_COST_SHARE, 10)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "BuyPrompt"
		prompt.ActionText = "Buy"
		prompt.ObjectText =
			string.format("%s  %d %s  (ammo %d)", d.displayName, cost, EconomyConfig.CURRENCY_NAME, ammoCost)
		prompt.KeyboardKeyCode = Enum.KeyCode.F
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = EconomyConfig.PROMPT_DISTANCE
		prompt.Parent = a
		mountDisplay(a, d.id)
		table.insert(wallBuys, {
			id = slot.slotId,
			weaponId = d.id,
			cost = cost,
			ammoCost = ammoCost,
			anchor = a,
			reach = EconomyConfig.PROMPT_DISTANCE
				+ math.max(a.Size.X, a.Size.Y) / 2
				+ EconomyConfig.PURCHASE_DISTANCE_SLACK,
			prompt = prompt,
		})
	end
end

-- Power switch (D-027) ----------------------------------------------------------------------------------------
InteractionService.POWER_FLAG = "power_on"
local powerPrompts: { { prompt: ProximityPrompt, anchor: BasePart } } = {}

local function setPower(on: boolean)
	ZoneService.setFlag(InteractionService.POWER_FLAG, on)
	local folder = ReplicatedStorage:FindFirstChild("GameState")
	if folder then
		folder:SetAttribute("PowerOn", on)
	end
	for _, p in powerPrompts do
		p.prompt.Enabled = not on
	end
end

function InteractionService.isPowerOn(): boolean
	return ZoneService.hasFlag(InteractionService.POWER_FLAG)
end

local function initPower()
	for _, slot in MapMarkers.getInteractSlots() do
		local anchor = slot.ref :: Instance?
		if slot.kind == "power" and anchor and anchor:IsA("BasePart") then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "PowerPrompt"
			prompt.ActionText = "Turn on power"
			prompt.ObjectText = "Power"
			prompt.HoldDuration = 0.5
			prompt.RequiresLineOfSight = false
			prompt.MaxActivationDistance = EconomyConfig.PROMPT_DISTANCE
			prompt.KeyboardKeyCode = Enum.KeyCode.F
			prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
			prompt.Parent = anchor
			table.insert(powerPrompts, { prompt = prompt, anchor = anchor })
		end
	end
end

-- D-111 owner panel: every door open / the power on, for free.
function InteractionService.devOpenAll()
	for _, door in doors do
		if not door.open then
			setOpen(door, true)
		end
	end
end
function InteractionService.devPowerOn()
	if #powerPrompts > 0 then
		setPower(true)
	end
end

-- Closes every door, clears its flag and turns the power off (new game).
function InteractionService.resetDoors()
	for _, door in doors do
		if door.open then
			setOpen(door, false)
		end
	end
	if #powerPrompts > 0 then
		setPower(false)
	end
end

function InteractionService.init()
	if initialised then
		return
	end
	initialised = true
	initWallBuys()
	initPower()
	for _, record in MapMarkers.getDoors() do
		local ref = record.ref :: Instance?
		local cost = (Config :: any)[record.costKey]
		local anchor: BasePart? = nil
		if ref and ref:IsA("BasePart") then
			anchor = ref
		elseif ref and ref:IsA("Model") then
			anchor = ref.PrimaryPart or ref:FindFirstChildWhichIsA("BasePart", true)
		end
		if anchor == nil or type(cost) ~= "number" or cost < 0 then
			warn(
				string.format(
					"[InteractionService] door %s skipped (no part or no Config.%s)",
					record.doorId,
					record.costKey
				)
			)
			continue
		end
		local a = anchor :: BasePart
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "BuyPrompt"
		prompt.ActionText = "Open"
		prompt.ObjectText = string.format(
			"Door  %d %s%s",
			cost,
			EconomyConfig.CURRENCY_NAME,
			if record.requiresFlag == InteractionService.POWER_FLAG
				then "  (needs power)"
				elseif record.requiresFlag ~= "" then "  (locked)"
				else ""
		)
		prompt.KeyboardKeyCode = Enum.KeyCode.F
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = EconomyConfig.PROMPT_DISTANCE + math.max(a.Size.X, a.Size.Z) / 2
		prompt.Parent = a
		local size = a.Size
		table.insert(doors, {
			id = record.doorId,
			requiresFlag = record.requiresFlag,
			flag = record.flag,
			cost = cost,
			anchor = a,
			reach = EconomyConfig.PROMPT_DISTANCE
				+ math.max(size.X, size.Y, size.Z) / 2
				+ EconomyConfig.PURCHASE_DISTANCE_SLACK,
			parts = collectParts(ref :: Instance),
			prompt = prompt,
			open = false,
		})
	end
end

function InteractionService.getWallBuyCount(): number
	return #wallBuys
end

function InteractionService.start()
	assert(initialised, "[InteractionService] start() called before init()")
	if started then
		return
	end
	started = true
	for _, door in doors do
		table.insert(
			connections,
			door.prompt.Triggered:Connect(function(player: Player)
				onTriggered(door, player)
			end)
		)
	end
	for _, p in powerPrompts do
		table.insert(
			connections,
			p.prompt.Triggered:Connect(function(player: Player)
				if
					not InteractionService.isPowerOn() and mayBuy(player, p.anchor, EconomyConfig.PROMPT_DISTANCE + 6)
				then
					setPower(true)
					print("[InteractionService] power turned on by " .. player.Name)
				end
			end)
		)
	end
	for _, wall in wallBuys do
		table.insert(
			connections,
			wall.prompt.Triggered:Connect(function(player: Player)
				onWallBuy(wall, player)
			end)
		)
	end
	table.insert(
		connections,
		game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
			lastPurchase[player] = nil
		end)
	)
	print(string.format("[InteractionService] %d buyable door(s), %d wall gun(s)", #doors, #wallBuys))
end

-- Disconnects every listener (teardown / tests). Doors keep their current state.
function InteractionService.stop()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	started = false
end

return InteractionService
