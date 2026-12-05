--!strict
-- BarricadeService (server): window boards, zombie tearing and player repair (architecture/game-systems.md row, D-012;
-- built D-026). Research: research/zombies/barricades.md [DECOMP] STRONGLY SUPPORTED unless noted.
--   * Each Barricade model keeps Config.BARRICADE_BOARD_COUNT boards (Board1..N). Closed = visible; open = hidden.
--   * ZombieAIService (hooks closedCount / tear, wired in Main.server) makes a zombie at an attack spot pull a random
--     closed board every BarricadeConfig.TEAR_INTERVAL and climb in only once every board is open.
--   * Repair: a "Repair" prompt at the window's RepairPoint (inside). While a valid player holds it, one random open
--     board goes back every REPAIR_INTERVAL (1 s), paying REPAIR_REWARD (10) until the per-round cap
--     min(50 x round, 500) — the total grows first, then pays only while it stays strictly below the cap.
--     Nearby zombies do not block repair (stock). Downed / dead players cannot repair.
--   * resetAll() closes every board (new game); resetRoundTotals() at each round start.
-- Interim: no zombie attack through the window, no board animation (boards just appear / disappear).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BarricadeConfig = require(Shared:WaitForChild("BarricadeConfig"))
local BarricadeLogic = require(Shared:WaitForChild("BarricadeLogic"))
local Config = require(Shared:WaitForChild("Config"))
local RoundConfig = require(Shared:WaitForChild("RoundConfig"))
local Signal = require(Shared:WaitForChild("Signal"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))

type Board = { part: BasePart, transparency: number }
type Window = {
	id: string,
	boards: { Board },
	closed: { boolean },
	repairAt: Attachment,
	prompt: ProximityPrompt,
}

local BarricadeService = {}
BarricadeService.BoardTorn = Signal.new() -- (barricadeId, boardIndex)
BarricadeService.BoardRepaired = Signal.new() -- (barricadeId, boardIndex, player)

local initialised = false
local started = false
local windows: { [string]: Window } = {}
local roundTotals: { [Player]: number } = {}
local holding: { [Player]: number } = {} -- player -> hold token
local connections: { RBXScriptConnection } = {}
local rng = Random.new()

local function rand(n: number): number
	return rng:NextInteger(1, n)
end

local function show(window: Window, index: number, closed: boolean)
	window.closed[index] = closed
	local board = window.boards[index]
	board.part.Transparency = if closed then board.transparency else 1
	window.prompt.Enabled = BarricadeLogic.closedCount(window.closed) < #window.closed
end

function BarricadeService.closedCount(barricadeId: string): number
	local window = windows[barricadeId]
	return if window then BarricadeLogic.closedCount(window.closed) else 0
end

-- A zombie pulls one random closed board.
function BarricadeService.tear(barricadeId: string)
	local window = windows[barricadeId]
	if window == nil then
		return
	end
	local index = BarricadeLogic.pickBoard(window.closed, true, rand)
	if index then
		show(window, index, false)
		BarricadeService.BoardTorn.fire(barricadeId, index)
	end
end

function BarricadeService.resetAll()
	for _, window in windows do
		for i in window.boards do
			show(window, i, true)
		end
	end
	table.clear(holding)
end

function BarricadeService.resetRoundTotals()
	table.clear(roundTotals)
end

local function currentRound(): number
	local folder = ReplicatedStorage:FindFirstChild(RoundConfig.STATE_FOLDER)
	local r = folder and folder:GetAttribute("Round")
	return if type(r) == "number" then r else 1
end

local function gameOver(): boolean
	local folder = ReplicatedStorage:FindFirstChild(RoundConfig.STATE_FOLDER)
	return folder ~= nil and folder:GetAttribute("RoundState") == "GameOver"
end

local function canRepair(player: Player, window: Window): boolean
	local life = player:GetAttribute("LifeState")
	if life ~= nil and life ~= "Alive" then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return false
	end
	local distance = ((root :: BasePart).Position - window.repairAt.WorldPosition).Magnitude
	return distance <= BarricadeConfig.REPAIR_DISTANCE + BarricadeConfig.REPAIR_DISTANCE_SLACK
end

