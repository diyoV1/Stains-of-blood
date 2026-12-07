--!strict
-- CosmeticsService (D-118): what each player owns and wears in the LOCKER, and their Blood Sigils.
--   Saved (DataStore STORE): { b = { [itemId] = true } (sigil purchases), e = { [kind] = itemId } (picks), s = sigils }.
--   NOT saved: pass ownership. MYTHIC items are Roblox passes and are checked live with UserOwnsGamePassAsync on join,
--   on equip, after a purchase prompt and every PASS_RECHECK s, so free trials and refunds work
--   (research/roblox/cosmetics-monetization.md, S97).
--   Replicated (Player attributes): Cos_<kind> = the worn item id (everyone sees your aura / blade / title / emblem),
--   Sigils, Cos_Owned (JSON list of owned ids) and Cos_Facts (JSON numbers for LOCKER progress bars) for the LOCKER.
--   Remotes (ReplicatedStorage.CosmeticsRemotes): Equip(kind, id) · Buy(id) (sigils) · BuyPass(id) (Robux prompt).
--   Validated: types, rate, item exists, kind matches, owned / affordable / sigil-priced / has a pass id.
-- Cosmetics never change stats.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("CosmeticsConfig"))
local CamoConfig = require(Shared:WaitForChild("CamoConfig"))
local OwnerService = require(script.Parent:WaitForChild("OwnerService"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

local L = C.logic
local CosmeticsService = {}

local STORE = "SoB_Cosmetics_v1"
local PASS_RECHECK = 120
local RATE = 4

type Entry = {
	bought: { [string]: boolean },
	eq: { [string]: string },
	sigils: number,
	mainGun: string, -- D-119
	passes: { [string]: boolean },
	loaded: boolean,
	dirty: boolean,
	window: number,
	calls: number,
}

local entries: { [Player]: Entry } = {}
local store: DataStore? = nil
local warned = false

local function warnOnce(msg: string)
	if not warned then
		warned = true
		warn("[CosmeticsService] " .. msg .. " — cosmetics will not be saved this session")
	end
end

local function facts(player: Player): { [string]: number }
	local f = ProfileService.facts(player) or {}
	local katana, best = nil, 0
	local raw = player:GetAttribute(CamoConfig.PROGRESS_ATTRIBUTE)
	if type(raw) == "string" then
		local ok, v = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(v) == "table" then
			katana = (v :: any)[C.KATANA_ID]
			if type(katana) == "table" then
				best = CamoConfig.logic.best(katana)
			end
		end
	end
	return L.addFacts(f, katana, best, CamoConfig.DEVIL, player:GetAttribute("Life_SoulSeals"))
end

local function ownedOf(player: Player, e: Entry, f: { [string]: number }?): any
	return { facts = f or facts(player), bought = e.bought, passes = e.passes, owner = OwnerService.isOwner(player) }
end

-- Writes every attribute the clients read.
local function publish(player: Player, e: Entry)
	local f = facts(player)
	local o = ownedOf(player, e, f)
	for _, kind in C.KINDS do
		player:SetAttribute(C.ATTRIBUTE_PREFIX .. kind, L.worn(kind, e.eq[kind], o))
	end
	local list = {}
	for _, item in C.ITEMS do
		if L.owns(item, o) then
			table.insert(list, item.id)
		end
	end
	player:SetAttribute("Cos_Owned", HttpService:JSONEncode(list))
	player:SetAttribute("Cos_Facts", HttpService:JSONEncode(f))
	player:SetAttribute(C.SIGIL_ATTRIBUTE, e.sigils)
	player:SetAttribute(C.MAIN_GUN_ATTRIBUTE, e.mainGun)
end

-- D-119: any base (not forged) gun of WeaponConfig can be the MAIN GUN.
local function validGun(id: any): boolean
	if type(id) ~= "string" or #id > 64 then
		return false
	end
	local def = WeaponConfig.get(id) :: any
	return def ~= nil and not def.FORGED
end

-- Live pass checks (never saved). Missing pass ids (0) are skipped.
local function checkPasses(player: Player, e: Entry)
	for key, passId in C.PASS_IDS do
		if passId > 0 then
			local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
			e.passes[key] = ok and has == true -- a failed call denies, the next check retries (S97)
		end
	end
end

local function sanitize(raw: any): ({ [string]: boolean }, { [string]: string }, number, string)
	local bought: { [string]: boolean } = {}
	local eq: { [string]: string } = {}
	local s = 0
	local mg = C.MAIN_GUN_DEFAULT
	if type(raw) == "table" then
		if validGun(raw.mg) then
			mg = raw.mg
		end
		if type(raw.b) == "table" then
			for id, v in raw.b do
				local item = L.get(id)
				if v == true and item and item.sigils then
					bought[id] = true
				end
			end
		end
		if type(raw.e) == "table" then
			for _, kind in C.KINDS do
				local id = raw.e[kind]
				local item = L.get(id)
				if item and item.kind == kind then
					eq[kind] = id
				end
			end
		end
		if type(raw.s) == "number" and raw.s == raw.s then
			s = math.clamp(math.floor(raw.s), 0, 10_000_000)
		end
	end
	return bought, eq, s, mg
end

local function load(player: Player)
	local e: Entry = {
		bought = {},
		eq = {},
		sigils = 0,
		mainGun = C.MAIN_GUN_DEFAULT,
		passes = {},
		loaded = false,
		dirty = false,
		window = 0,
		calls = 0,
	}
	entries[player] = e
	local st = store
	if st then
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return st:GetAsync("u" .. player.UserId)
			end)
			if ok then
				local b, eq, s, mg = sanitize(result)
				e.bought, e.eq, e.mainGun = b, eq, mg
				e.sigils += s -- keep sigils earned while loading
				break
			elseif attempt == 3 then
				warnOnce("load failed: " .. tostring(result))
			else
				task.wait(1)
			end
		end
	end
	checkPasses(player, e)
	e.loaded = true
	if player.Parent then
		publish(player, e)
	end
end

local function save(player: Player, e: Entry)
	local st = store
	if st == nil or not e.loaded or not e.dirty then
		return
	end
	e.dirty = false
	local data = { b = e.bought, e = e.eq, s = e.sigils, mg = e.mainGun }
	local ok, err = pcall(function()
		st:SetAsync("u" .. player.UserId, data, { player.UserId })
	end)
	if not ok then
		e.dirty = true
		warnOnce("save failed: " .. tostring(err))
	end
end

local function allowed(e: Entry): boolean
	local now = os.clock()
	if now - e.window >= 1 then
		e.window, e.calls = now, 0
	end
	e.calls += 1
	return e.calls <= RATE and e.loaded
end

-- Blood Sigils (earned only). `why` = "round" | "rank" | "victory" | "boss" | "daily".
function CosmeticsService.award(player: Player, why: string)
	local e = entries[player]
	local per = C.SIGILS
	local amount = if why == "round"
		then per.PER_ROUND
		elseif why == "rank" then per.PER_RANK_UP
		elseif why == "victory" then per.PER_VICTORY
		elseif why == "boss" then per.PER_BOSS
		elseif why == "daily" then per.PER_DAILY
		else 0
	if e == nil or amount <= 0 then
		return
	end
	e.sigils += amount
	e.dirty = true
	player:SetAttribute(C.SIGIL_ATTRIBUTE, e.sigils)
end

function CosmeticsService.init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE)
	end)
	if ok then
		store = result
	else
		warnOnce("no DataStore: " .. tostring(result))
	end
	local folder = Instance.new("Folder")
	folder.Name = C.REMOTES_FOLDER
	local equip = Instance.new("RemoteEvent")
	equip.Name = "Equip"
	equip.Parent = folder
	local buy = Instance.new("RemoteEvent")
	buy.Name = "Buy"
	buy.Parent = folder
	local buyPass = Instance.new("RemoteEvent")
	buyPass.Name = "BuyPass"
	buyPass.Parent = folder
	local setMain = Instance.new("RemoteEvent") -- D-119 SET AS MAIN (GUNSMITH)
	setMain.Name = "SetMainGun"
	setMain.Parent = folder
	setMain.OnServerEvent:Connect(function(player: Player, id: any)
		local e = entries[player]
		if e == nil or not allowed(e) or not validGun(id) then
			return
		end
		e.mainGun = id
		e.dirty = true
		player:SetAttribute(C.MAIN_GUN_ATTRIBUTE, id)
	end)
	local notice = Instance.new("RemoteEvent")
	notice.Name = "Notice"
	notice.Parent = folder
	folder.Parent = ReplicatedStorage

	equip.OnServerEvent:Connect(function(player: Player, kind: any, id: any)
		local e = entries[player]
		if e == nil or not allowed(e) or type(kind) ~= "string" or not table.find(C.KINDS, kind :: any) then
			return
		end
		local item = L.get(id)
		if item == nil or item.kind ~= kind then
			return
		end
		if item.pass then
			checkPasses(player, e) -- live check when it matters
		end
		if not L.owns(item, ownedOf(player, e)) then
			notice:FireClient(player, "You do not own " .. item.name .. " yet.")
			return
		end
		e.eq[kind] = item.id
		e.dirty = true
		publish(player, e)
	end)
	buy.OnServerEvent:Connect(function(player: Player, id: any)
		local e = entries[player]
		if e == nil or not allowed(e) then
			return
		end
		local item = L.get(id)
		local okBuy, why = L.canBuy(item, e.sigils, ownedOf(player, e))
		if not okBuy then
			notice:FireClient(
				player,
				if why == "poor"
					then "Not enough Blood Sigils."
					elseif why == "owned" then "You already own it."
					else "That cannot be bought with sigils."
			)
			return
		end
		local it = item :: any
		e.sigils -= it.sigils
		e.bought[it.id] = true
		e.dirty = true
		publish(player, e)
		task.spawn(save, player, e) -- a purchase is saved right away
	end)
	buyPass.OnServerEvent:Connect(function(player: Player, id: any)
		local e = entries[player]
		if e == nil or not allowed(e) then
			return
		end
		local item = L.get(id)
		local passId = if item and item.pass then C.PASS_IDS[item.pass] else nil
		if passId == nil or passId <= 0 then
			notice:FireClient(player, "Coming soon.")
			return
		end
		pcall(MarketplaceService.PromptGamePassPurchase, MarketplaceService, player, passId)
	end)
	-- after a prompt (bought OR a free trial started): re-check live, never trust the signal alone (S97)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, _passId: number, done: boolean)
		local e = entries[player]
		if e and done then
			checkPasses(player, e)
			publish(player, e)
		end
	end)
	ProfileService.setSigilHook(CosmeticsService.award)
end

function CosmeticsService.start()
	Players.PlayerAdded:Connect(load)
	for _, p in Players:GetPlayers() do
		if entries[p] == nil then
			task.spawn(load, p)
		end
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		local e = entries[player]
		if e then
			save(player, e)
		end
		entries[player] = nil
	end)
	game:BindToClose(function()
		for player, e in entries do
			save(player, e)
		end
	end)
	-- republish when the facts behind unlocks change (rank, kills, camo progress), and re-check passes now and then
	task.spawn(function()
		local last = 0
		while true do
			task.wait(10)
			local recheck = os.clock() - last >= PASS_RECHECK
			if recheck then
				last = os.clock()
			end
			for player, e in entries do
				if e.loaded and player.Parent then
					if recheck then
						checkPasses(player, e)
					end
					publish(player, e)
				end
			end
			for player, e in entries do
				if e.dirty and player.Parent then
					task.spawn(save, player, e)
				end
			end
		end
	end)
end

return CosmeticsService
