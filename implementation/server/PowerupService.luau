--!strict
-- PowerupService (server, D-043): zombie drops. Research: research/zombies/powerups.md; rules in PowerupLogic.
--   * Drop flag: every point EARNED this game (EconomyService.Changed, positive deltas) counts toward a team threshold
--     (players x start points + 2000, growing x1.14); crossing it arms the next kill to drop. 3 % of kills drop anyway.
--     At most 4 drops per round (cap reset by onRoundStarted, wired in Main). Only kills by a player can drop.
--   * A drop must land inside a zone volume (BO3 "player_volume"); otherwise it is cancelled and not counted.
--   * Pickup: any Alive player within GRAB_RADIUS. 15 s solid, then blinks, gone after 26.5 s.
--   * Effects (team-wide): Resupply (reserve refill), Purge (kills every non-boss zombie one by one, then +400 each),
--     Bounty (x2 points, 30 s), Deathtouch (any player damage kills a non-boss zombie, 30 s), Rebuild (every window
--     boarded, +200 each; only drops with 5+ windows torn down).
-- Presentation: GameState attributes PowerupEnd_<id> (server time, 0 = off) for HUD timers; PowerupRemotes.Grabbed
-- (RemoteEvent, all clients): (powerupId, grabberName, position). The pickup is a server-side glowing ball.
-- API: start/init, resetGame(), onRoundStarted(), dropAt(position, id?) (QuestService), isActive(id),
--      pointScalar(player), damageModifier(player, zombieId, damage) (hooks set by Main).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local PowerupConfig = require(Shared:WaitForChild("PowerupConfig"))
local PowerupLogic = require(Shared:WaitForChild("PowerupLogic"))
local GrenadeConfig = require(Shared:WaitForChild("GrenadeConfig"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local WeaponService = require(script.Parent:WaitForChild("WeaponService"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))

local SCAN = 0.1 -- s between pickup / timer checks — [ROBLOX]
local SPIN = 1.6 -- rad/s pickup spin — [ROBLOX] presentation
local BOB = 0.35 -- studs pickup bob — [ROBLOX] presentation

type Pickup = { id: string, part: Part, base: Vector3, born: number }

local PowerupService = {}
local initialised = false
local started = false
local rng = Random.new()
local dropState: PowerupLogic.DropState
local bag: PowerupLogic.Bag
local earnedTotal = 0
local pickups: { Pickup } = {}
local ends: { [string]: number } = {} -- timed power-up id -> server end time
local folder: Folder? = nil
local grabbedRemote: RemoteEvent
local zoneParts: { BasePart } = {}
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
floorParams.IgnoreWater = true

-- Hooks (Main): Rebuild needs the window service; it is optional (no map = no windows).
export type Hooks = {
	destroyedWindows: () -> number,
	rebuildAll: () -> (),
	boxHasMoved: (() -> boolean)?, -- gap step 11: Open Reliquary only drops after the box moved once
	fireSaleChanged: (() -> ())?, -- gap step 11: the box price text changes
}
local hooks: Hooks? = nil
function PowerupService.setHooks(h: Hooks?)
	hooks = h
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function shuffle(list: { string })
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
end

local function gameState(): Instance?
	return ReplicatedStorage:FindFirstChild("GameState")
end

local function publishEnd(id: string)
	local gs = gameState()
	if gs then
		gs:SetAttribute(PowerupConfig.END_ATTRIBUTE_PREFIX .. id, ends[id] or 0)
	end
end

local function aliveRoot(player: Player): BasePart?
	if player:GetAttribute("LifeState") ~= nil and player:GetAttribute("LifeState") ~= "Alive" then
		return nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil
	end
	return root
end

function PowerupService.isActive(id: string): boolean
	return (ends[id] or 0) > now()
end

-- EconomyService point scalar (Bounty).
function PowerupService.pointScalar(player: Player): number
	-- 2026-12-04: Hexball "Blood Money" (GumService writes Player attribute GumPointMult) stacks with Bounty
	local gum = player:GetAttribute("GumPointMult")
	local g = if type(gum) == "number" and gum > 0 and gum <= 4 then gum else 1
	return PowerupLogic.pointScalar(now(), ends.double_points or 0, PowerupConfig) * g
end

-- DamageService modifier (Deathtouch): any player damage becomes the zombie's remaining health (the boss is spared).
function PowerupService.damageModifier(_player: Player, zombieId: number, damage: number): number
	if not PowerupService.isActive("insta_kill") then
		return damage
	end
	local handle = NPCService.getHandle(zombieId)
	if PowerupConfig.INSTA_KILL_SPARES_BOSS and handle and handle.model:GetAttribute("Boss") then
		return damage
	end
	local health = NPCService.getHealth(zombieId)
	return if health then math.max(damage, health) else damage
end

-- Effects -----------------------------------------------------------------------------------------------------

local function eachPlayer(fn: (Player) -> ())
	for _, p in Players:GetPlayers() do
		fn(p)
	end
end

local function runPurge()
	local list = NPCService.getAlive()
	local victims = {}
	for _, h in list do
		if not h.model:GetAttribute("Boss") then
			table.insert(victims, h)
		end
	end
	task.spawn(function()
		task.wait(0.5) -- BO3 flash before the kills (nuke_powerup) — [DECOMP]
		for _, h in victims do
			if NPCService.isAlive(h.id) then
				local health = NPCService.getHealth(h.id)
				NPCService.damage(h.id, (health or 1) + 666, "purge")
			end
			task.wait(rng:NextNumber(PowerupConfig.NUKE_DELAY_MIN, PowerupConfig.NUKE_DELAY_MAX))
		end
		eachPlayer(function(p)
			EconomyService.award(p, PowerupConfig.NUKE_POINTS, "purge")
		end)
	end)
end

local function apply(id: string, grabber: Player?)
	local def = PowerupConfig.POWERUPS[id]
	if def == nil then
		return
	end
	if def.timed then
		ends[id] = PowerupLogic.timerEnd(now(), ends[id] or 0, PowerupConfig)
		publishEnd(id)
	elseif id == "full_ammo" then
		eachPlayer(function(p)
			WeaponService.refillAllReserves(p)
		end)
	elseif id == "nuke" then
		runPurge()
	elseif id == "carpenter" then
		if hooks then
			hooks.rebuildAll()
		end
		eachPlayer(function(p)
			EconomyService.award(p, PowerupConfig.CARPENTER_POINTS, "rebuild")
		end)
	elseif id == "bonus_points" then
		local amount = rng:NextInteger(PowerupConfig.BONUS_MIN_STEPS, PowerupConfig.BONUS_MAX_STEPS)
			* PowerupConfig.BONUS_STEP
		eachPlayer(function(p)
			EconomyService.award(p, amount, "tithe")
		end)
	elseif id == "grinder" and grabber then
		WeaponService.giveTemporary(grabber, "grinder", PowerupConfig.GRINDER_TIME)
	elseif id == "silk_pouch" and grabber then
		grabber:SetAttribute(GrenadeConfig.ATTRIBUTE, GrenadeConfig.MAX_COUNT)
	end
	if id == "fire_sale" and hooks and hooks.fireSaleChanged then
		hooks.fireSaleChanged()
	end
end

-- Pickups -----------------------------------------------------------------------------------------------------

local function insidePart(part: BasePart, pos: Vector3): boolean
	local p = part.CFrame:PointToObjectSpace(pos)
	local h = part.Size / 2
	return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z
end

local function playable(pos: Vector3): boolean
	if #zoneParts == 0 then
		return true -- no map volumes: everywhere counts
	end
	for _, part in zoneParts do
		if insidePart(part, pos) then
			return true
		end
	end
	return false
end

local function floorAt(pos: Vector3): Vector3
	local ignore: { Instance } = {}
	for _, name in { "Zombies", "LocalZombieFx", "Powerups" } do
		local f = Workspace:FindFirstChild(name)
		if f then
			table.insert(ignore, f)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	floorParams.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), floorParams)
	return if hit then hit.Position else pos
