--!strict
-- DailyService (server, D-099): today's challenges (DailyConfig) for every player.
--   * Progress comes from DamageService.ZombieDamaged (kills by type), EconomyService.Changed (points earned, boards
--     repaired, the Watching Skulls reward), and RoundService.RoundStarted (round reached). Main wires them.
--   * Finishing a challenge pays its XP (ProfileService.addXp through deps) and tells that player
--     (ReplicatedStorage.DailyDone: text, xp). The HUD reads Player attribute "Daily" (JSON).
--   * Saved per player per day in DataStore STORE_NAME (load on join, save on leave / every 60 s / shutdown). No
--     DataStore (Studio before publishing) = progress lasts for the session only, one warning.
-- Clients never write here: the only remote is server -> client.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DailyConfig = require(Shared:WaitForChild("DailyConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))

local C = DailyConfig
local L = DailyConfig.logic

export type Deps = { addXp: (player: Player, amount: number) -> () }

local DailyService = {}
local deps: Deps? = nil
local store: DataStore? = nil
local warned = false
local doneRemote: RemoteEvent
type Entry = { state: DailyConfig.State, dirty: boolean, loaded: boolean }
local entries: { [Player]: Entry } = {}
local today = L.dayOf(os.time())
local picked = L.pick(today)

local function warnOnce(msg: string)
	if not warned then
		warned = true
		warn("[DailyService] " .. msg .. " — daily progress will not be saved this session")
	end
end

local function key(player: Player): string
	return "u" .. tostring(player.UserId)
end

local function publish(player: Player, entry: Entry)
	local rows = {}
	for _, c in picked do
		table.insert(rows, {
			text = L.label(c),
			progress = entry.state.progress[c.id] or 0,
			goal = c.goal,
			done = entry.state.done[c.id] == true,
			xp = c.xp,
		})
	end
	player:SetAttribute(C.ATTRIBUTE, HttpService:JSONEncode(rows))
end

local function rollDay()
	local now = L.dayOf(os.time())
	if now ~= today then
		today = now
		picked = L.pick(today)
		for player, entry in entries do
			entry.state = L.sanitize(nil, today)
			entry.dirty = true
			publish(player, entry)
		end
	end
end

-- Count `amount` of `stat` for one player.
function DailyService.add(player: Player, stat: string, amount: number)
	rollDay()
	local entry = entries[player]
	if entry == nil then
		return
	end
	local before = HttpService:JSONEncode(entry.state.progress)
	local finished = L.advance(entry.state, picked, stat, amount)
	if HttpService:JSONEncode(entry.state.progress) ~= before or #finished > 0 then
		entry.dirty = true
		publish(player, entry)
	end
	for _, c in finished do
		local d = deps
		if d then
			d.addXp(player, c.xp)
		end
		doneRemote:FireClient(player, L.label(c), c.xp)
	end
end

-- DamageService.ZombieDamaged
function DailyService.onZombieDamaged(info: any)
	if not info.killed or typeof(info.attacker) ~= "Instance" or not info.attacker:IsA("Player") then
		return
	end
	local p = info.attacker :: Player
	DailyService.add(p, "kill", 1)
	if info.hitLocation == "head" then
		DailyService.add(p, "headshot", 1)
	end
	if info.damageType == "melee" then
		DailyService.add(p, "melee", 1)
	elseif info.damageType == "explosive" then
		DailyService.add(p, "explosive", 1)
	end
	local handle = NPCService.getHandle(info.zombieId)
	if handle and type(handle.model:GetAttribute("Variant")) == "string" then
		DailyService.add(p, "special", 1)
	end
	local def = if type(info.weaponId) == "string" then WeaponConfig.get(info.weaponId) else nil
	if def and (def :: any).RARITY == "mythic" then
		DailyService.add(p, "wonder", 1)
	end
end

-- EconomyService.Changed
function DailyService.onPoints(player: Player, _value: number, delta: number, reason: string?)
	if delta <= 0 or reason == "reset" or reason == "join" then
		return
	end
	DailyService.add(player, "points", delta)
	if reason == "rebuild_board" then
		DailyService.add(player, "repair", 1)
	elseif reason == "secret" then
		DailyService.add(player, "skulls", 1)
	end
end

-- RoundService.RoundStarted: everyone in the game has reached this round.
function DailyService.onRound(round: number)
	for _, player in Players:GetPlayers() do
		if player.Character then
			DailyService.add(player, "round", round)
		end
	end
end

local function load(player: Player)
	local entry: Entry = { state = L.sanitize(nil, today), dirty = false, loaded = false }
	entries[player] = entry
	local s = store
	if s then
		local ok, result = pcall(function()
			return s:GetAsync(key(player))
		end)
		if ok then
			local loaded = L.sanitize(result, today)
			-- keep anything counted while loading
			for id, v in entry.state.progress do
				loaded.progress[id] = math.max(loaded.progress[id] or 0, v)
			end
			for id in entry.state.done do
				loaded.done[id] = true
			end
			entry.state = loaded
		else
			warnOnce("load failed: " .. tostring(result))
		end
	end
	entry.loaded = true
	if player.Parent then
		publish(player, entry)
	end
end

local function save(player: Player, entry: Entry)
	local s = store
	if s == nil or not entry.loaded or not entry.dirty then
		return
	end
	entry.dirty = false
	local data = { day = entry.state.day, progress = entry.state.progress, done = entry.state.done }
	local ok, err = pcall(function()
		s:SetAsync(key(player), data, { player.UserId })
	end)
	if not ok then
		entry.dirty = true
		warnOnce("save failed: " .. tostring(err))
	end
end

function DailyService.setDeps(d: Deps)
	deps = d
end

function DailyService.init()
	local old = ReplicatedStorage:FindFirstChild("DailyDone")
	if old then
		old:Destroy()
	end
	local r = Instance.new("RemoteEvent")
	r.Name = "DailyDone"
	r.Parent = ReplicatedStorage
	doneRemote = r
end

function DailyService.start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(C.STORE_NAME)
	end)
	if ok then
		store = result
	else
		warnOnce("no DataStore: " .. tostring(result))
	end
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		if entries[player] == nil then
			task.spawn(load, player)
		end
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		local entry = entries[player]
		if entry then
			save(player, entry)
		end
		entries[player] = nil
	end)
	game:BindToClose(function()
		for player, entry in entries do
			save(player, entry)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(60)
			rollDay()
			for player, entry in entries do
				if entry.dirty then
					task.spawn(save, player, entry)
				end
			end
		end
	end)
end

return DailyService
