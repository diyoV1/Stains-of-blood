--!strict
-- CamoService (server, D-100, rebuilt for D-105): counts each player's camo challenges per gun on every kill
-- (DamageService.ZombieDamaged; forged twins count for the base gun): kills, headshots, special zombies (Variant
-- attribute), multi-kills (CamoConfig.logic.chain per player + gun), close / long kills, and the mastery counters.
-- Publishes per player:
--   Player attribute "Camos"        JSON { [gun] = worn camo index }  (CamoPaint, first and third person)
--   Player attribute "CamoProgress" JSON { [gun] = Stats }            (menu CAMOS; at most once a second)
-- Tells the player about each unlock (ReplicatedStorage.CamoUnlocked: gun name, camo name, camo index) and takes the
-- camo picked in the menu (ReplicatedStorage.CamoEquip: gunId, index; index 0 = auto / best, -1 = none). Validated:
-- types, a known base gun, an unlocked camo, 10 picks a second at most. A new mastery camo is put on by itself.
-- Saved in DataStore STORE_NAME (load on join, save on leave / every 60 s / shutdown; none in Studio before
-- publishing = session only). The D-100 save (kills per gun) is read as the kills track.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CamoConfig = require(Shared:WaitForChild("CamoConfig"))
local SafeStore = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SafeStore")) -- D-129
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))
local OwnerService = require(script.Parent:WaitForChild("OwnerService")) -- D-111: the owner has every camo

local C = CamoConfig
local L = CamoConfig.logic

local CamoService = {}
type Stats = CamoConfig.Stats
type Entry = {
	guns: { [string]: Stats },
	chains: { [string]: { last: number, count: number } },
	dirty: boolean,
	loaded: boolean,
	handle: SafeStore.Handle?,
	progressDirty: boolean,
	picks: number,
	pickWindow: number,
}
local entries: { [Player]: Entry } = {}
local store: DataStore? = nil
local warned = false
local unlocked: RemoteEvent

local PICKS_PER_SEC = 10

local function warnOnce(msg: string)
	if not warned then
		warned = true
		warn("[CamoService] " .. msg .. " — camo progress will not be saved this session")
	end
end

local function key(player: Player): string
	return "u" .. tostring(player.UserId)
end

local function publishWorn(player: Player, entry: Entry)
	local worn = {}
	local owner = OwnerService.isOwner(player)
	for id, stats in entry.guns do
		local w = L.worn(stats, owner)
		if w > 0 then
			worn[id] = w
		end
	end
	player:SetAttribute(C.ATTRIBUTE, HttpService:JSONEncode(worn))
end

local function publishProgress(player: Player, entry: Entry)
	entry.progressDirty = false
	player:SetAttribute(C.PROGRESS_ATTRIBUTE, HttpService:JSONEncode(entry.guns))
end

-- 2026-12-06 GOAT camo: account-wide. Once the account qualifies (Soul Seals finished + rank 60, or the owner), every
-- gun gets stat G = 1 (saved) and the GOAT goes on by itself (eq = 0 -> wear the best).
local function grantGoat(player: Player, entry: Entry)
	if
		not L.goatEarned(
			player:GetAttribute("Life_SoulSeals"),
			player:GetAttribute("Rank"),
			OwnerService.isOwner(player)
		)
	then
		return
	end
	local changed = false
	for _, id in WeaponConfig.ids() do
		local def = WeaponConfig.get(id) :: any
		if def and not def.FORGED and string.sub(id, 1, 5) ~= "test_" then
			local stats = entry.guns[id]
			if stats == nil then
				stats = {}
				entry.guns[id] = stats
			end
			if (stats.G or 0) < 1 then
				stats.G = 1
				stats.eq = 0
				changed = true
			end
		end
	end
	if changed then
		entry.dirty = true
		publishWorn(player, entry)
		publishProgress(player, entry)
	end
end