-- Repair loop for one held prompt: one board, wait REPAIR_INTERVAL, pay (if still valid), repeat while held.
local function repairLoop(player: Player, window: Window, token: number)
	-- 2026-12-05 (owner: hold F to repair, with an animation): "Repairing" = window id while the hold lasts (the client
	-- shows a progress bar and the hammer); "RepairBoardAt" = server time of each board, so the hammer hits in step.
	player:SetAttribute("Repairing", window.id)
	while holding[player] == token and canRepair(player, window) do
		local index = BarricadeLogic.pickBoard(window.closed, false, rand)
		if index == nil then
			break -- fully repaired
		end
		show(window, index, true)
		player:SetAttribute("RepairBoardAt", workspace:GetServerTimeNow())
		BarricadeService.BoardRepaired.fire(window.id, index, player)
		task.wait(BarricadeConfig.REPAIR_INTERVAL)
		if not canRepair(player, window) then
			break -- board stays repaired, nothing paid (stock)
		end
		if not gameOver() then
			local cap = BarricadeLogic.repairCap(currentRound(), BarricadeConfig.CAP_PER_ROUND, BarricadeConfig.CAP_MAX)
			local pay, total = BarricadeLogic.repairReward(roundTotals[player] or 0, BarricadeConfig.REPAIR_REWARD, cap)
			roundTotals[player] = total
			if pay then
				EconomyService.award(player, BarricadeConfig.REPAIR_REWARD, "rebuild_board")
			end
		end
	end
	if holding[player] == token then
		holding[player] = nil
	end
	if holding[player] == nil and player.Parent then
		player:SetAttribute("Repairing", nil)
	end
end

function BarricadeService.init()
	if initialised then
		return
	end
	initialised = true
	for _, b in MapMarkers.getBarricades() do
		local model = b.ref :: Model
		local frame = model.PrimaryPart
		local repairAt = frame and frame:FindFirstChild("RepairPoint")
		if frame == nil or repairAt == nil or not repairAt:IsA("Attachment") then
			warn("[BarricadeService] " .. b.barricadeId .. " has no RepairPoint: skipped")
			continue
		end
		local boards: { Board } = {}
		for i = 1, Config.BARRICADE_BOARD_COUNT do
			local part = model:FindFirstChild("Board" .. tostring(i))
			if part and part:IsA("BasePart") then
				part.CanQuery = false -- 2026-12-05: bullets pass the boards (shoot the zombie tearing them)
				table.insert(boards, { part = part, transparency = part.Transparency })
			end
		end
		local holder = Instance.new("Attachment")
		holder.Name = "RepairPromptAt"
		holder.Parent = frame -- parent first: WorldPosition on an unparented attachment is taken as a local offset
		holder.WorldPosition = (repairAt :: Attachment).WorldPosition
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "RepairPrompt"
		prompt.ActionText = "Repair"
		prompt.ObjectText = "Window"
		prompt.HoldDuration = BarricadeConfig.HOLD_TO_START
		prompt.MaxActivationDistance = BarricadeConfig.REPAIR_DISTANCE
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.F
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.Enabled = false -- only while a board is missing
		prompt.Parent = holder
		local closed: { boolean } = {}
		for i in boards do
			closed[i] = true
		end
		windows[b.barricadeId] = {
			id = b.barricadeId,
			boards = boards,
			closed = closed,
			repairAt = repairAt :: Attachment,
			prompt = prompt,
		}
	end
end

function BarricadeService.start()
	assert(initialised, "[BarricadeService] start() called before init()")
	if started then
		return
	end
	started = true
	local nextToken = 0
	for _, window in windows do
		-- Triggered fires once the short hold completes; repairs then continue until the button is released.
		table.insert(
			connections,
			window.prompt.Triggered:Connect(function(player: Player)
				if holding[player] ~= nil or not canRepair(player, window) then
					return
				end
				nextToken += 1
				holding[player] = nextToken
				task.spawn(repairLoop, player, window, nextToken)
			end)
		)
		table.insert(
			connections,
			window.prompt.TriggerEnded:Connect(function(player: Player)
				holding[player] = nil
			end)
		)
	end
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			holding[player] = nil
			roundTotals[player] = nil
		end)
	)
	local count = 0
	for _ in windows do
		count += 1
	end
	print(string.format("[BarricadeService] %d window(s)", count))
end

function BarricadeService.stop()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	table.clear(holding)
	started = false
end

return BarricadeService
