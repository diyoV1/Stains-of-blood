--!strict
-- SettingsService (D-049): keeps each player's menu settings between sessions in a DataStore.
-- Clients send their whole settings table (intent: "these are my settings"); the server re-validates every field with
-- MenuSettings.sanitize, so a client can only ever store valid option values for itself. Writes are batched: a changed
-- player is saved at most every SAVE_INTERVAL seconds, on leave and on shutdown. No gameplay depends on these values.
-- When DataStores are unavailable (Studio without "Enable Studio Access to API Services", or an outage) everything
-- still works for the session, just without saving.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MenuSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MenuSettings"))
MenuSettings.useKeybinds(require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("KeybindConfig")))

local SettingsService = {}

local STORE_NAME = "SoB_Settings_v1" -- [ROBLOX]
local REMOTES_FOLDER = "SettingsRemotes"
local SAVE_INTERVAL = 20 -- s between batched writes — [ROBLOX] stays far below the DataStore write budget
local MIN_MESSAGE_INTERVAL = 0.5 -- s: faster SaveSettings messages are dropped
local LOAD_WAIT = 8 -- s GetSettings waits for the load to finish
local RETRIES = 2

type Entry = {
	settings: MenuSettings.Settings?, -- nil = nothing saved yet (client keeps its defaults)
	loaded: boolean,
	canSave: boolean,
	dirty: boolean,
	lastMessage: number,
	saved: MenuSettings.Settings?,
}

local entries: { [Player]: Entry } = {}
local store: DataStore? = nil
local warned = false

local function warnOnce(message: string)
	if not warned then
		warned = true
		warn("[SettingsService] " .. message .. " — settings will not be saved this session")
	end
end

local function key(player: Player): string
	return "u_" .. player.UserId
end

local function withRetry(fn: () -> any): (boolean, any)
	local ok, result = false, nil
	for attempt = 1, RETRIES + 1 do
		ok, result = pcall(fn)
		if ok then
			return true, result
		end
		if attempt <= RETRIES then
			task.wait(attempt)
		end
	end
	return false, result
end

local function load(player: Player)
	local entry: Entry =
		{ settings = nil, loaded = false, canSave = false, dirty = false, lastMessage = 0, saved = nil }
	entries[player] = entry
	local s = store
	if s ~= nil and player.UserId > 0 then
		local ok, data = withRetry(function()
			return s:GetAsync(key(player))
		end)
		entry.canSave = ok -- D-129: never save over settings we could not read
		if not ok then
			warnOnce("load failed: " .. tostring(data))
		elseif type(data) == "table" and entries[player] == entry and entry.settings == nil then
			entry.settings = MenuSettings.sanitize(data)
			entry.saved = entry.settings
		end
	end
	entry.loaded = true
end

local function save(player: Player, entry: Entry)
	local s, settings = store, entry.settings
	if s == nil or settings == nil or not entry.canSave or not entry.dirty or player.UserId <= 0 then
		entry.dirty = false
		return
	end
	entry.dirty = false
	if entry.saved ~= nil and MenuSettings.equal(entry.saved, settings) then
		return
	end
	local record = table.clone(settings) :: any
	record.v = MenuSettings.SAVE_VERSION
	local ok, err = withRetry(function()
		return s:SetAsync(key(player), record, { player.UserId })
	end)
	if ok then
		entry.saved = settings
	else
		warnOnce("save failed: " .. tostring(err))
	end
end

function SettingsService.init()
	local folder = ReplicatedStorage:FindFirstChild(REMOTES_FOLDER) or Instance.new("Folder")
	folder.Name = REMOTES_FOLDER
	folder.Parent = ReplicatedStorage
	local get = Instance.new("RemoteFunction")
	get.Name = "GetSettings"
	get.Parent = folder
	local put = Instance.new("RemoteEvent")
	put.Name = "SaveSettings"
	put.Parent = folder

	-- Returns the saved settings (a valid table) or nil when nothing is saved / the store is unavailable.
	get.OnServerInvoke = function(player: Player): any
		local deadline = os.clock() + LOAD_WAIT
		while (entries[player] == nil or not (entries[player] :: Entry).loaded) and os.clock() < deadline do
			task.wait(0.1)
		end
		local entry = entries[player]
		return if entry and entry.settings then table.clone(entry.settings) else nil
	end

	put.OnServerEvent:Connect(function(player: Player, raw: any)
		local entry = entries[player]
		if entry == nil or type(raw) ~= "table" then
			return
		end
		local now = os.clock()
		if now - entry.lastMessage < MIN_MESSAGE_INTERVAL then
			return
		end
		entry.lastMessage = now
		entry.settings = MenuSettings.sanitize(raw)
		entry.dirty = true
	end)
end

function SettingsService.start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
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
			task.wait(SAVE_INTERVAL)
			for player, entry in entries do
				if entry.dirty then
					task.spawn(save, player, entry)
				end
			end
		end
	end)
end

return SettingsService
