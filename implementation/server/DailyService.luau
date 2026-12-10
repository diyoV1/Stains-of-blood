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
local SafeStore = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SafeStore")) -- D-129
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))

local C = DailyConfig
local L = DailyConfig.logic

export type Deps = { addXp: (player: Player, amount: number) -> (), weeklyDone: (player: Player) -> () }

local DailyService = {}
local deps: Deps? = nil
local store: DataStore? = nil
local warned = false
local doneRemote: RemoteEvent
type Entry = {
	state: DailyConfig.State,
	week: DailyConfig.State,
	dirty: boolean,
	loaded: boolean,
	handle: SafeStore.Handle?,
}
local entries: { [Player]: Entry } = {}
local today = L.dayOf(os.time())
local picked = L.pick(today)
local thisWeek = L.weekOf(os.time()) -- D-134
local pickedWeek = L.pickWeek(thisWeek)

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
	local w = pickedWeek[1]
	player:SetAttribute(
		C.WEEK_ATTRIBUTE,
		HttpService:JSONEncode({
			text = L.label(w),
			progress = entry.week.progress[w.id] or 0,
			goal = w.goal,
			done = entry.week.done[w.id] == true,
			xp = w.xp,
		})
	)
end

local function rollDay()
	local week = L.weekOf(os.time())
	if week ~= thisWeek then
		thisWeek = week
		pickedWeek = L.pickWeek(week)
		for player, entry in entries do
			entry.week = L.sanitize(nil, week)
			entry.dirty = true
			publish(player, entry)
		end
	end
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
	local before = HttpService:JSONEncode(entry.state.progress) .. HttpService:JSONEncode(entry.week.progress)
	local finished = L.advance(entry.state, picked, stat, amount)
	for _, c in L.advance(entry.week, pickedWeek, stat, amount) do
		table.insert(finished, c)
		if deps then
			deps.weeklyDone(player)
		end
	end
	local after = HttpService:JSONEncode(entry.state.progress) .. HttpService:JSONEncode(entry.week.progress)
	if after ~= before or #finished > 0 then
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
	local entry: Entry = {
		state = L.sanitize(nil, today),
		week = L.sanitize(nil, thisWeek),
		dirty = false,
		loaded = false,
		handle = nil,
	}
	entries[player] = entry
	local h: SafeStore.Handle? = nil
	local s = store
	if s then
		local got, result, problem =
			SafeStore.load(s, key(player), player.UserId, HttpService:GenerateGUID(false), task.wait)
		h = got
		if got then
			local loaded = L.sanitize(result, today)
			-- keep anything counted while loading
			for id, v in entry.state.progress do
				loaded.progress[id] = math.max(loaded.progress[id] or 0, v)
			end
			for id in entry.state.done do
				loaded.done[id] = true
			end
			entry.state = loaded
			local saved = if type(result) == "table" then result.week else nil
			local loadedWeek = L.sanitize(saved, thisWeek)
			for id, v in entry.week.progress do
				loadedWeek.progress[id] = math.max(loadedWeek.progress[id] or 0, v)
			end
			for id in entry.week.done do
				loadedWeek.done[id] = true
			end
			entry.week = loadedWeek
		else
			warnOnce("load failed: " .. tostring(problem))
			player:SetAttribute(SafeStore.ATTRIBUTE, true)
		end
	end
	if h and entries[player] ~= entry then
		SafeStore.save(h, nil, true, task.wait) -- they left while it loaded
		return
	end
	entry.handle = h
	entry.loaded = true
	if player.Parent then
		publish(player, entry)
	end
end

local function save(player: Player, entry: Entry, leaving: boolean?)
	local h = entry.handle
	if h == nil or not entry.loaded then
		return
	end
	if not entry.dirty then
		if leaving then
			SafeStore.save(h, nil, true, task.wait)
		end
		return
	end
	entry.dirty = false
	local data = {
		day = entry.state.day,
		progress = entry.state.progress,
		done = entry.state.done,
		week = { day = entry.week.day, progress = entry.week.progress, done = entry.week.done },
	}
	local ok, problem = SafeStore.save(h, data, leaving == true, task.wait)
	if not ok then
		entry.dirty = not h.lost
		warnOnce("save failed for " .. player.Name .. ": " .. tostring(problem))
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
			entries[player] = nil
			save(player, entry, true)
		end
		entries[player] = nil
	end)
	game:BindToClose(function()
		for player, entry in entries do
			task.spawn(save, player, entry, true)
		end
		SafeStore.flush(task.wait, 25)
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
