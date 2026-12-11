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
--   * D-098 XP and ranks: addXp (points earned / POINTS_PER_XP, round survival, victory); attributes Rank / RankTitle,
--     leaderstats Rank; a level-up sends ReplicatedStorage.RankUp (level, title) to that player only.
-- Clients never write here: the only remote (RankUp) is server -> client.

local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LiveConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LiveConfig"))
local Profile = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ProfileConfig"))
local SafeStore = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SafeStore")) -- D-129
local Banner = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BannerConfig")) -- D-109
local CamoConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CamoConfig"))

local C = Profile.config
local L = Profile.logic
local OwnerService = require(script.Parent:WaitForChild("OwnerService")) -- D-111: the owner has every banner

-- The banner everyone sees: the picked one when it is unlocked (the owner: any known banner), else the default.
local function bannerShown(player: Player, id: any, facts: any): number
	if OwnerService.isOwner(player) and type(id) == "number" and Banner.logic.get(id) then
		return id
	end
	return Banner.logic.shown(id, facts)
end

local ProfileService = {}

type Entry = {
	profile: Profile.Profile,
	loaded: boolean,
	handle: SafeStore.Handle?,
	dirty: boolean,
	awarded: { [number]: boolean },
	achieved: { [string]: boolean }?, -- D-140: already earned (nil until the profile loaded)
}

local entries: { [Player]: Entry } = {}
local store: DataStore? = nil
local board: OrderedDataStore? = nil
local warned = false

local function warnOnce(message: string)
	if not warned then
		warned = true
		warn("[ProfileService] " .. message .. " — stats will not be saved this session")
	end
end

local function key(player: Player): string
	return "u" .. tostring(player.UserId)
end

local rankUp: RemoteEvent? = nil

