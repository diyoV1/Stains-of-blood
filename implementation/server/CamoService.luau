--!strict
-- CamoService (server, D-100): counts each player's kills per weapon (DamageService.ZombieDamaged, forged twins count
-- for the base gun), publishes the unlocked tier per gun as Player attribute "Camos" (JSON) for CamoPaint, and tells the
-- player when a new camo unlocks (ReplicatedStorage.CamoUnlocked: weapon name, camo name). Saved in DataStore
-- STORE_NAME (load on join, save on leave / every 60 s / shutdown; none in Studio before publishing = session only).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CamoConfig = require(Shared:WaitForChild("CamoConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))

local C = CamoConfig
local L = CamoConfig.logic

local CamoService = {}
type Entry = { kills: { [string]: number }, dirty: boolean, loaded: boolean }
local entries: { [Player]: Entry } = {}
local store: DataStore? = nil
local warned = false
local unlocked: RemoteEvent

local function warnOnce(msg: string)
	if not warned then
		warned = true
		warn("[CamoService] " .. msg .. " — camo progress will not be saved this session")
	end
end

local function key(player: Player): string
	return "u" .. tostring(player.UserId)
end

local function publish(player: Player, entry: Entry)
	local tiers = {}
	for id, n in entry.kills do
		local t = L.tier(n)
		if t > 0 then
			tiers[id] = t
		end
	end
	player:SetAttribute(C.ATTRIBUTE, HttpService:JSONEncode(tiers))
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
	local before = L.tier(entry.kills[id] or 0)
	entry.kills[id] = (entry.kills[id] or 0) + 1
	entry.dirty = true
	local after = L.tier(entry.kills[id])
	if after > before then
		publish(player, entry)
		local def = WeaponConfig.get(id) :: any
		unlocked:FireClient(player, if def then def.displayName else id, C.TIERS[after].name)
	end
end

local function load(player: Player)
	local entry: Entry = { kills = {}, dirty = false, loaded = false }
	entries[player] = entry
	local s = store
	if s then
		local ok, result = pcall(function()
			return s:GetAsync(key(player))
		end)
		if ok then
			local loaded = L.sanitize(result)
			for id, n in entry.kills do
				loaded[id] = (loaded[id] or 0) + n
			end
			entry.kills = loaded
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
	local data = table.clone(entry.kills)
	local ok, err = pcall(function()
		s:SetAsync(key(player), data, { player.UserId })
	end)
	if not ok then
		entry.dirty = true
		warnOnce("save failed: " .. tostring(err))
	end
end

function CamoService.init()
	local old = ReplicatedStorage:FindFirstChild("CamoUnlocked")
	if old then
		old:Destroy()
	end
	local r = Instance.new("RemoteEvent")
	r.Name = "CamoUnlocked"
	r.Parent = ReplicatedStorage
	unlocked = r
end

function CamoService.start()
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
			for player, entry in entries do
				if entry.dirty then
					task.spawn(save, player, entry)
				end
			end
		end
	end)
end

return CamoService