-- D-140 Satan's Blood: the same, for accounts that finished the last story chapter. Returns true when newly granted.
local function grantSatan(player: Player, entry: Entry)
	if not L.satanEarned(player:GetAttribute("Life_Story4"), OwnerService.isOwner(player)) then
		return
	end
	local changed = false
	for _, id in WeaponConfig.ids() do
		local def = WeaponConfig.get(id) :: any
		if def and not def.FORGED and string.sub(id, 1, 5) ~= "test_" then
			local stats = entry.guns[id] or {}
			entry.guns[id] = stats
			if (stats.B or 0) < 1 then
				stats.B = 1
				stats.eq = 0
				changed = true
			end
		end
	end
	if changed then
		entry.dirty = true
		publishWorn(player, entry)
		publishProgress(player, entry)
		unlocked:FireClient(player, "Every gun", CamoConfig.CAMOS[CamoConfig.SATAN].name, CamoConfig.SATAN)
	end
end

local function isSpecial(zombieId: number): boolean
	local handle = NPCService.getHandle(zombieId)
	return handle ~= nil and type(handle.model:GetAttribute("Variant")) == "string"
end

function CamoService.onZombieDamaged(info: any)
	if not info.killed or typeof(info.attacker) ~= "Instance" or not info.attacker:IsA("Player") then
		return
	end
	if type(info.weaponId) ~= "string" or WeaponConfig.get(info.weaponId) == nil then
		return
	end
	local player = info.attacker :: Player
	local entry = entries[player]
	if entry == nil then
		return
	end
	local id = L.baseId(info.weaponId)
	local stats = entry.guns[id]
	if stats == nil then
		stats = {}
		entry.guns[id] = stats
	end
	local chain = entry.chains[id]
	if chain == nil then
		chain = { last = -math.huge, count = 0 }
		entry.chains[id] = chain
	end
	local new = L.record(stats, {
		head = info.hitLocation == "head",
		special = isSpecial(info.zombieId),
		multi = L.chain(chain, os.clock()),
		distance = if type(info.distance) == "number" then info.distance else 20,
	})
	entry.dirty = true
	entry.progressDirty = true
	if #new > 0 then
		local def = WeaponConfig.get(id) :: any
		local gunName = if def then def.displayName else id
		for _, index in new do
			if CamoConfig.CAMOS[index].mastery and (stats.eq or 0) > 0 then
				stats.eq = 0 -- a new mastery camo goes on by itself (0 = wear the best)
			end
			unlocked:FireClient(player, gunName, CamoConfig.CAMOS[index].name, index)
		end
		publishWorn(player, entry)
		publishProgress(player, entry)
	end
end

local function onEquip(player: Player, gunId: any, index: any)
	local entry = entries[player]
	if entry == nil or not entry.loaded then
		return
	end
	local now = os.clock()
	if now - entry.pickWindow >= 1 then
		entry.pickWindow, entry.picks = now, 0
	end
	entry.picks += 1
	if entry.picks > PICKS_PER_SEC then
		return
	end
	if type(gunId) ~= "string" or #gunId > 64 or type(index) ~= "number" or index ~= index then
		return
	end
	index = math.floor(index)
	if index < -1 or index > #CamoConfig.CAMOS then
		return
	end
	local id = L.baseId(gunId)
	if WeaponConfig.get(id) == nil then
		return
	end
	local stats = entry.guns[id] or {}
	if index > 0 and not L.unlocked(stats, index) and not OwnerService.isOwner(player) then
		return
	end
	stats.eq = index
	entry.guns[id] = stats
	entry.dirty = true
	publishWorn(player, entry)
	publishProgress(player, entry)
end

