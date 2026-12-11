--!strict
-- PartyService (D-117, lobby place only): the parties ("servers" in the PLAY menu) of this lobby server.
--   State: PartyLogic tables, replicated as ReplicatedStorage.Parties.<partyId> (Folder) with attributes
--     Leader (number), Members / Ready (JSON lists of user ids), Mode, Map, Opt, Fill, Started, StartsAt (server time),
--     and the Player attribute PartyId on each member.
--   Remotes (ReplicatedStorage.LobbyRemotes): Action (RemoteEvent, intents below), Notice (server -> one client).
--   Intents: create(mode) · leave() · ready(bool) · pick(mode, map, opt) · fill(bool) · kick(userId) · start() ·
--     cancel() (leader stops the countdown). Lists, joining open servers and QUICK PLAY: OpenServersService.
--   Arrival: a friend who accepts an invite joins with LaunchData = partyId and ReferredByPlayerId = the inviter; they
--     join that party only if the inviter is in it (a hand-made launch link cannot open a private party). A player sent
--     from another lobby server (TeleportData {p = partyId}) joins only while that party has FILL on.
-- Every intent is validated: types, rate (LobbyConfig.REMOTE_RATE / s), leader-only actions, MatchTicket for picks.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LobbyConfig = require(Shared:WaitForChild("LobbyConfig"))
local PartyLogic = require(Shared:WaitForChild("PartyLogic"))
local MatchTicket = require(Shared:WaitForChild("MatchTicket"))
local DifficultyConfig = require(Shared:WaitForChild("DifficultyConfig"))
local DeathmatchConfig = require(Shared:WaitForChild("DeathmatchConfig"))
local StoryConfig = require(Shared:WaitForChild("StoryConfig"))

local PartyService = {}

type Party = PartyLogic.Party

local parties: { [string]: Party } = {}
local partyOf: { [number]: string } = {}
local folder: Folder
local notice: RemoteEvent
local counter = 0
local rate: { [Player]: { t: number, n: number } } = {}
local onStart: ((party: Party) -> ())? = nil
local onChanged: ((party: Party) -> ())? = nil

-- What the lobby knows about maps (no map files here: LobbyConfig.MAPS).
local known: MatchTicket.Known = {
	mapMode = {},
	isDifficulty = DifficultyConfig.logic.isValid,
	isRules = DeathmatchConfig.logic.isRules,
	isStoryMap = function(m: string): boolean
		local map, n = StoryConfig.logic.splitKey(m)
		return StoryConfig.logic.chapterFor(map, StoryConfig.MODE_ID, n) ~= nil
	end,
}
for _, m in LobbyConfig.MAPS do
	known.mapMode[m.id] = m.mapMode
end
for n in StoryConfig.CHAPTERS do -- D-139: chapters that share a map
	known.mapMode[StoryConfig.logic.mapKey(n)] = "Zombies"
	known.mapMode[StoryConfig.logic.mapKey(n, true)] = "Zombies" -- D-140 start over
end
PartyService.known = known

local function tell(player: Player, text: string)
	notice:FireClient(player, text)
end

local function playerById(userId: number): Player?
	return Players:GetPlayerByUserId(userId)
end

local function replicate(party: Party)
	local f = folder:FindFirstChild(party.id)
	if f == nil then
		f = Instance.new("Folder")
		f.Name = party.id
		f.Parent = folder
	end
	local ready = {}
	for uid in party.ready do
		table.insert(ready, uid)
	end
	local target = f :: Instance
	target:SetAttribute("Leader", PartyLogic.leader(party))
	target:SetAttribute("Members", HttpService:JSONEncode(party.members))
	target:SetAttribute("Ready", HttpService:JSONEncode(ready))
	target:SetAttribute("Mode", party.pick.mode)
	target:SetAttribute("Map", party.pick.map)
	target:SetAttribute("Opt", party.pick.opt)
	target:SetAttribute("Fill", party.fill)
	target:SetAttribute("Started", party.started)
	target:SetAttribute("Max", PartyLogic.maxFor(party, LobbyConfig))
	if onChanged then
		(onChanged :: (Party) -> ())(party)
	end
end

local function remove(party: Party)
	parties[party.id] = nil
	local f = folder:FindFirstChild(party.id)
	if f then
		f:Destroy()
	end
	if onChanged then
		(onChanged :: (Party) -> ())(party)
	end
end

local function setPartyAttr(userId: number, id: string?)
	local p = playerById(userId)
	if p then
		p:SetAttribute("PartyId", id)
	end