-- D-109: what this player has done, for banner unlocks (camo progress = CamoService's replicated JSON attribute)
local function bannerFacts(player: Player, p: Profile.Profile): { [string]: number }
	local camo: { [string]: any } = {}
	local raw = player:GetAttribute(CamoConfig.PROGRESS_ATTRIBUTE)
	if type(raw) == "string" then
		local ok, v = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok and type(v) == "table" then
			camo = v
		end
	end
	local level = L.unlockLevel(p) -- D-134: a prestige never locks anything again
	return Banner.logic.facts(
		p :: any,
		level,
		camo,
		CamoConfig.logic.best,
		CamoConfig.GOLD,
		CamoConfig.ULTRA,
		CamoConfig.DEVIL
	)
end

-- D-118: the same facts for the LOCKER (CosmeticsService adds katana numbers). nil until the profile loaded.
function ProfileService.facts(player: Player): { [string]: number }?
	local entry = entries[player]
	if entry == nil or not entry.loaded then
		return nil
	end
	return bannerFacts(player, entry.profile)
end

-- D-118: Blood Sigils are paid where XP is (rounds survived, rank-ups, victories); CosmeticsService sets this.
local sigilHook: ((Player, string) -> ())? = nil
function ProfileService.setSigilHook(fn: (Player, string) -> ())
	sigilHook = fn
end
local function sigils(player: Player, why: string)
	local h = sigilHook
	if h then
		task.spawn(h, player, why)
	end
end

local function mirror(player: Player, p: Profile.Profile)
	for _, f in C.FIELDS do
		player:SetAttribute(C.ATTRIBUTE_PREFIX .. f, (p :: any)[f])
	end
	-- D-098 rank
	local level, into, need = L.level(p.XP)
	player:SetAttribute("Rank", level)
	player:SetAttribute("UnlockRank", L.unlockLevel(p))
	player:SetAttribute("RankTitle", L.title(level))
	player:SetAttribute("RankXp", into)
	player:SetAttribute("RankXpNeed", need)
	-- D-109: the banner everyone sees (falls back to the default while the saved one is locked)
	player:SetAttribute(Banner.config.ATTRIBUTE, bannerShown(player, p.Banner, bannerFacts(player, p)))
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		local v = stats:FindFirstChild("Rank")
		if v == nil then
			local iv = Instance.new("IntValue")
			iv.Name = "Rank"
			iv.Parent = stats
			v = iv
		end
		(v :: IntValue).Value = level
	end
end

local function checkBadges(player: Player, entry: Entry)
	if not entry.loaded then
		return
	end
	-- D-140: what was earned before this session is not news; anything after that is a toast and its XP, once
	local known = entry.achieved
	local first = known == nil
	local have: { [string]: boolean } = known or {}
	entry.achieved = have
	for _, b in L.earned(entry.profile) do
		if not have[b.key] then
			have[b.key] = true
			if not first then
				player:SetAttribute(C.ACHIEVEMENT_ATTRIBUTE, b.key .. "|" .. os.clock())
				task.defer(ProfileService.addXp, player, b.xp)
			end
		end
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
	local entry: Entry = { profile = L.defaults(), loaded = false, handle = nil, dirty = false, awarded = {} }
	entries[player] = entry
	local h: SafeStore.Handle? = nil
	local s = store
	if s then
		local result, problem
		h, result, problem = SafeStore.load(s, key(player), player.UserId, HttpService:GenerateGUID(false), task.wait)
		if h then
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
		mirror(player, entry.profile)
		checkBadges(player, entry)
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
	local ok, problem = SafeStore.save(h, table.clone(entry.profile), leaving == true, task.wait)
	if not ok then
		entry.dirty = not h.lost
		warnOnce("save failed for " .. player.Name .. ": " .. tostring(problem))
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
			local best = entry.profile.HighestRound
			local record = L.endGame(entry.profile, round, victory)
			if ReplicatedStorage:GetAttribute("Difficulty") == "arcade" then -- D-138: no records in Arcade
				entry.profile.HighestRound = best
				record = false
			end
			if victory then
				sigils(player, "victory")
				entry.profile.XP += C.XP.VICTORY -- D-098 (mirrored just below)
				player:SetAttribute("GameXP", ((player:GetAttribute("GameXP") :: number?) or 0) + C.XP.VICTORY)
			end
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

-- D-098: add XP (whole numbers; a level-up tells that player).
function ProfileService.addXp(player: Player, amount: number)
	local entry = entries[player]
	local mult = ReplicatedStorage:GetAttribute("XpMult") -- D-134 events (LiveService)
	local add = math.floor(amount * (if type(mult) == "number" then mult else 1))
	if entry == nil or add <= 0 then
		return
	end
	local before = L.level(entry.profile.XP)
	entry.profile.XP += add
	player:SetAttribute("GameXP", ((player:GetAttribute("GameXP") :: number?) or 0) + add) -- D-101 this game
	entry.dirty = true
	mirror(player, entry.profile)
	local after = L.level(entry.profile.XP)
	local r = rankUp
	if after > before and r then
		r:FireClient(player, after, L.title(after))
	end
	if after > before then
		checkBadges(player, entry)
	end
	for _ = before + 1, after do
		sigils(player, "rank")
	end
end

-- D-125: marks a lore piece found. Returns true the first time (the caller pays the XP). False before the profile loaded.
function ProfileService.markLore(player: Player, bit: number): boolean
	local entry = entries[player]
	if entry == nil or not entry.loaded then
		return false
	end
	local LoreLogic = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LoreConfig")).logic
	local before = entry.profile.Lore
	local after = LoreLogic.with(before, bit)
	if after == before then
		return false
	end
	entry.profile.Lore = after
	entry.dirty = true
	mirror(player, entry.profile)
	checkBadges(player, entry)
	return true
end

-- D-125: the saved lore mask (0 while loading)
function ProfileService.loreMask(player: Player): number
	local entry = entries[player]
	return if entry and entry.loaded then entry.profile.Lore else 0
end

-- D-101: a new game starts the per-game XP count again.
function ProfileService.resetGameXp()
	for _, player in Players:GetPlayers() do
		player:SetAttribute("GameXP", 0)
	end
end

-- D-098: points earned -> XP (fractions carried over per player).
local carry: { [Player]: number } = {}
function ProfileService.onPoints(player: Player, _value: number, delta: number, reason: string?)
	if delta <= 0 or reason == "reset" or reason == "join" then
		return
	end
	local total = (carry[player] or 0) + delta / C.XP.POINTS_PER_XP
	local whole = math.floor(total)
	carry[player] = total - whole
	if whole > 0 then
		ProfileService.addXp(player, whole)
	end
end

-- D-134: the loaded profile (nil until then). Call changed() after editing it.
function ProfileService.get(player: Player): Profile.Profile?
	local entry = entries[player]
	return if entry and entry.loaded then entry.profile else nil
end

function ProfileService.changed(player: Player)
	local entry = entries[player]
	if entry then
		entry.dirty = true
		mirror(player, entry.profile)
		checkBadges(player, entry)
	end
end

function ProfileService.prestige(player: Player): boolean
	local entry = entries[player]
	if entry == nil or not entry.loaded or not L.prestige(entry.profile, LiveConfig.PRESTIGE_MAX) then
		return false
	end
	ProfileService.changed(player)
	return true
end

-- D-098: every player still standing at the end of `round` gets the round XP.
function ProfileService.onRoundEnded(round: number)
	for _, player in Players:GetPlayers() do
		local life = player:GetAttribute("LifeState")
		if player.Character and (life == nil or life == "Alive") then
			ProfileService.addXp(player, L.roundXp(round))
			sigils(player, "round")
		end
	end
end

function ProfileService.init()
	local old = ReplicatedStorage:FindFirstChild("RankUp")
	if old then
		old:Destroy()
	end
	local r = Instance.new("RemoteEvent")
	r.Name = "RankUp"
	r.Parent = ReplicatedStorage
	rankUp = r
	-- D-109: equip a banner (validated: a known id the player has unlocked; rate-limited)
	local oldB = ReplicatedStorage:FindFirstChild(Banner.config.REMOTE)
	if oldB then
		oldB:Destroy()
	end
	local equip = Instance.new("RemoteEvent")
	equip.Name = Banner.config.REMOTE
	equip.Parent = ReplicatedStorage
	local lastEquip: { [Player]: number } = {}
	equip.OnServerEvent:Connect(function(player: Player, id: any)
		local entry = entries[player]
		if entry == nil or type(id) ~= "number" or id ~= id or id % 1 ~= 0 then
			return
		end
		local now = os.clock()
		if now - (lastEquip[player] or -math.huge) < 0.3 then
			return
		end
		lastEquip[player] = now
		local b = Banner.logic.get(id)
		if
			b == nil
			or (not OwnerService.isOwner(player) and not Banner.logic.unlocked(b, bannerFacts(player, entry.profile)))
		then
			return
		end
		entry.profile.Banner = id
		entry.dirty = true
		mirror(player, entry.profile)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastEquip[player] = nil
	end)
	-- camo progress can arrive after the profile: a camo banner may unlock then
	local function watchCamo(player: Player)
		player:GetAttributeChangedSignal(CamoConfig.PROGRESS_ATTRIBUTE):Connect(function()
			local entry = entries[player]
			if entry then
				player:SetAttribute(
					Banner.config.ATTRIBUTE,
					bannerShown(player, entry.profile.Banner, bannerFacts(player, entry.profile))
				)
			end
		end)
	end
	Players.PlayerAdded:Connect(watchCamo)
	for _, p in Players:GetPlayers() do
		watchCamo(p)
	end
end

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
			entries[player] = nil
			save(player, entry, true)
		end
		entries[player] = nil
		carry[player] = nil
	end)
	game:BindToClose(function()
		for player, entry in entries do
			task.spawn(save, player, entry, true)
		end
		SafeStore.flush(task.wait, 25)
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
