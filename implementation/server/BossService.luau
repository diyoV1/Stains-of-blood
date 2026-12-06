--!strict
-- BossService (server, D-040): the final-round boss "The Foreman" (BossConfig). RoundService calls it through hooks set
-- in Main: on BossConfig.FINAL_ROUND it spawns one zombie outside the budget and turns it into the boss
-- (NPCService.makeBoss: health, size, aura, SpeedMult / DamageMult / ReachBonus read by ZombieAIService).
-- Behaviour on top of the normal zombie AI (chase + swipe):
--   ground slam   every SLAM_INTERVAL s when a player is within SLAM_TRIGGER: it stops, warns for SLAM_WINDUP s (red ring
--                 on the floor, arms up), then hits every Alive player inside SLAM_RADIUS (BossLogic.slamDamage) and
--                 throws them back (the victim's client applies the push; MovementGuard excuses it).
--   enrage        at ENRAGE_AT health: faster, slams more often, roars.
--   death         every player gets KILL_REWARD points; RoundService ends the round with "Victory".
-- Remotes (ReplicatedStorage.GameState): BossEvent (server -> clients: "windup" | "slam" | "roar" | "knock"),
-- VictoryVote (client -> server: "continue" | "restart", only while the vote is open; one vote per player, last one counts).
-- GameState attributes: BossActive, BossName, BossHealth, BossMaxHealth, BossEnraged, VoteContinue, VoteRestart.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BossConfig = require(Shared:WaitForChild("BossConfig"))
local BossLogic = require(Shared:WaitForChild("BossLogic"))
local RoundConfig = require(Shared:WaitForChild("RoundConfig"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local MovementGuard = require(script.Parent:WaitForChild("MovementGuard"))

local BossService = {}

type Deps = {
	spawnSpecial: (round: number) -> any,
	refreshSpeed: ((id: number) -> ())?,
	damagePlayer: ((player: Player, amount: number) -> ())?,
	award: ((player: Player, amount: number, reason: string?) -> any)?,
	dropPowerup: ((position: Vector3) -> boolean)?,
}

local initialised = false
local deps: Deps? = nil
local stateFolder: Instance
local bossEvent: RemoteEvent
local voteRemote: RemoteEvent
local bossId: number? = nil
local defeated = false
local enraged = false
local nextSlamAt = 0
local slamming = false
local voteOpenUntil = 0
local votes: { [Player]: string } = {}
local loopToken = 0
-- D-092 blood rite: when set, the final round runs RitualService instead of spawning the boss on the map. While the rite
-- plays (souls, the Heart, the pull into the arena) the boss counts as active (`pending`); RitualService then hands the
-- arena boss over with BossService.adopt (health bar + victory stay here; RitualService drives its attacks).
local ritual: ((round: number, players: number) -> boolean)? = nil
local pending = false
local arena = false
-- D-093: the current boss is the mid-game mini-boss (no victory; reward + power-up drop)
local mini = false

local function setAttr(name: string, value: any)
	stateFolder:SetAttribute(name, value)
end

local function aliveRoot(player: Player): BasePart?
	if player:GetAttribute("LifeState") ~= nil and player:GetAttribute("LifeState") ~= "Alive" then
		return nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function setSpeedMult(mult: number)
	local id = bossId
	local handle = if id then NPCService.getHandle(id) else nil
	if handle == nil then
		return
	end
	handle.model:SetAttribute("SpeedMult", mult)
	local d = deps
	if d and d.refreshSpeed then
		d.refreshSpeed(handle.id)
	end
end

local function calmSpeed(): number
	return if enraged then BossConfig.ENRAGED_SPEED_MULT else BossConfig.SPEED_MULT
end

local function slam(handle: any, token: number)
	slamming = true
	handle.model:SetAttribute("BossPhase", "Windup")
	setSpeedMult(0)
	local at = handle.root.Position
	bossEvent:FireAllClients("windup", at, BossConfig.SLAM_WINDUP, BossConfig.SLAM_RADIUS)
	task.wait(BossConfig.SLAM_WINDUP)
	if token ~= loopToken or bossId ~= handle.id or not NPCService.isAlive(handle.id) then
		slamming = false
		return
	end
	local center = handle.root.Position
	handle.model:SetAttribute("BossPhase", "Slam")
	bossEvent:FireAllClients("slam", center, BossConfig.SLAM_RADIUS)
	DamageService.broadcastExplosion(nil, center, center - Vector3.new(0, 2, 0), 0, BossConfig.SLAM_RADIUS)
	for _, player in Players:GetPlayers() do
		local root = aliveRoot(player)
		if root then
			local flat = Vector3.new(root.Position.X - center.X, 0, root.Position.Z - center.Z)
			local damage = BossLogic.slamDamage(BossConfig, flat.Magnitude)
			if damage > 0 then
				local d = deps
				if d and d.damagePlayer then
					d.damagePlayer(player, damage)
				end
				local out = if flat.Magnitude > 0.1 then flat.Unit else Vector3.xAxis
				MovementGuard.excuse(player, 1)
				bossEvent:FireClient(
					player,
					"knock",
					out * BossConfig.SLAM_KNOCKBACK + Vector3.new(0, BossConfig.SLAM_UP, 0)
				)
			end
		end
	end
	task.wait(0.4)
	if bossId == handle.id and NPCService.isAlive(handle.id) then
		handle.model:SetAttribute("BossPhase", nil)
		setSpeedMult(calmSpeed())
	end
	nextSlamAt = os.clock() + BossLogic.slamInterval(BossConfig, enraged)
	slamming = false
end

local function step(token: number)
	local id = bossId
	if id == nil then
		return
	end
	local handle = NPCService.getHandle(id)
	if handle == nil or not NPCService.isAlive(id) then
		return
	end
	local health, maxHealth = NPCService.getHealth(id)
	if arena then
		if health and maxHealth then
			setAttr("BossHealth", health)
			setAttr("BossMaxHealth", maxHealth)
		end
		return -- RitualService drives the arena boss
	end
	if health and maxHealth then
		setAttr("BossHealth", health)
		setAttr("BossMaxHealth", maxHealth)
		if not enraged and BossLogic.enraged(BossConfig, health, maxHealth) then
			enraged = true
			setAttr("BossEnraged", true)
			bossEvent:FireAllClients("roar", handle.root.Position)
			if not slamming then
				setSpeedMult(calmSpeed())
			end
		end
	end
	if slamming or os.clock() < nextSlamAt then
		return
	end
	local pos = handle.root.Position
	for _, player in Players:GetPlayers() do
		local root = aliveRoot(player)
		if root and (root.Position - pos).Magnitude <= BossConfig.SLAM_TRIGGER then
			task.spawn(slam, handle, token)
			return
		end
	end
end

local function clearBoss()
	bossId = nil
	arena = false
	mini = false
	slamming = false
	enraged = false
	setAttr("BossActive", false)
	setAttr("BossEnraged", false)
end

-- RoundService hooks -------------------------------------------------------------------------------------------

function BossService.isBossRound(round: number, endless: boolean): boolean
	-- D-107 STORY mode: no fixed final round; the story's rite step sets the round the Abbot comes
	if ReplicatedStorage:GetAttribute("StoryChapter") ~= nil then
		return not endless and ReplicatedStorage:GetAttribute("StoryFinalRound") == round
	end
	return not endless and round == BossConfig.FINAL_ROUND
end

function BossService.spawnBoss(round: number, players: number): boolean
	local d = deps
	if d == nil then
		return false
	end
	loopToken += 1
	defeated = false
	clearBoss()
	local r = ritual
	if r then
		pending = true
		local ok = r(round, players)
		if not ok then
			pending = false
		end
		return ok
	end
	return BossService.spawnForeman(round, players, false)
end

-- The Foreman on the map: the final boss without the rite, or (isMini) the D-093 mid-game mini-boss.
function BossService.spawnForeman(round: number, players: number, isMini: boolean): boolean
	local d = deps
	if d == nil then
		return false
	end
	local handle = d.spawnSpecial(round)
	if handle == nil then
		return false
	end
	local cfg: any = if isMini
		then { HEALTH_MULT = BossConfig.MINI_HEALTH_MULT, HEALTH_PER_EXTRA_PLAYER = BossConfig.HEALTH_PER_EXTRA_PLAYER }
		else BossConfig
	local maxHealth = BossLogic.health(cfg, handle.maxHealth, players)
	local ok = NPCService.makeBoss(handle.id, maxHealth, BossConfig.SCALE, {
		SpeedMult = BossConfig.SPEED_MULT,
		DamageMult = BossConfig.DAMAGE_MULT,
		ReachBonus = BossConfig.REACH_BONUS,
		BossName = BossConfig.NAME,
	})
	if not ok then
		NPCService.despawn(handle.id)
		return false
	end
	if d.refreshSpeed then
		d.refreshSpeed(handle.id)
	end
	bossId = handle.id
	mini = isMini
	nextSlamAt = os.clock() + BossConfig.SLAM_INTERVAL
	setAttr("BossName", BossConfig.NAME)
	setAttr("BossHealth", maxHealth)
	setAttr("BossMaxHealth", maxHealth)
	setAttr("BossActive", true)
	bossEvent:FireAllClients("roar", handle.root.Position)
	print(string.format("[BossService] %s spawned: %d health (%d players)", BossConfig.NAME, maxHealth, players))
	local token = loopToken
	task.spawn(function()
		while token == loopToken and bossId ~= nil do
			step(token)
			task.wait(0.2)
		end
	end)
	return true
end

function BossService.bossDefeated(): boolean
	return defeated
end

function BossService.bossActive(): boolean
	return bossId ~= nil or pending
end

-- D-092 ------------------------------------------------------------------------------------------------------------
function BossService.setRitual(fn: ((round: number, players: number) -> boolean)?)
	ritual = fn
end

-- The rite failed or the game was reset before the boss rose.
function BossService.cancelPending()
	pending = false
end

-- RitualService's arena boss: health bar, BossName, victory and the kill reward (no built-in slam loop).
function BossService.adopt(id: number, maxHealth: number, name: string)
	loopToken += 1
	bossId = id
	arena = true
	pending = false
	defeated = false
	setAttr("BossName", name)
	setAttr("BossHealth", maxHealth)
	setAttr("BossMaxHealth", maxHealth)
	setAttr("BossEnraged", false)
	setAttr("BossActive", true)
	local token = loopToken
	task.spawn(function()
		while token == loopToken and bossId ~= nil do
			step(token)
			task.wait(0.2)
		end
	end)
end

function BossService.setEnraged(on: boolean)
	setAttr("BossEnraged", on)
end

-- Fire a BossEvent to every client (the existing boss effects: "windup", "slam", "roar") or one ("knock").
function BossService.fx(kind: string, ...: any)
	bossEvent:FireAllClients(kind, ...)
end
function BossService.knock(player: Player, velocity: Vector3)
	MovementGuard.excuse(player, 1)
	bossEvent:FireClient(player, "knock", velocity)
end

function BossService.openVote(seconds: number)
	table.clear(votes)
	voteOpenUntil = os.clock() + seconds
	setAttr("VoteContinue", 0)
	setAttr("VoteRestart", 0)
end

function BossService.voteResult(): string
	voteOpenUntil = 0
	local c, r = 0, 0
	for player, choice in votes do
		if player.Parent then
			if choice == "restart" then
				r += 1
			else
				c += 1
			end
		end
	end
	return BossLogic.voteResult(c, r)
end

-- D-093: RoundStarted. On a MINI_ROUNDS round (not a hound night, no boss up) The Foreman walks in MINI_DELAY s later.
function BossService.onRound(round: number)
	if not table.find(BossConfig.MINI_ROUNDS, round) or bossId ~= nil or pending then
		return
	end
	local token = loopToken
	task.delay(BossConfig.MINI_DELAY, function()
		-- retried every 3 s for a minute: the spawn fails while the zombie cap is full or no spawn is active
		for _ = 1, 20 do
			if token ~= loopToken or bossId ~= nil or pending then
				return
			end
			if stateFolder:GetAttribute("SpecialRound") ~= nil or stateFolder:GetAttribute("Round") ~= round then
				return
			end
			local players = 0
			for _, p in Players:GetPlayers() do
				if p.Character then
					players += 1
				end
			end
			if BossService.spawnForeman(round, math.max(1, players), true) then
				bossEvent:FireAllClients("mini", BossConfig.NAME)
				return
			end
			task.wait(3)
		end
	end)
end

-- New game: forget any mini-boss timer (the zombies themselves are cleared by RoundService).
function BossService.resetGame()
	loopToken += 1
	if bossId ~= nil then
		clearBoss()
	end
end

function BossService.setDeps(d: Deps)
	deps = d
end

-- Hooks table for RoundService.setBossHooks.
function BossService.hooks()
	return {
		isBossRound = BossService.isBossRound,
		budgetShare = if ritual then 0 else BossConfig.HORDE_SHARE, -- D-092: the rite clears the map anyway
		spawnBoss = BossService.spawnBoss,
		bossDefeated = BossService.bossDefeated,
		bossActive = BossService.bossActive,
		voteResult = BossService.voteResult,
		openVote = BossService.openVote,
		victoryTime = BossConfig.VICTORY_TIME,
	}
end

-- Lifecycle ----------------------------------------------------------------------------------------------------

function BossService.init()
	if initialised then
		return
	end
	initialised = true
	local folder = ReplicatedStorage:FindFirstChild(RoundConfig.STATE_FOLDER)
	if folder == nil then
		local created = Instance.new("Folder")
		created.Name = RoundConfig.STATE_FOLDER
		created.Parent = ReplicatedStorage
		folder = created
	end
	stateFolder = folder :: Instance
	local function remote(name: string): RemoteEvent
		local old = stateFolder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = stateFolder
		return r
	end
	bossEvent = remote("BossEvent")
	voteRemote = remote("VictoryVote")
	setAttr("BossActive", false)
end

function BossService.start()
	NPCService.Died.connect(function(id: number, _source: any, position: any)
		if id ~= bossId then
			return
		end
		local d = deps
		if mini then
			-- D-093: the mini-boss pays out and drops a power-up; the round goes on
			loopToken += 1
			clearBoss()
			for _, player in Players:GetPlayers() do
				if d and d.award then
					d.award(player, BossConfig.MINI_REWARD, "boss")
				end
			end
			if d and d.dropPowerup and typeof(position) == "Vector3" then
				-- it may die outside the playable area (spawn window): then the drop goes to the nearest player
				if not d.dropPowerup(position) then
					local best, bestD = nil, math.huge
					for _, player in Players:GetPlayers() do
						local root = aliveRoot(player)
						if root and (root.Position - position).Magnitude < bestD then
							best, bestD = root, (root.Position - position).Magnitude
						end
					end
					if best then
						d.dropPowerup(best.Position)
					end
				end
			end
			bossEvent:FireAllClients("felled", BossConfig.NAME)
			print("[BossService] mini-boss defeated")
			return
		end
		defeated = true
		loopToken += 1
		clearBoss()
		for _, player in Players:GetPlayers() do
			if d and d.award then
				d.award(player, BossConfig.KILL_REWARD, "boss")
			end
		end
		print("[BossService] boss defeated")
	end)
	NPCService.Despawned.connect(function(id: number)
		if id == bossId then
			loopToken += 1
			clearBoss() -- removed without dying (new game / round cleared): no victory
		end
	end)
	voteRemote.OnServerEvent:Connect(function(player: Player, choice: any)
		if os.clock() > voteOpenUntil or (choice ~= "continue" and choice ~= "restart") then
			return
		end
		votes[player] = choice
		local c, r = 0, 0
		for _, v in votes do
			if v == "restart" then
				r += 1
			else
				c += 1
			end
		end
		setAttr("VoteContinue", c)
		setAttr("VoteRestart", r)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		votes[player] = nil
	end)
end

return BossService