end

local function makePart(id: string, at: Vector3): Part
	local def = PowerupConfig.POWERUPS[id]
	local color = Color3.fromRGB(def.color[1], def.color[2], def.color[3])
	local part = Instance.new("Part")
	part.Name = "Powerup_" .. id
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(1.6, 1.6, 1.6)
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = CFrame.new(at)
	part:SetAttribute("PowerupId", id)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 12
	light.Brightness = 2
	light.Parent = part
	local board = Instance.new("BillboardGui")
	board.Name = "Label"
	board.Size = UDim2.fromScale(2.6, 1.4)
	board.StudsOffset = Vector3.new(0, 1.8, 0)
	board.AlwaysOnTop = false
	board.LightInfluence = 0
	board.MaxDistance = 120
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.TextColor3 = color
	text.TextStrokeTransparency = 0.2
	text.Text = def.displayName
	text.Parent = board
	board.Parent = part
	part.Parent = folder
	return part
end

-- Spawns a pickup at `position` (feet height of the drop). Returns false when it is outside the playable area.
-- `id` nil = next one from the bag. Used by kills and by QuestService (outside the per-round cap).
function PowerupService.dropAt(position: Vector3, id: string?): boolean
	if not started then
		return false
	end
	local floor = floorAt(position)
	local at = floor + Vector3.new(0, PowerupConfig.HOVER, 0)
	if not playable(at) and not playable(floor + Vector3.new(0, 1, 0)) then
		return false
	end
	local chosen = id
		or PowerupLogic.nextFromBag(bag, function(candidate: string): boolean
			if candidate == "carpenter" then
				return hooks ~= nil and PowerupLogic.carpenterAllowed(hooks.destroyedWindows(), PowerupConfig)
			end
			if candidate == "fire_sale" then
				return hooks ~= nil and hooks.boxHasMoved ~= nil and hooks.boxHasMoved()
			end
			return true
		end, shuffle)
	if chosen == nil then
		return false
	end
	local part = makePart(chosen, at)
	table.insert(pickups, { id = chosen, part = part, base = at, born = os.clock() })
	return true
