--!strict
-- InteractionService (server): buyable doors (architecture/game-systems.md InteractionService row, D-003; doors only, D-023).
-- Every Door marker (MapMarkers.getDoors) gets a server-created ProximityPrompt showing its price (Config[CostKey]).
-- On trigger the server re-checks everything (the prompt is only a hint):
--   alive character, distance to the door (+ slack), door still closed, rate limit, EconomyService.trySpend(cost).
-- Then: ZoneService.setFlag(flag, true) (zones behind it start spawning) and the door is hidden (no collision / query).
-- resetDoors() closes every door and clears its flag (RoundService.GameStarted, wired in Main.server).
-- Wall-buys, traps and the rest come later.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type PartState = { part: BasePart, transparency: number, canCollide: boolean, canQuery: boolean }
type DoorState = {
	id: string,
	flag: string,
	cost: number,
	anchor: BasePart,
	reach: number, -- studs: prompt distance + half the door's largest size + slack
	parts: { PartState },
	prompt: ProximityPrompt,
	open: boolean,
}

local InteractionService = {}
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

local function onTriggered(door: DoorState, player: Player)
	if door.open then
		return
	end
	local now = os.clock()
	if now - (lastPurchase[player] or -math.huge) < EconomyConfig.PURCHASE_MIN_INTERVAL then
		return
	end
	lastPurchase[player] = now
	local root = alive(player)
	if root == nil or (root.Position - door.anchor.Position).Magnitude > door.reach then
		return
	end
	if not EconomyService.trySpend(player, door.cost, "door:" .. door.id) then
		return -- not enough points (the prompt shows the price)
	end
	setOpen(door, true)
	print(string.format("[InteractionService] %s opened %s for %d", player.Name, door.id, door.cost))
end

-- Closes every door and clears its flag (new game).
function InteractionService.resetDoors()
	for _, door in doors do
		if door.open then
			setOpen(door, false)
		end
	end
end

function InteractionService.init()
	if initialised then
		return
	end
	initialised = true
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
		prompt.ObjectText = string.format("Door  %d %s", cost, EconomyConfig.CURRENCY_NAME)
		prompt.KeyboardKeyCode = Enum.KeyCode.F
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = EconomyConfig.PROMPT_DISTANCE + math.max(a.Size.X, a.Size.Z) / 2
		prompt.Parent = a
		local size = a.Size
		table.insert(doors, {
			id = record.doorId,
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
	table.insert(
		connections,
		game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
			lastPurchase[player] = nil
		end)
	)
	print(string.format("[InteractionService] %d buyable door(s)", #doors))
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
