--!strict
-- AdrenalineService (server): the Adrenaline Shot (architecture/adrenaline.md, D-021). Owns the count, cooldown, phase timing,
-- healing and the MoveSpeedMult / MoveStaminaMult attributes. Clients only send UseAdrenaline() with no arguments.
-- For now the ONLY writer of MoveSpeedMult / MoveStaminaMult (see the design's limitations section).
--
-- Remote: ReplicatedStorage.AdrenalineRemotes.UseAdrenaline (RemoteEvent C->S, reliable, no arguments).
-- Attributes: AdrenalineCount, AdrenalineMax, AdrenalinePhase, AdrenalinePhaseEnd, AdrenalineReadyAt (server-time seconds).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AdrenalineConfig = require(Shared:WaitForChild("AdrenalineConfig"))
local AdrenalineLogic = require(Shared:WaitForChild("AdrenalineLogic"))

local logic = AdrenalineLogic.new(AdrenalineConfig)
local REJECT_WARN_INTERVAL = 5

type Entry = { state: AdrenalineLogic.State, token: number, lastWarn: number, rejects: number }

local AdrenalineService = {}

local initialised = false
local started = false
local entries: { [Player]: Entry } = {}
local connections: { RBXScriptConnection } = {}
local useRemote: RemoteEvent

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	local life = player:GetAttribute("LifeState")
	if life ~= nil and life ~= "Alive" then
		return nil
	end
	return humanoid
end

local function reject(player: Player, entry: Entry?, reason: string)
	if entry == nil then
		return
	end
	entry.rejects += 1
	local t = os.clock()
	if t - entry.lastWarn >= REJECT_WARN_INTERVAL then
		entry.lastWarn = t
		warn(
			string.format("[AdrenalineService] rejected %d uses from %s (last: %s)", entry.rejects, player.Name, reason)
		)
	end
end

-- Writes the phase / multiplier attributes for the phase at `t`.
local function publish(player: Player, entry: Entry, t: number)
	local phase, phaseEnd = logic.phaseAt(entry.state, t)
	player:SetAttribute("AdrenalineCount", entry.state.count)
	player:SetAttribute("AdrenalineMax", AdrenalineConfig.MAX_CARRIED)
	player:SetAttribute("AdrenalinePhase", phase)
	player:SetAttribute("AdrenalinePhaseEnd", if phase then phaseEnd else nil)
	player:SetAttribute("AdrenalineReadyAt", logic.readyAt(entry.state))
	player:SetAttribute("MoveSpeedMult", logic.speedMult(phase))
	player:SetAttribute("MoveStaminaMult", logic.staminaMult(phase))
end

-- Re-publishes at each phase boundary of the current use (token cancels a stale chain).
local function schedule(player: Player, entry: Entry)
	entry.token += 1
	local token = entry.token
	local function tick()
		if entries[player] ~= entry or entry.token ~= token or player.Parent == nil then
			return
		end
		local t = now()
		publish(player, entry, t)
		local phase, phaseEnd = logic.phaseAt(entry.state, t)
		if phase then
			task.delay(math.max(0.01, phaseEnd - t), tick)
		end
	end
	tick()
end

-- Fresh state on every spawn (START_COUNT), phase and multipliers cleared.
local function reset(player: Player)
	local entry = entries[player]
	if entry == nil then
		entry = { state = logic.initial(), token = 0, lastWarn = -math.huge, rejects = 0 }
		entries[player] = entry
	else
		entry.state = logic.initial()
		entry.token += 1
	end
	publish(player, entry :: Entry, now())
end

local function onUse(player: Player, ...: any)
	local entry = entries[player]
	if select("#", ...) ~= 0 then
		return reject(player, entry, "args")
	end
	if entry == nil then
		return
	end
	local e = entry :: Entry
	local humanoid = humanoidOf(player)
	local t = now()
	local ok, reason = logic.canUse(e.state, t, humanoid ~= nil)
	e.state.lastRequest = t
	if not ok or humanoid == nil then
		return reject(player, e, reason or "dead")
	end
	e.state = logic.use(e.state, t)
	local h = humanoid :: Humanoid
	h.Health += logic.healAmount(h.Health, h.MaxHealth)
	schedule(player, e)
end

-- Adds shots (future pickups / shop). Clamped to MAX_CARRIED.
function AdrenalineService.give(player: Player, n: number)
	local entry = entries[player]
	if entry == nil then
		return
	end
	entry.state = logic.addCount(entry.state, n)
	player:SetAttribute("AdrenalineCount", entry.state.count)
end

-- Current phase name (nil when none) - e.g. WeaponService could ask, but it reads the attribute.
function AdrenalineService.getPhase(player: Player): string?
	local entry = entries[player]
	if entry == nil then
		return nil
	end
	return (logic.phaseAt(entry.state, now()))
end

function AdrenalineService.init()
	if initialised then
		return
	end
	initialised = true
	local folder = ReplicatedStorage:FindFirstChild(AdrenalineConfig.REMOTES_FOLDER)
	if folder == nil then
		local f = Instance.new("Folder")
		f.Name = AdrenalineConfig.REMOTES_FOLDER
		f.Parent = ReplicatedStorage
		folder = f
	end
	local existing = (folder :: Instance):FindFirstChild("UseAdrenaline")
	if existing then
		existing:Destroy()
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = "UseAdrenaline"
	remote.Parent = folder
	useRemote = remote
end

function AdrenalineService.start()
	assert(initialised, "[AdrenalineService] start() called before init()")
	if started then
		return
	end
	started = true
	table.insert(connections, useRemote.OnServerEvent:Connect(onUse))
	local function track(player: Player)
		table.insert(
			connections,
			player.CharacterAdded:Connect(function(character: Model)
				reset(player)
				local humanoid = character:WaitForChild("Humanoid", 10)
				if humanoid and humanoid:IsA("Humanoid") then
					humanoid.Died:Connect(function()
						local entry = entries[player]
						if entry and player.Character == character then
							entry.token += 1 -- ends the phase chain
							entry.state.usedAt = -math.huge
							publish(player, entry, now())
						end
					end)
				end
			end)
		)
		if player.Character then
			reset(player)
		end
	end
	table.insert(connections, Players.PlayerAdded:Connect(track))
	for _, player in Players:GetPlayers() do
		track(player)
	end
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			entries[player] = nil
		end)
	)
end

function AdrenalineService.stop()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	started = false
end

return AdrenalineService