end

-- Takes a player out of their party (if any). The party is removed when empty; a running countdown stops when the
-- leader leaves (the design: "the start is cancelled if the leader leaves, otherwise the rest go").
function PartyService.leave(userId: number)
	local id = partyOf[userId]
	if id == nil then
		return
	end
	partyOf[userId] = nil
	setPartyAttr(userId, nil)
	local party = parties[id]
	if party == nil then
		return
	end
	local wasLeader = PartyLogic.leader(party) == userId
	if PartyLogic.leave(party, userId) then
		remove(party)
		return
	end
	if wasLeader and (folder:FindFirstChild(id) :: Instance):GetAttribute("StartsAt") then
		PartyService.cancelStart(party)
	end
	replicate(party)
end

function PartyService.create(player: Player, mode: string): Party
	PartyService.leave(player.UserId)
	counter += 1
	local id = string.format("%s:%d", string.sub(game.JobId ~= "" and game.JobId or "studio", 1, 36), counter)
	local party = PartyLogic.new(id, player.UserId, mode)
	parties[id] = party
	partyOf[player.UserId] = id
	player:SetAttribute("PartyId", id)
	replicate(party)
	return party
end

-- Join an existing party of this server. viaFill = a stranger (open list / quick play). Returns ok.
function PartyService.join(player: Player, id: string, viaFill: boolean): boolean
	local party = parties[id]
	if party == nil then
		tell(player, "That server is gone.")
		return false
	end
	if partyOf[player.UserId] == id then
		return true
	end
	local ok, why = PartyLogic.join(party, player.UserId, LobbyConfig, viaFill)
	if not ok then
		tell(player, if why == "full" then "That server is full." else "You cannot join that server.")
		return false
	end
	PartyService.leave(player.UserId)
	partyOf[player.UserId] = id
	player:SetAttribute("PartyId", id)
	replicate(party)
	return true
end

function PartyService.get(id: string): Party?
	return parties[id]
end

function PartyService.partyOf(player: Player): Party?
	local id = partyOf[player.UserId]
	return if id then parties[id] else nil
end

function PartyService.all(): { [string]: Party }
	return parties
end

function PartyService.setHooks(start: (Party) -> (), changed: (Party) -> ())
	onStart = start
	onChanged = changed
end

function PartyService.cancelStart(party: Party)
	local f = folder:FindFirstChild(party.id)
	if f then
		f:SetAttribute("StartsAt", nil)
	end
end

-- LaunchService calls this when the teleport went (true) or finally failed (false).
function PartyService.markStarted(party: Party, started: boolean)
	party.started = started
	PartyService.cancelStart(party)
	replicate(party)
end