end

local function onDied(_id: number, source: any, position: Vector3)
	if PowerupConfig.PLAYER_KILLS_ONLY and not (typeof(source) == "Instance" and source:IsA("Player")) then
		return
	end
	if typeof(position) ~= "Vector3" then
		return
	end
	local drop = PowerupLogic.wantsDrop(dropState, PowerupConfig, rng:NextNumber())
	if drop and PowerupService.dropAt(position) then
		PowerupLogic.commitDrop(dropState)
	end
end

local function step(dt: number)
	local t = os.clock()
	for i = #pickups, 1, -1 do
		local p = pickups[i]
		local age = t - p.born
		local visible, expired = PowerupLogic.visibleAt(age, PowerupConfig)
		if expired or p.part.Parent == nil then
			p.part:Destroy()
			table.remove(pickups, i)
			continue
		end
		p.part.Transparency = if visible then 0.1 else 1
		local label = p.part:FindFirstChild("Label") :: BillboardGui?
		if label then
			label.Enabled = visible
		end
		p.part.CFrame = CFrame.new(p.base + Vector3.new(0, math.sin(age * 2.2) * BOB, 0))
			* CFrame.Angles(0, age * SPIN, 0)
		-- grab
		for _, player in Players:GetPlayers() do
			local root = aliveRoot(player)
			if root and (root.Position - p.base).Magnitude <= PowerupConfig.GRAB_RADIUS then
				p.part:Destroy()
				table.remove(pickups, i)
				apply(p.id, player)
				grabbedRemote:FireAllClients(p.id, player.Name, p.base)
				print(string.format("[PowerupService] %s grabbed %s", player.Name, p.id))
				break
			end
		end
	end
	-- timers that just ran out
	for id, e in ends do
		if e > 0 and e <= now() then
			ends[id] = 0
			publishEnd(id)
			if id == "fire_sale" and hooks and hooks.fireSaleChanged then
				hooks.fireSaleChanged()
			end
		end
	end
	local _ = dt
end

-- Lifecycle ---------------------------------------------------------------------------------------------------

function PowerupService.resetGame()
	for _, p in pickups do
		p.part:Destroy()
	end
	table.clear(pickups)
	for _, id in PowerupConfig.ORDER do
		ends[id] = 0
		publishEnd(id)
	end
	earnedTotal = 0
	dropState = PowerupLogic.newDropState(#Players:GetPlayers(), EconomyConfig.START_POINTS, PowerupConfig)
	bag = PowerupLogic.newBag(PowerupConfig.ORDER, shuffle)
end

function PowerupService.onRoundStarted()
	PowerupLogic.roundStart(dropState)
end

function PowerupService.init()
	if initialised then
		return
	end
	initialised = true
	local remotes = ReplicatedStorage:FindFirstChild(PowerupConfig.REMOTES_FOLDER)
	if remotes == nil then
		local f = Instance.new("Folder")
		f.Name = PowerupConfig.REMOTES_FOLDER
		f.Parent = ReplicatedStorage
		remotes = f
	end
	local old = (remotes :: Instance):FindFirstChild("Grabbed")
	if old then
		old:Destroy()
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = "Grabbed"
	remote.Parent = remotes
	grabbedRemote = remote
	local f = Instance.new("Folder")
	f.Name = "Powerups"
	f.Parent = Workspace
	folder = f
	for _, zone in if MapMarkers.hasMap() then MapMarkers.getZones() else {} do -- no-map / PvP places
		local ref = zone.ref
		if typeof(ref) == "Instance" and ref:IsA("BasePart") then
			table.insert(zoneParts, ref)
		end
	end
	dropState = PowerupLogic.newDropState(1, EconomyConfig.START_POINTS, PowerupConfig)
	bag = PowerupLogic.newBag(PowerupConfig.ORDER, shuffle)
end

function PowerupService.start()
	assert(initialised, "[PowerupService] start() called before init()")
	if started then
		return
	end
	started = true
	NPCService.Died.connect(onDied)
	EconomyService.Changed.connect(function(_player: Player, _value: number, delta: number, _reason: string)
		if type(delta) == "number" and delta > 0 then
			earnedTotal += delta
			PowerupLogic.updateScore(dropState, earnedTotal, PowerupConfig)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= SCAN then
			step(acc)
			acc = 0
		end
	end)
end

-- 2026-12-04: Hexball "Last Rites" uses the same purge as the power-up.
function PowerupService.triggerPurge()
	runPurge()
end

-- D-137: Hexball "Nailed Shut".
function PowerupService.rebuildWindows()
	if hooks then
		hooks.rebuildAll()
	end
end

return PowerupService
