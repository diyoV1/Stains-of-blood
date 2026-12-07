--!strict
-- RoundService (server): the round loop (architecture/game-systems.md RoundService row, D-003; built D-022).
-- Research: research/zombies/round-management.md [DECOMP] STRONGLY SUPPORTED: start round -> spawn -> wait until clear
-- (polled every 1 s) -> 10 s break -> next round. Budget / health / delay come from RoundFormulas through SpawnService.
--
-- States (ReplicatedStorage.GameState attribute "RoundState"):
--   "Waiting"      no game running (no players yet, or with START_AFTER_PLAY nobody has pressed PLAY yet)
--   "Starting"     START_DELAY before round 1
--   "Active"       a round is running (SpawnService loop)
--   "Intermission" BETWEEN_ROUND_TIME break after a cleared round
--   "Victory"      D-040: the final-round boss died; VICTORY_TIME vote, then endless rounds or a new game
--   "GameOver"     every player is Downed or Dead (PlayerStateService, D-024); after GAME_OVER_TIME the
--                  zombies are cleared and a new game starts at round 1 if anyone is still in the server
-- Other GameState attributes: Round (number, the HUD banner reads it), RoundStateEnd (server time the current timed state
-- ends, 0 when untimed), ZombiesLeft (budget left + alive), GameOverRound (last round reached).
-- Signals: GameStarted(), RoundStarted(round), RoundEnded(round), GameOver(round). EconomyService and later systems hook in here.
-- Dependencies: SpawnService, NPCService (map required).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local RoundConfig = require(Shared:WaitForChild("RoundConfig"))
local RoundLogic = require(Shared:WaitForChild("RoundLogic"))
local Signal = require(Shared:WaitForChild("Signal"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local SpawnService = require(script.Parent:WaitForChild("SpawnService"))

local RoundService = {}
RoundService.RoundStarted = Signal.new() -- (round: number)
RoundService.RoundEnded = Signal.new() -- (round: number)
RoundService.GameOver = Signal.new() -- (round: number)
RoundService.GameStarted = Signal.new() -- () a new game begins (before "Starting"): reset points, close doors (D-023)
RoundService.Victory = Signal.new() -- (round: number) D-040: the boss died
RoundService.Extracted = Signal.new() -- (round: number) D-124: the rescue left with at least one player

-- D-040 boss hooks (set by Main from BossService). Without them every round is a normal round.
export type BossHooks = {
	isBossRound: (round: number, endless: boolean) -> boolean,
	budgetShare: number,
	spawnBoss: (round: number, players: number) -> boolean,
	bossDefeated: () -> boolean,
	bossActive: () -> boolean,
	voteResult: () -> string,
	openVote: (seconds: number) -> (),
	victoryTime: number,
}
local bossHooks: BossHooks? = nil

-- Gap step 7 (2026-12-05): special rounds (Hound Night, HoundService) take over a round's spawning. Never on a boss round.
export type SpecialHooks = {
	isSpecialRound: (round: number) -> boolean,
	beginNight: (round: number, players: number) -> (),
	remaining: () -> number,
	finishNight: (round: number) -> (),
	aftermath: number, -- s between the last kill and the normal break
}
local specialHooks: SpecialHooks? = nil
-- D-114: while hold() is true a round can't end (a Soul Seal trial is under way off the map)
local roundHold: (() -> boolean)? = nil
function RoundService.setHold(fn: (() -> boolean)?)
	roundHold = fn
end
function RoundService.setSpecialHooks(hooks: SpecialHooks?)
	specialHooks = hooks
end
local endless = false -- true after a won game the players chose to continue
function RoundService.setBossHooks(hooks: BossHooks?)
	bossHooks = hooks
end

local initialised = false
local started = false
local stateFolder: Instance
local round = 0
local state = "Waiting"
local gameToken = 0 -- bumps on every new game / stop, ending the previous loop
local connections: { RBXScriptConnection } = {}

local function setState(newState: string, duration: number?)
	state = newState
	stateFolder:SetAttribute("RoundState", newState)
	stateFolder:SetAttribute("RoundStateEnd", if duration then Workspace:GetServerTimeNow() + duration else 0)
end

local function playerAlive(player: Player): boolean
	local life = player:GetAttribute("LifeState")
	if life ~= nil and life ~= "Alive" then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- Players still loading (no character / Humanoid yet) are not counted, so a fresh join never ends the game.
local function allDown(): boolean
	local alive: { boolean } = {}
	for _, player in Players:GetPlayers() do
		local life = player:GetAttribute("LifeState")
		local character = player.Character
		if life == "Downed" and player:GetAttribute("SelfReviving") == true then
			table.insert(alive, true) -- D-028: solo Second Wind is getting back up
		elseif life == "Downed" or life == "Dead" then
			table.insert(alive, false) -- counted even when the body is gone (D-024)
		elseif character and character:FindFirstChildOfClass("Humanoid") then
			table.insert(alive, playerAlive(player))
		end
	end
	return RoundLogic.allDown(alive)
end

local function clearZombies()
	for _, handle in NPCService.getAlive() do
		NPCService.despawn(handle.id)
	end
end

-- Waits `seconds` unless the game token changed. Returns false when the game was stopped meanwhile.
local function waitFor(seconds: number, token: number): boolean
	local untilT = os.clock() + seconds
	while os.clock() < untilT do
		task.wait(math.min(0.25, untilT - os.clock()))
		if gameToken ~= token then
			return false
		end
	end
	return gameToken == token
end

-- D-111 owner panel: the next round to play (nil = the usual next one).
local devNextRound: number? = nil
function RoundService.devSetNextRound(n: number)
	devNextRound = n
end

-- One game: rounds until everyone is dead. Runs in its own task.
local function runGame(token: number)
	round = 0
	endless = false
	stateFolder:SetAttribute("Endless", false)
	stateFolder:SetAttribute("Round", nil)
	stateFolder:SetAttribute("Extracted", nil) -- D-124
	RoundService.GameStarted.fire()
	setState("Starting", RoundConfig.START_DELAY)
	if not waitFor(RoundConfig.START_DELAY, token) then
		return
	end
	while gameToken == token do
		round += 1
		if devNextRound then
			round = devNextRound :: number
			devNextRound = nil
		end
		stateFolder:SetAttribute("Round", round)
		setState("Active")
		-- research/zombies/round-management.md (S01 round_one_up, [DECOMP] STRONGLY SUPPORTED): a short beat after the round
		-- number goes up before the first zombie spawns (round 1 already waited START_DELAY).
		if round > 1 and not waitFor(RoundConfig.ROUND_START_BEAT, token) then
			return
		end
		-- only players who pressed PLAY count for the zombie budget (people still in the menu do not)
		local inGame = 0
		for _, p in Players:GetPlayers() do
			if not RoundConfig.START_AFTER_PLAY or p:GetAttribute(RoundConfig.IN_GAME_ATTRIBUTE) == true then
				inGame += 1
			end
		end
		local players = RoundLogic.budgetPlayers(math.max(1, inGame), Config.MIN_PLAYERS, Config.MAX_PLAYERS)
		local hooks = bossHooks
		local bossRound = hooks ~= nil and hooks.isBossRound(round, endless)
		local special = specialHooks
		local specialRound = not bossRound and special ~= nil and special.isSpecialRound(round)
		if specialRound and special then
			SpawnService.stopRound()
			special.beginNight(round, players)
		else
			SpawnService.startRound(round, players, if bossRound and hooks then hooks.budgetShare else nil)
		end
		if bossRound and hooks and not hooks.spawnBoss(round, players) then
			warn("[RoundService] boss could not spawn: playing a normal round")
			bossRound = false
		end
		RoundService.RoundStarted.fire(round)
		print(string.format("[RoundService] round %d started (%d players)", round, players))

		-- wait until clear (polled like the stock round_wait) or game over
		local over = false
		while gameToken == token do
			local remaining = if specialRound and special then special.remaining() else SpawnService.getRemaining()
			local aliveZombies = NPCService.aliveCount()
			stateFolder:SetAttribute("ZombiesLeft", RoundLogic.zombiesLeft(remaining, aliveZombies))
			if allDown() then
				over = true
				break
			end
			if bossRound and hooks then
				-- D-040: the boss round ends when the boss dies (the horde keeps coming until then)
				if hooks.bossDefeated() then
					break
				elseif not hooks.bossActive() then
					-- the boss was lost without dying (fell out of the map): finish as a normal round, no victory
					warn("[RoundService] boss lost: finishing round as a normal round")
					bossRound = false
				end
			elseif RoundLogic.roundOver(remaining, aliveZombies) and not (roundHold and roundHold()) then
				break
			end
			task.wait(RoundConfig.ROUND_END_POLL)
		end
		SpawnService.stopRound()
		if gameToken ~= token then
			return
		end
		if specialRound and special then
			special.finishNight(round)
			if not over and not waitFor(special.aftermath, token) then
				return
			end
		end

		if over then
			stateFolder:SetAttribute("GameOverRound", round)
			setState("GameOver", RoundConfig.GAME_OVER_TIME)
			RoundService.GameOver.fire(round)
			print(string.format("[RoundService] game over on round %d", round))
			if not waitFor(RoundConfig.GAME_OVER_TIME, token) then
				return
			end
			clearZombies()
			if #Players:GetPlayers() > 0 then
				RoundService.newGame()
			else
				setState("Waiting")
			end
			return
		end

		if bossRound and hooks then
			-- D-040 victory: the rest of the horde falls, everyone sees the win screen and votes
			clearZombies()
			stateFolder:SetAttribute("VictoryRound", round)
			setState("Victory", hooks.victoryTime)
			RoundService.Victory.fire(round)
			RoundService.RoundEnded.fire(round)
			print(string.format("[RoundService] boss defeated on round %d: victory", round))
			hooks.openVote(hooks.victoryTime)
			if not waitFor(hooks.victoryTime, token) then
				return
			end
			if hooks.voteResult() == "restart" then
				RoundService.newGame()
				return
			end
			endless = true
			stateFolder:SetAttribute("Endless", true)
			setState("Intermission", RoundConfig.BETWEEN_ROUND_TIME)
			if not waitFor(RoundConfig.BETWEEN_ROUND_TIME, token) then
				return
			end
			continue
		end
		RoundService.RoundEnded.fire(round)
		setState("Intermission", RoundConfig.BETWEEN_ROUND_TIME)
		if not waitFor(RoundConfig.BETWEEN_ROUND_TIME, token) then
			return
		end
	end
end

-- D-124 extraction: the rescue took off. The running game ends now as a GameOver card with GameState.Extracted = true
-- (the screen shows "EXTRACTED"; players have their own Extracted attribute), then a new game starts as after a loss.
function RoundService.endByExtraction()
	if state ~= "Active" and state ~= "Intermission" then
		return
	end
	gameToken += 1
	local token = gameToken
	SpawnService.stopRound()
	clearZombies()
	stateFolder:SetAttribute("Extracted", true)
	stateFolder:SetAttribute("GameOverRound", round)
	setState("GameOver", RoundConfig.GAME_OVER_TIME)
	RoundService.Extracted.fire(round)
	print(string.format("[RoundService] extracted on round %d", round))
	task.spawn(function()
		if not waitFor(RoundConfig.GAME_OVER_TIME, token) then
			return
		end
		if #Players:GetPlayers() > 0 then
			RoundService.newGame()
		else
			setState("Waiting")
		end
	end)
end

-- Starts a new game from round 1 (stops any running game first, clears zombies).
function RoundService.newGame()
	gameToken += 1
	SpawnService.stopRound()
	clearZombies()
	local token = gameToken
	task.spawn(runGame, token)
end

-- Stops the running game (zombies stay; teardown / tests).
function RoundService.stopGame()
	gameToken += 1
	SpawnService.stopRound()
	setState("Waiting")
end

-- Stops the game and disconnects every listener (teardown / tests).
function RoundService.stop()
	RoundService.stopGame()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	started = false
end

function RoundService.getRound(): number
	return round
end

function RoundService.getState(): string
	return state
end

function RoundService.init()
	if initialised then
		return
	end
	initialised = true
	local existing = ReplicatedStorage:FindFirstChild(RoundConfig.STATE_FOLDER)
	if existing == nil then
		local folder = Instance.new("Folder")
		folder.Name = RoundConfig.STATE_FOLDER
		folder.Parent = ReplicatedStorage
		existing = folder
	end
	stateFolder = existing :: Instance
	setState("Waiting")
end

function RoundService.start()
	assert(initialised, "[RoundService] start() called before init()")
	if started then
		return
	end
	started = true
	if not RoundConfig.AUTO_START then
		return
	end
	-- next-steps #14: with START_AFTER_PLAY the game waits for a player who left the main menu (server-set InGame).
	local function anyReady(): boolean
		for _, p in Players:GetPlayers() do
			if not RoundConfig.START_AFTER_PLAY or p:GetAttribute(RoundConfig.IN_GAME_ATTRIBUTE) == true then
				return true
			end
		end
		return false
	end
	local function maybeStart()
		if state == "Waiting" and anyReady() then
			RoundService.newGame()
		end
	end
	if RoundConfig.START_AFTER_PLAY then
		local folder = ReplicatedStorage:FindFirstChild(RoundConfig.REMOTES_FOLDER)
		if folder == nil then
			local f = Instance.new("Folder")
			f.Name = RoundConfig.REMOTES_FOLDER
			f.Parent = ReplicatedStorage
			folder = f
		end
		local remote = Instance.new("RemoteEvent")
		remote.Name = RoundConfig.READY_REMOTE
		remote.Parent = folder
		-- No arguments are read. Only the first call per player does anything (idempotent, so no rate limit is needed).
		table.insert(
			connections,
			remote.OnServerEvent:Connect(function(player: Player)
				if player:GetAttribute(RoundConfig.IN_GAME_ATTRIBUTE) == true then
					return
				end
				player:SetAttribute(RoundConfig.IN_GAME_ATTRIBUTE, true)
				maybeStart()
			end)
		)
	end
	table.insert(connections, Players.PlayerAdded:Connect(maybeStart))
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function()
			task.defer(function()
				if #Players:GetPlayers() == 0 and state ~= "Waiting" then
					RoundService.stopGame()
					clearZombies()
				end
			end)
		end)
	)
	maybeStart()
end

return RoundService