local function load(player: Player)
	local entry: Entry = {
		guns = {},
		chains = {},
		dirty = false,
		loaded = false,
		handle = nil,
		progressDirty = false,
		picks = 0,
		pickWindow = 0,
	}
	entries[player] = entry
	local h: SafeStore.Handle? = nil
	local s = store
	if s then
		local got, result, problem =
			SafeStore.load(s, key(player), player.UserId, HttpService:GenerateGUID(false), task.wait)
		h = got
		if got then
			local loaded = L.sanitize(result)
			-- kills made while loading are added on top
			for id, stats in entry.guns do
				local into = loaded[id] or {}
				for k, v in stats do
					if k ~= "eq" then
						into[k] = (into[k] or 0) + v
					end
				end
				loaded[id] = into
			end
			entry.guns = loaded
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
		publishWorn(player, entry)
		publishProgress(player, entry)
		grantGoat(player, entry)
		grantSatan(player, entry)
		for _, attr in { "Rank", "Life_SoulSeals", "Life_Story4", "IsOwner" } do
			player:GetAttributeChangedSignal(attr):Connect(function()
				if entries[player] == entry then
					grantGoat(player, entry)
					grantSatan(player, entry)
				end
			end)
		end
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
	local data = {}
	for id, stats in entry.guns do
		data[id] = table.clone(stats)
	end
	local ok, problem = SafeStore.save(h, data, leaving == true, task.wait)
	if not ok then
		entry.dirty = not h.lost
		warnOnce("save failed for " .. player.Name .. ": " .. tostring(problem))
	end
end

-- D-110: kills with a gun (forged twins count for the base gun), for attachment unlocks. 0 before the save loads.
function CamoService.kills(player: Player, weaponId: string): number
	local entry = entries[player]
	local stats = entry and entry.guns[L.baseId(weaponId)]
	local k = stats and (stats :: any).k
	return if type(k) == "number" then k else 0
end

function CamoService.init()
	for _, name in { "CamoUnlocked", "CamoEquip" } do
		local old = ReplicatedStorage:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local r = Instance.new("RemoteEvent")
	r.Name = "CamoUnlocked"
	r.Parent = ReplicatedStorage
	unlocked = r
	local e = Instance.new("RemoteEvent")
	e.Name = "CamoEquip"
	e.Parent = ReplicatedStorage
	e.OnServerEvent:Connect(onEquip)
end

-- 2026-12-06 elemental camos: load the floating 3D pieces (Sketchfab, CamoConfig.ELEMENT_MODELS) into
-- ReplicatedStorage.CamoElementModels so every client's CamoFx can copy them. Scripts that came with a model are removed.
local function loadElementModels()
	local InsertService = game:GetService("InsertService")
	local folder = Instance.new("Folder")
	folder.Name = "CamoElementModels"
	folder.Parent = ReplicatedStorage
	for elementId, assetId in CamoConfig.ELEMENT_MODELS do
		task.spawn(function()
			local ok, result = pcall(InsertService.LoadAsset, InsertService, assetId)
			if not ok then
				warn(
					string.format(
						"[CamoService] element model %s (%d) failed: %s",
						elementId,
						assetId,
						tostring(result)
					)
				)
				return
			end
			local container = result :: Instance
			for _, d in container:GetDescendants() do
				-- 2026-12-07 (owner: camos "take too much to load"): the Sketchfab pieces carry SurfaceAppearances whose
				-- maps point at missing assets (rbxassetid://6, 12, 13). Every copy on a gun retried those downloads and
				-- texture-pack builds (console flood). They never showed (CamoFx paints the pieces Neon), so drop them,
				-- and any stale TextureID, once here.
				if d:IsA("LuaSourceContainer") or d:IsA("SurfaceAppearance") then
					d:Destroy()
				elseif d:IsA("MeshPart") then
					d.TextureID = ""
				end
			end
			local model = Instance.new("Model")
			model.Name = elementId
			for _, d in container:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.CastShadow = false
					d.Massless = true
					d.Parent = model
				end
			end
			container:Destroy()
			model.Parent = folder
		end)
	end
end

function CamoService.start()
	loadElementModels()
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
	-- menu progress at most once a second
	task.spawn(function()
		while true do
			task.wait(1)
			for player, entry in entries do
				if entry.progressDirty and player.Parent then
					publishProgress(player, entry)
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(60)
			for player, entry in entries do
				if entry.dirty then
					task.spawn(save, player, entry)
				end
			end
		end
	end)
end

return CamoService