-- Re-replicates a party after a change made with PartyLogic directly (e.g. OpenServersService's QUICK PLAY host).
function PartyService.refresh(party: Party)
	replicate(party)
end

function PartyService.notify(player: Player, text: string)
	tell(player, text)
end

local function allowed(player: Player): boolean
	local now = os.clock()
	local r = rate[player]
	if r == nil or now - r.t >= 1 then
		rate[player] = { t = now, n = 1 }
		return true
	end
	r.n += 1
	return r.n <= LobbyConfig.REMOTE_RATE
end

local function isMode(v: any): boolean
	return type(v) == "string" and LobbyConfig.PARTY_MAX[v] ~= nil
end

local function handle(player: Player, action: any, a: any, b: any, c: any)
	if type(action) ~= "string" or not allowed(player) then
		return
	end
	local uid = player.UserId
	local party = PartyService.partyOf(player)
	if action == "create" then
		PartyService.create(player, if isMode(a) then a else LobbyConfig.DEFAULT_MODE)
	elseif action == "joinPlayer" then -- D-135: press E on someone in the hub; friends may join a closed party
		local other = if type(a) == "number" and a ~= uid then playerById(a) else nil
		local theirs = if other then PartyService.partyOf(other) else nil
		if other and theirs then
			local ok, friends = pcall(function()
				return player:IsFriendsWithAsync(other.UserId)
			end)
			PartyService.join(player, theirs.id, not (ok and friends))
		end
	elseif party == nil then
		return
	elseif action == "leave" then
		PartyService.leave(uid)
	elseif action == "ready" then
		if type(a) == "boolean" and PartyLogic.setReady(party, uid, a) then
			replicate(party)
		end
	elseif action == "pick" then
		if not isMode(a) then
			return
		end
		local pick: PartyLogic.Pick = { mode = a }
		if b ~= nil then
			local ticket = MatchTicket.validate({ mode = a, map = b, opt = c }, known)
			if ticket == nil then
				tell(player, "That map does not fit that mode.")
				return
			end
			if a == "Story" then -- D-139
				local map, n = StoryConfig.logic.splitKey(ticket.map)
				local chapter = StoryConfig.logic.chapterFor(map, StoryConfig.MODE_ID, n)
				if chapter and not StoryConfig.logic.unlocked(chapter, StoryConfig.logic.doneFor(player)) then
					tell(player, "Finish chapter " .. (chapter - 1) .. " first.")
					return
				end
			end
			pick.map, pick.opt = ticket.map, ticket.opt
		end
		local ok, why = PartyLogic.setPick(party, uid, pick, LobbyConfig)
		if ok then
			replicate(party)
		elseif why == "too_many" then
			tell(player, "Too many players for that mode.")
		end
	elseif action == "fill" then
		if type(a) == "boolean" and PartyLogic.setFill(party, uid, a) then
			replicate(party)
		end
	elseif action == "kick" then
		if type(a) == "number" and PartyLogic.kick(party, uid, a) then
			partyOf[a] = nil
			setPartyAttr(a, nil)
			local kicked = playerById(a)
			if kicked then
				tell(kicked, "You were removed from the server.")
			end
			replicate(party)
		end
	elseif action == "start" then
		local ok, why = PartyLogic.canStart(party, uid, LobbyConfig)
		if not ok then
			tell(
				player,
				if why == "not_ready"
					then "Everyone must be READY."
					elseif why == "no_map" then "Pick a map first."
					else "You cannot start now."
			)
			return
		end
		local f = folder:FindFirstChild(party.id) :: Instance
		if f:GetAttribute("StartsAt") then
			return
		end
		local startsAt = Workspace:GetServerTimeNow() + LobbyConfig.START_COUNTDOWN
		f:SetAttribute("StartsAt", startsAt)
		task.delay(LobbyConfig.START_COUNTDOWN, function()
			-- still the same party, still counting down, still allowed (someone may have left or un-readied)
			if parties[party.id] ~= party or f:GetAttribute("StartsAt") ~= startsAt then
				return
			end
			local leader = PartyLogic.leader(party)
			if leader == nil or not (PartyLogic.canStart(party, leader, LobbyConfig)) then
				PartyService.cancelStart(party)
				return
			end
			if onStart then
				(onStart :: (Party) -> ())(party)
			end
		end)
	elseif action == "cancel" then
		if PartyLogic.leader(party) == uid then
			PartyService.cancelStart(party)
		end
	end
end

-- Arrival from an invite (LaunchData) or from another lobby server (TeleportData {p = partyId}).
local function arrive(player: Player)
	local ok, data = pcall(function()
		return player:GetJoinData()
	end)
	if not ok or type(data) ~= "table" then
		return
	end
	local join = data :: any
	local launch = join.LaunchData
	local referrer = join.ReferredByPlayerId
	if type(launch) == "string" and type(referrer) == "number" and partyOf[referrer] == launch then
		PartyService.join(player, launch, false)
		return
	end
	local tp = join.TeleportData
	if type(tp) == "table" and type(tp[LobbyConfig.PARTY_KEY]) == "string" then
		local id = tp[LobbyConfig.PARTY_KEY]
		if parties[id] then
			PartyService.join(player, id, true)
		end
	end
end

function PartyService.init()
	folder = Instance.new("Folder")
	folder.Name = LobbyConfig.PARTIES_FOLDER
	folder.Parent = ReplicatedStorage
	local remotes = ReplicatedStorage:FindFirstChild(LobbyConfig.REMOTES_FOLDER)
	if remotes == nil then
		remotes = Instance.new("Folder")
		remotes.Name = LobbyConfig.REMOTES_FOLDER
		remotes.Parent = ReplicatedStorage
	end
	local action = Instance.new("RemoteEvent")
	action.Name = "Action"
	action.Parent = remotes
	notice = Instance.new("RemoteEvent")
	notice.Name = "Notice"
	notice.Parent = remotes
	action.OnServerEvent:Connect(handle)
end

function PartyService.start()
	Players.PlayerAdded:Connect(arrive)
	for _, p in Players:GetPlayers() do
		task.spawn(arrive, p)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		PartyService.leave(player.UserId)
		rate[player] = nil
	end)
end

return PartyService
