--!strict
-- OpenServersService (D-117, lobby place only): JOIN A SERVER and QUICK PLAY.
--   * Every OPEN_REFRESH s this lobby server writes each of its open parties (FILL on, room left, not started) into the
--     MemoryStoreSortedMap OPEN_MAP (expires after OPEN_EXPIRY s) and removes keys that are no longer open.
--   * List (RemoteFunction, mode) -> up to OPEN_LIST_MAX entries of that mode, rate-limited per player.
--   * JoinOpen (RemoteEvent, partyId): same server -> PartyService.join(viaFill); another lobby server -> teleport there
--     with TeleportData {p = partyId} (PartyService re-checks FILL and room on arrival).
--   * Quick (RemoteEvent, mode): the fullest open entry of that mode (PartyLogic.pickQuick), else a new party with FILL on.
-- Outside a published game (Studio without API access, or no LOBBY_PLACE_ID) the memory store is skipped and only this
-- server's own parties are listed.

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LobbyConfig = require(Shared:WaitForChild("LobbyConfig"))
local PartyLogic = require(Shared:WaitForChild("PartyLogic"))
local PartyService = require(script.Parent:WaitForChild("PartyService"))

local OpenServersService = {}

export type Entry = {
	id: string,
	host: string,
	mode: string,
	map: string?,
	opt: string?,
	count: number,
	max: number,
	job: string,
}

local map: MemoryStoreSortedMap? = nil
local written: { [string]: boolean } = {}
local lastList: { [Player]: number } = {}
local lastJoin: { [Player]: number } = {}

local function useStore(): boolean
	return map ~= nil and LobbyConfig.LOBBY_PLACE_ID > 0
end

local function entryOf(party: PartyLogic.Party): Entry
	local leader = PartyLogic.leader(party)
	local p = if leader then Players:GetPlayerByUserId(leader) else nil
	return {
		id = party.id,
		host = if p then p.DisplayName else "?",
		mode = party.pick.mode,
		map = party.pick.map,
		opt = party.pick.opt,
		count = #party.members,
		max = PartyLogic.maxFor(party, LobbyConfig),
		job = game.JobId,
	}
end

local function localEntries(): { Entry }
	local list: { Entry } = {}
	for _, party in PartyService.all() do
		if PartyLogic.isOpen(party, LobbyConfig) then
			table.insert(list, entryOf(party))
		end
	end
	return list
end

local function refresh()
	if not useStore() then
		return
	end
	local store = map :: MemoryStoreSortedMap
	local now: { [string]: boolean } = {}
	for _, e in localEntries() do
		now[e.id] = true
		pcall(function()
			store:SetAsync(e.id, e, LobbyConfig.OPEN_EXPIRY)
		end)
	end
	for id in written do
		if not now[id] then
			pcall(function()
				store:RemoveAsync(id)
			end)
		end
	end
	written = now
end

local function fetch(): { Entry }
	if not useStore() then
		return localEntries()
	end
	local ok, items = pcall(function()
		return (map :: MemoryStoreSortedMap):GetRangeAsync(Enum.SortDirection.Ascending, LobbyConfig.OPEN_LIST_MAX)
	end)
	if not ok or type(items) ~= "table" then
		return localEntries()
	end
	local list: { Entry } = {}
	for _, item in items :: any do
		local v = item.value
		if type(v) == "table" and type(v.id) == "string" and type(v.job) == "string" then
			table.insert(list, v :: Entry)
		end
	end
	return list
end

local function ofMode(list: { Entry }, mode: any): { Entry }
	local out: { Entry } = {}
	for _, e in list do
		if e.mode == mode and e.count < e.max then
			table.insert(out, e)
		end
	end
	return out
end

local function joinEntry(player: Player, e: Entry)
	if e.job == game.JobId or PartyService.get(e.id) then
		PartyService.join(player, e.id, true)
		return
	end
	if LobbyConfig.LOBBY_PLACE_ID <= 0 then
		PartyService.notify(player, "That server is gone.")
		return
	end
	local options = Instance.new("TeleportOptions")
	options.ServerInstanceId = e.job
	options:SetTeleportData({ [LobbyConfig.PARTY_KEY] = e.id })
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(LobbyConfig.LOBBY_PLACE_ID, { player }, options)
	end)
	if not ok then
		warn("[OpenServersService] join teleport failed: " .. tostring(err))
		PartyService.notify(player, "Could not reach that server.")
	end
end

local function cooled(t: { [Player]: number }, player: Player, seconds: number): boolean
	local now = os.clock()
	if now - (t[player] or -math.huge) < seconds then
		return false
	end
	t[player] = now
	return true
end

function OpenServersService.init()
	local ok, m = pcall(function()
		return MemoryStoreService:GetSortedMap(LobbyConfig.OPEN_MAP)
	end)
	map = if ok then m else nil
	local remotes = ReplicatedStorage:WaitForChild(LobbyConfig.REMOTES_FOLDER)
	local list = Instance.new("RemoteFunction")
	list.Name = "List"
	list.Parent = remotes
	local joinOpen = Instance.new("RemoteEvent")
	joinOpen.Name = "JoinOpen"
	joinOpen.Parent = remotes
	local quick = Instance.new("RemoteEvent")
	quick.Name = "Quick"
	quick.Parent = remotes

	list.OnServerInvoke = function(player: Player, mode: any): any
		if LobbyConfig.PARTY_MAX[mode] == nil or not cooled(lastList, player, LobbyConfig.LIST_COOLDOWN) then
			return nil
		end
		return ofMode(fetch(), mode)
	end
	joinOpen.OnServerEvent:Connect(function(player: Player, id: any)
		if type(id) ~= "string" or #id > 80 or not cooled(lastJoin, player, 1) then
			return
		end
		for _, e in fetch() do
			if e.id == id then
				joinEntry(player, e)
				return
			end
		end
		PartyService.notify(player, "That server is gone.")
	end)
	quick.OnServerEvent:Connect(function(player: Player, mode: any)
		if LobbyConfig.PARTY_MAX[mode] == nil or not cooled(lastJoin, player, 1) then
			return
		end
		local mine = PartyService.partyOf(player)
		local best = PartyLogic.pickQuick(fetch() :: any, mode, if mine then mine.id else nil) :: Entry?
		if best then
			joinEntry(player, best)
		else
			local party = PartyService.create(player, mode)
			PartyLogic.setFill(party, player.UserId, true)
			PartyService.refresh(party)
			PartyService.notify(player, "No open server yet: you host one. Others can join you.")
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastList[player] = nil
		lastJoin[player] = nil
	end)
end

function OpenServersService.start()
	task.spawn(function()
		while true do
			refresh()
			task.wait(LobbyConfig.OPEN_REFRESH)
		end
	end)
	game:BindToClose(function()
		if useStore() and not RunService:IsStudio() then
			for id in written do
				pcall(function()
					(map :: MemoryStoreSortedMap):RemoveAsync(id)
				end)
			end
		end
	end)
end

return OpenServersService
