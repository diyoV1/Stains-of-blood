--!strict
-- KitService (server, D-110): weapon kits (AttachmentConfig). Keeps each player's kit per base gun, saved in DataStore
-- STORE_NAME (load on join, save on leave / every 60 s / shutdown; none in Studio before publishing = session only).
-- Publishes Player attribute "Kits" (JSON { [gun] = ids }); WeaponService and the client read it through WeaponKits.
-- Remote KitEquip (gun: string, attachmentId: string, on: boolean): validated — types, a known gun that takes kits,
-- a known attachment that fits, unlocked by kills with that gun (CamoService.kills), slot / max rules
-- (AttachmentConfig.logic.toggle), at most 10 changes a second. A changed kit applies the next time the gun is given.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Att = require(Shared:WaitForChild("AttachmentConfig"))
local SafeStore = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SafeStore")) -- D-129
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local CamoService = require(script.Parent:WaitForChild("CamoService"))
local OwnerService = require(script.Parent:WaitForChild("OwnerService")) -- D-111: the owner has every attachment

local C, L = Att.config, Att.logic

local KitService = {}

type Entry = {
	kits: { [string]: { string } },
	loaded: boolean,
	handle: SafeStore.Handle?,
	dirty: boolean,
	changes: number,
	window: number,
}
local entries: { [Player]: Entry } = {}
local store: DataStore? = nil
local warned = false
local CHANGES_PER_SEC = 10

local function warnOnce(msg: string)
	if not warned then
		warned = true
		warn("[KitService] " .. msg .. " — weapon kits will not be saved this session")
	end
end

local function key(player: Player): string
	return "u" .. tostring(player.UserId)
end

local function publish(player: Player, entry: Entry)
	player:SetAttribute(C.ATTRIBUTE, HttpService:JSONEncode(entry.kits))
end

-- A stored table -> clean kits (known guns that take kits, cleaned lists). Unlocks are checked when an attachment is
-- put on (kills only go up), not here, so a kit never disappears because camo progress loaded later.
local function sanitize(raw: any): { [string]: { string } }
	local out: { [string]: { string } } = {}
	if type(raw) ~= "table" then
		return out
	end
	for gun, ids in raw do
		local def = if type(gun) == "string" then WeaponConfig.get(gun) else nil
		if def and L.takesKits(def) then
			local list = L.clean(def, ids, math.huge)
			if #list > 0 then
				out[gun] = list
			end
		end
	end
	return out
end

local function onEquip(player: Player, gun: any, id: any, on: any)
	local entry = entries[player]
	if entry == nil or not entry.loaded then
		return
	end
	if type(gun) ~= "string" or type(id) ~= "string" or type(on) ~= "boolean" or #gun > 64 or #id > 64 then
		return
	end
	local now = os.clock()
	if now - entry.window >= 1 then
		entry.window = now
		entry.changes = 0
	end
	entry.changes += 1
	if entry.changes > CHANGES_PER_SEC then
		return
	end
	local def = WeaponConfig.get(gun)
	if def == nil or (def :: any).FORGED or not L.takesKits(def) then
		return
	end
	local kit = L.toggle(
		def,
		entry.kits[gun] or {},
		id,
		on,
		if OwnerService.isOwner(player) then math.huge else CamoService.kills(player, gun)
	)
	if kit == nil then
		return
	end
	if #kit > 0 then
		entry.kits[gun] = kit
	else
		entry.kits[gun] = nil
	end
	entry.dirty = true
	publish(player, entry)
end

local function load(player: Player)
	local entry: Entry = { kits = {}, loaded = false, handle = nil, dirty = false, changes = 0, window = 0 }
	entries[player] = entry
	local h: SafeStore.Handle? = nil
	local s = store
	if s then
		local got, result, problem =
			SafeStore.load(s, key(player), player.UserId, HttpService:GenerateGUID(false), task.wait)
		h = got
		if got then
			entry.kits = sanitize(result)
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
	local ok, problem = SafeStore.save(h, entry.kits, leaving == true, task.wait)
	if not ok then
		entry.dirty = not h.lost
		warnOnce("save failed for " .. player.Name .. ": " .. tostring(problem))
	end
end

function KitService.init()
	local old = ReplicatedStorage:FindFirstChild(C.REMOTE)
	if old then
		old:Destroy()
	end
	local e = Instance.new("RemoteEvent")
	e.Name = C.REMOTE
	e.Parent = ReplicatedStorage
	e.OnServerEvent:Connect(onEquip)
end

function KitService.start()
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
			for player, entry in entries do
				if entry.dirty then
					task.spawn(save, player, entry)
				end
			end
		end
	end)
end

return KitService
