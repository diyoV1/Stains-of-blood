--!strict
-- PlayerStateService (server): Alive / Downed / Dead, revive, bleed-out and respawn (architecture/game-systems.md row,
-- D-003; built D-024). Research: research/multiplayer/last-stand.md.
--   * damage(player, amount): zombie hits come here (ZombieAIService damage hook). A fatal hit DOWNS the player
--     instead of killing them: LifeState "Downed", BleedoutEnd = server time, 5% point penalty, a "Revive" hold prompt
--     (REVIVE_TIME) on the downed character for teammates, and a "DOWNED" tag above the head.
--   * Revive (prompt held to the end by an Alive teammate, server re-checks distance): back to "Alive" with health.
--   * Bleed-out timer ends: "Dead" (character killed), every other player loses 10% of their points.
--   * Any other death (falling, reset) while Alive / Downed: "Dead" too.
--   * Characters are loaded by this service (Players.CharacterAutoLoads = false): on join, at the end of each round for
--     dead players (respawnDead) and for everyone not Alive on a new game (respawnAll).
-- Player attributes (server written, read by clients): LifeState ("Alive" | "Downed" | "Dead"), BleedoutEnd (number).
-- Every other system already treats LifeState ~= "Alive" as "cannot move / shoot / buy / be targeted".
-- Interim: no crawl and no sidearm while downed; no self-revive (solo down = game over, like stock without the perk).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local LastStandConfig = require(Shared:WaitForChild("LastStandConfig"))
local LastStandLogic = require(Shared:WaitForChild("LastStandLogic"))
local Signal = require(Shared:WaitForChild("Signal"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local CharacterService = require(script.Parent:WaitForChild("CharacterService"))

local PlayerStateService = {}
PlayerStateService.Downed = Signal.new() -- (player)
PlayerStateService.Revived = Signal.new() -- (player, reviver)
PlayerStateService.Died = Signal.new() -- (player)
PlayerStateService.Hurt = Signal.new() -- (player, healthBefore) 2026-12-05: HealthRegenService restarts its wait

local initialised = false
local started = false
-- D-028: asked when a player goes down; returns a self-revive delay (solo Second Wind) or nil.
local selfReviveCheck: ((player: Player) -> number?)? = nil
local connections: { RBXScriptConnection } = {}
local downToken: { [Player]: number } = {}
local lastHitAt: { [Player]: number } = {}
local HealthRegen = require(Shared:WaitForChild("HealthRegenConfig"))

local function getState(player: Player): LastStandLogic.State
	local s = player:GetAttribute("LifeState")
	if s == "Downed" or s == "Dead" then
		return s
	end
	return "Alive"
end
PlayerStateService.getState = getState

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function clearDownedUi(player: Player)
	local root = rootOf(player)
	if root then
		for _, name in { "RevivePrompt", "DownedTag" } do
			local x = root:FindFirstChild(name)
			if x then
				x:Destroy()
			end
		end
	end
end

local function setState(player: Player, state: LastStandLogic.State)
	player:SetAttribute("LifeState", state)
	if state ~= "Downed" then
		player:SetAttribute("BleedoutEnd", nil)
		player:SetAttribute("SelfReviving", nil)
	end
end

local function kill(player: Player)
	downToken[player] = (downToken[player] or 0) + 1
	clearDownedUi(player)
	setState(player, "Dead")
	local humanoid = humanoidOf(player)
	if humanoid and humanoid.Health > 0 then
		humanoid.Health = 0
	end
	PlayerStateService.Died.fire(player)
end

local function revive(player: Player, reviver: Player?)
	downToken[player] = (downToken[player] or 0) + 1
	clearDownedUi(player)
	setState(player, "Alive")
	local humanoid = humanoidOf(player)
	if humanoid then
		humanoid.Health = math.max(1, humanoid.MaxHealth * LastStandConfig.REVIVE_HEALTH_FRACTION)
	end
	PlayerStateService.Revived.fire(player, reviver)
	print(string.format("[PlayerStateService] %s revived by %s", player.Name, if reviver then reviver.Name else "-"))
end

local function onRevivePrompt(target: Player, reviver: Player)
	if not LastStandLogic.canRevive(getState(target), getState(reviver), target == reviver) then
		return
	end
	local a, b = rootOf(target), rootOf(reviver)
	local h = humanoidOf(reviver)
	if a == nil or b == nil or h == nil or h.Health <= 0 then
		return
	end
	local distance = ((a :: BasePart).Position - (b :: BasePart).Position).Magnitude
	if not LastStandLogic.inReach(distance, LastStandConfig.REVIVE_DISTANCE, LastStandConfig.REVIVE_DISTANCE_SLACK) then
		return
	end
	revive(target, reviver)
end

local function addDownedUi(player: Player, root: BasePart)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RevivePrompt"
	prompt.ActionText = "Revive"
	prompt.ObjectText = player.DisplayName
	prompt.HoldDuration = LastStandConfig.REVIVE_TIME
	prompt.MaxActivationDistance = LastStandConfig.REVIVE_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.Triggered:Connect(function(reviver: Player)
		onRevivePrompt(player, reviver)
	end)
	prompt.Parent = root

	local tag = Instance.new("BillboardGui")
	tag.Name = "DownedTag"
	tag.Size = UDim2.fromOffset(160, 36)
	tag.StudsOffset = Vector3.new(0, 3.5, 0)
	tag.AlwaysOnTop = true
	tag.MaxDistance = 200
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(220, 40, 40)
	label.TextStrokeTransparency = 0.3
	label.Text = "DOWNED"
	label.Parent = tag
	tag.Parent = root
end

local function goDown(player: Player, humanoid: Humanoid)
	local root = rootOf(player)
	if root == nil then
		kill(player)
		return
	end
	humanoid.Health = 1 -- stays alive as a Humanoid; LifeState makes every system ignore it
	setState(player, "Downed")
	local endsAt = Workspace:GetServerTimeNow() + LastStandConfig.BLEEDOUT_TIME
	player:SetAttribute("BleedoutEnd", endsAt)
	EconomyService.penalize(player, EconomyConfig.DOWN_PENALTY, "downed")
	local selfRevive = if selfReviveCheck then selfReviveCheck(player) else nil
	addDownedUi(player, root :: BasePart)
	local token = (downToken[player] or 0) + 1
	downToken[player] = token
	if selfRevive then
		-- D-028 solo Second Wind: RoundService counts a self-reviving player as standing (no instant game over)
		player:SetAttribute("SelfReviving", true)
		task.delay(selfRevive, function()
			if downToken[player] == token and getState(player) == "Downed" then
				revive(player, player)
			end
		end)
	end
	PlayerStateService.Downed.fire(player) -- perks are cleared here (PerkService), after the self-revive check
	print(string.format("[PlayerStateService] %s is down", player.Name))
	task.spawn(function()
		while downToken[player] == token and player.Parent ~= nil do
			if LastStandLogic.bleedoutLeft(endsAt, Workspace:GetServerTimeNow()) <= 0 then
				kill(player)
				for _, other in Players:GetPlayers() do
					if other ~= player then
						EconomyService.penalize(other, EconomyConfig.NO_REVIVE_PENALTY, "no_revive")
					end
				end
				print(string.format("[PlayerStateService] %s bled out", player.Name))
				return
			end
			task.wait(LastStandConfig.TICK)
		end
	end)
end

function PlayerStateService.setSelfReviveCheck(fn: ((player: Player) -> number?)?)
	selfReviveCheck = fn
end

-- 2026-12-04 Kevlar vest (LootService): a filter that may lower incoming damage (armor soak) before health is hit.
local damageFilter: ((player: Player, amount: number) -> number)? = nil
function PlayerStateService.setDamageFilter(fn: ((player: Player, amount: number) -> number)?)
	damageFilter = fn
end

-- 2026-12-05 (gap steps 14, 16): more filters (shield, Stone Skin hexball), run in the order added, before the armor
-- filter above. Each gets the damage left by the one before it.
local extraFilters: { (player: Player, amount: number) -> number } = {}
function PlayerStateService.addDamageFilter(fn: (player: Player, amount: number) -> number)
	table.insert(extraFilters, fn)
end

-- Damage from zombies (and later other server sources). Fatal hits down the player instead of killing them.
function PlayerStateService.damage(player: Player, amount: number)
	local humanoid = humanoidOf(player)
	if humanoid == nil then
		return
	end
	if getState(player) == "Alive" then
		for _, f in extraFilters do
			amount = f(player, amount)
			if amount <= 0 then
				return
			end
		end
		if damageFilter then
			amount = damageFilter(player, amount)
			if amount <= 0 then
				return
			end
		end
	end
	local h = humanoid :: Humanoid
	-- gap step 3: a fresh hit protects the player for a moment (HealthRegenConfig.INVUL_TIME)
	if
		getState(player) == "Alive" and HealthRegen.logic.isProtected(os.clock() - (lastHitAt[player] or -math.huge))
	then
		return
	end
	local before = h.Health
	local result = LastStandLogic.onDamage(getState(player), h.Health, amount)
	if result == "hurt" then
		lastHitAt[player] = os.clock()
		h:TakeDamage(amount)
		PlayerStateService.Hurt.fire(player, before)
	elseif result == "down" then
		lastHitAt[player] = os.clock()
		goDown(player, h)
	end
end

local function load(player: Player)
	if player.Parent ~= nil then
		downToken[player] = (downToken[player] or 0) + 1
		CharacterService.load(player) -- run item 3: survivor body (imported model or placeholder)
	end
end

-- End of round: dead players come back (co-op rule).
function PlayerStateService.respawnDead()
	for _, player in Players:GetPlayers() do
		if getState(player) == "Dead" or player.Character == nil then
			task.spawn(load, player)
		end
	end
end

-- New game: everyone who is not standing gets a fresh character.
function PlayerStateService.respawnAll()
	for _, player in Players:GetPlayers() do
		if getState(player) ~= "Alive" or humanoidOf(player) == nil then
			task.spawn(load, player)
		end
	end
end

local function onCharacter(player: Player, character: Model)
	clearDownedUi(player)
	setState(player, "Alive")
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.Died:Connect(function()
			if player.Character == character and getState(player) ~= "Dead" then
				kill(player)
			end
		end)
	end
end

local function onPlayer(player: Player)
	setState(player, "Alive")
	table.insert(
		connections,
		player.CharacterAdded:Connect(function(character: Model)
			onCharacter(player, character)
		end)
	)
	if player.Character then
		onCharacter(player, player.Character)
	else
		task.spawn(load, player)
	end
end

function PlayerStateService.init()
	if initialised then
		return
	end
	initialised = true
	Players.CharacterAutoLoads = false
end

function PlayerStateService.start()
	assert(initialised, "[PlayerStateService] start() called before init()")
	if started then
		return
	end
	started = true
	table.insert(connections, Players.PlayerAdded:Connect(onPlayer))
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			downToken[player] = nil
			lastHitAt[player] = nil
		end)
	)
end

function PlayerStateService.stop()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	started = false
end

return PlayerStateService
