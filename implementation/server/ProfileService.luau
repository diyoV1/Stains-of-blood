--!strict
-- ProfileService (server, gap step 20, owner go 2026-12-05): saved lifetime stats, the highest-round leaderboard and
-- badges (ProfileConfig for what is kept).
--   * Load on join (DataStore "SoB_Profile_v1", retried), save every SAVE_INTERVAL when changed, on leave and on
--     shutdown — same pattern as SettingsService. No DataStore (Studio without API access, an outage) = the session
--     works, nothing is saved, one warning.
--   * StatsService.Changed (D-050) adds kills/headshots/downs/revives; RoundService.GameOver / Victory count the game and
--     the highest round for everyone in the server.
--   * Leaderboard: OrderedDataStore, written when a player beats their best round; the top 10 is read every
--     LEADERBOARD_REFRESH s into ReplicatedStorage attribute "Leaderboard" (JSON) for the menu.
--   * Badges: awarded (BadgeService) when a threshold is reached and the badge has a real id (ids are 0 until the
--     owner creates them).
--   * Lifetime numbers are mirrored to Player attributes "Life_<field>" for the menu's records panel.
-- Clients never write here: there is no remote.

local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Profile = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ProfileConfig"))

local C = Profile.config
local L = Profile.logic

local ProfileService = {}

type Entry = { profile: Profile.Profile, loaded: boolean, dirty: boolean, awarded: { [number]: boolean } }

local entries: { [Player]: Entry } = {}
local store: DataStore? = nil
local board: OrderedDataStore? = nil
local warned = false
local RETRIES = 2

local function warnOnce(message: string)
	if not warned then
		warned = true
		warn("[ProfileService] " .. message .. " — stats will not be saved this session")
	end
end

local function key(player: Player): string
	return "u" .. tostring(player.UserId)
end

local function mirror(player: Player, p: Profile.Profile)
	for _, f in C.FIELDS do
		player:SetAttribute(C.ATTRIBUTE_PREFIX .. f, (p :: any)[f])
	end
end

local function checkBadges(player: Player, entry: Entry)
	for _, b in L.earned(entry.profile) do
		if b.id ~= 0 and not entry.awarded[b.id] then
			entry.awarded[b.id] = true
			task.spawn(function()
				local ok, has = pcall(function()
					return BadgeService:UserHasBadgeAsync(player.UserId, b.id)
				end)
				if ok and not has then
					local done, err = pcall(function()
						return BadgeService:AwardBadge(player.UserId, b.id)
					end)
					if not done then
						warn(string.format("[ProfileService] badge %s: %s", b.key, tostring(err)))
					end
				end
			end)
		end
	end
end

local function load(player: Player)
	local entry: Entry = { profile = L.defaults(), loaded = false, dirty = false, awarded = {} }
	entries[player] = entry
	local s = store
	if s then
		for attempt = 1, RETRIES + 1 do
			local ok, result = pcall(function()
				return s:GetAsync(key(player))
			end)
			if ok then
				-- keep anything counted while loading
				local loaded = L.sanitize(result)
				for _, f in C.FIELDS do
					local now = (entry.profile :: any)[f]
					if f == "HighestRound" then
						(loaded :: any)[f] = math.max((loaded :: any)[f], now)
					else
						(loaded :: any)[f] += now
					end
				end
				entry.profile = loaded
				break
			elseif attempt > RETRIES then
				warnOnce("load failed: " .. tostring(result))
			else
				task.wait(1)
			end
		end
	end
	entry.loaded = true
	if player.Parent then
		mirror(player, entry.profile)
		checkBadges(player, entry)
	end
end

local function save(player: Player, entry: Entry)
	local s = store
	if s == nil or not entry.loaded or not entry.dirty then
		return
	end
	entry.dirty = false
	local data = table.clone(entry.profile)
	local ok, err = pcall(function()
		s:SetAsync(key(player), data, { player.UserId })
	end)
	if not ok then
		entry.dirty = true
		warnOnce("save failed: " .. tostring(err))
	end
end

local function refreshBoard()
	local b = board
	if b == nil then
		return
	end
	local ok, pages = pcall(function()
		return b:GetSortedAsync(false, C.LEADERBOARD_SIZE)
	end)
	if not ok then
		warnOnce("leaderboard read failed: " .. tostring(pages))
		return
	end
	local rows = {}
	for _, item in (pages :: DataStorePages):GetCurrentPage() do
		local id = tonumber(item.key)
		local name = "?"
		if id then
			local got, n = pcall(function()
				return Players:GetNameFromUserIdAsync(id)
			end)
			if got then
				name = n
			end
		end
		table.insert(rows, { name = name, round = item.value })
	end
	ReplicatedStorage:SetAttribute(C.LEADERBOARD_ATTRIBUTE, HttpService:JSONEncode(rows))
end

-- Every player in the server finished a game on `round`.
function ProfileService.endGame(round: number, victory: boolean)
	for player, entry in entries do
		if player.Parent then
			local record = L.endGame(entry.profile, round, victory)
			entry.dirty = true
			mirror(player, entry.profile)
			checkBadges(player, entry)
			local b = board
			if record and b then
				task.spawn(function()
					local ok, err = pcall(function()
						b:SetAsync(tostring(player.UserId), entry.profile.HighestRound)
					end)
					if not ok then
						warnOnce("leaderboard write failed: " .. tostring(err))
					end
				end)
			end
		end
	end
end

function ProfileService.addStat(player: Player, stat: string, by: number)
	local entry = entries[player]
	if entry and L.add(entry.profile, stat, by) then
		entry.dirty = true
		player:SetAttribute(C.ATTRIBUTE_PREFIX .. stat, (entry.profile :: any)[stat])
		checkBadges(player, entry)
	end
end

function ProfileService.init() end

function ProfileService.start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(C.STORE_NAME)
	end)
	if ok then
		store = result
	else
		warnOnce("no DataStore: " .. tostring(result))
	end
	local okB, resultB = pcall(function()
		return DataStoreService:GetOrderedDataStore(C.LEADERBOARD_NAME)
	end)
	if okB then
		board = resultB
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
		local pending = 0
		for player, entry in entries do
			if entry.dirty then
				pending += 1
				task.spawn(function()
					save(player, entry)
					pending -= 1
				end)
			end
		end
		local deadline = os.clock() + 20
		while pending > 0 and os.clock() < deadline do
			task.wait(0.2)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(C.SAVE_INTERVAL)
			for player, entry in entries do
				if entry.dirty then
					task.spawn(save, player, entry)
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			refreshBoard()
			task.wait(C.LEADERBOARD_REFRESH)
		end
	end)
end

return ProfileService
