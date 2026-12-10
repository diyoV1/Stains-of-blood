--!strict
-- LiveService (server, D-134): the live-ops side of a match server.
--   * Events: LiveConfig.logic.event(now) every minute -> ReplicatedStorage attributes LiveEvent / LiveEventName /
--     XpMult (ProfileService.addXp multiplies by it). The Roblox Configs page can override it without an update: keys
--     "xpMultiplier" (number) and "eventName" (string), read from ConfigService.
--   * Redeem(code) -> message: a promo code, once per player (profile bit mask).
--   * Prestige: at rank 60 (ProfileService.prestige).
--   * VoteKick(userId): removes a player most of the others voted against; they cannot come back to this server.
--   * AFK: someone who neither moves nor earns anything while teammates play is warned, then sent off.
--   * Invites: a brand-new player who joined on a friend's invite earns Blood Sigils for both.
-- Every remote is validated and rate-limited.

local ConfigService = game:GetService("ConfigService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LiveConfig"))
local CosmeticsService = require(script.Parent:WaitForChild("CosmeticsService"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

local L = C.logic

local LiveService = {}

local started = false
local live: { xp: number?, name: string? } = {}
local votes: { [number]: { [Player]: boolean } } = {} -- target user id -> voters
local barred: { [number]: boolean } = {}
local lastCall: { [Player]: number } = {}
local active: { [Player]: { at: number, pos: Vector3, points: any, warned: boolean } } = {}

local function notice(player: Player, text: string)
	player:SetAttribute("NoticeToast", text .. "|" .. os.clock())
end

local function allowed(player: Player): boolean
	local now = os.clock()
	if now - (lastCall[player] or -math.huge) < 0.7 then
		return false
	end
	lastCall[player] = now
	return true
end

------------------------------------------------------------------------------------------------ events
local function refreshEvent()
	local e = L.event(os.time())
	local xp = live.xp or (if e then e.xp else 1)
	local name = live.name or (if e then e.name else "")
	ReplicatedStorage:SetAttribute(C.EVENT_ATTRIBUTE, if e then e.id else "")
	ReplicatedStorage:SetAttribute(C.EVENT_NAME_ATTRIBUTE, name)
	ReplicatedStorage:SetAttribute(C.XP_ATTRIBUTE, math.clamp(xp, 1, 5))
end

local function watchLiveSettings()
	local ok, snapshot = pcall(function()
		return ConfigService:GetConfigAsync()
	end)
	if not ok then
		return -- no live settings: the dates decide
	end
	local function read()
		local xp, name = snapshot:GetValue("xpMultiplier"), snapshot:GetValue("eventName")
		live.xp = if type(xp) == "number" then xp else nil
		live.name = if type(name) == "string" and name ~= "" then name else nil
		refreshEvent()
	end
	snapshot.UpdateAvailable:Connect(function()
		snapshot:Refresh()
		read()
	end)
	read()
end

------------------------------------------------------------------------------------------------ remotes
local function redeem(player: Player, text: any): string
	if not allowed(player) then
		return "Too fast - try again"
	end
	local key = L.code(text)
	if key == nil then
		return "That code doesn't exist"
	end
	local code = C.CODES[key]
	if code.untilTime and os.time() > code.untilTime then
		return "That code has run out"
	end
	local profile = ProfileService.get(player)
	if profile == nil then
		return "Your save is still loading"
	end
	if L.used(profile.Codes, code.bit) then
		return "You already used that code"
	end
	profile.Codes = L.mark(profile.Codes, code.bit)
	ProfileService.changed(player)
	local parts = {}
	if code.sigils > 0 then
		CosmeticsService.give(player, code.sigils)
		table.insert(parts, code.sigils .. " Blood Sigils")
	end
	if code.xp > 0 then
		ProfileService.addXp(player, code.xp)
		table.insert(parts, code.xp .. " XP")
	end
	return "You got " .. table.concat(parts, " and ") .. "!"
end

local function voteKick(player: Player, userId: any)
	if type(userId) ~= "number" or not allowed(player) then
		return
	end
	local target = Players:GetPlayerByUserId(userId)
	if target == nil or target == player or target:GetAttribute("IsOwner") == true then
		return
	end
	local others = #Players:GetPlayers() - 1
	if others + 1 < C.VOTE_MIN_PLAYERS then
		notice(player, "A vote needs at least three players")
		return
	end
	local list = votes[userId] or {}
	votes[userId] = list
	list[player] = true
	local n = 0
	for voter in list do
		if voter.Parent then
			n += 1
		end
	end
	if L.kickPasses(n, others) then
		barred[userId] = true
		votes[userId] = nil
		target:Kick("Your team voted you out of this game.")
		return
	end
	for _, p in Players:GetPlayers() do
		if p ~= target then
			notice(p, string.format("Vote to remove %s: %d of %d", target.DisplayName, n, math.floor(others / 2) + 1))
		end
	end
end

------------------------------------------------------------------------------------------------ AFK
local function checkAfk()
	local players = Players:GetPlayers()
	for _, p in players do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		local pos = if root and root:IsA("BasePart") then root.Position else Vector3.zero
		local points = p:GetAttribute("Points")
		local a = active[p]
		-- only someone who is alive in the world can be away (the menu, downed and dead players are waiting)
		local waiting = root == nil or (p:GetAttribute("LifeState") or "Alive") ~= "Alive"
		if a == nil or waiting or #players < 2 or (a.pos - pos).Magnitude > 2 or a.points ~= points then
			active[p] = { at = os.clock(), pos = pos, points = points, warned = false }
			continue
		end
		local away = os.clock() - a.at
		if away >= C.AFK_TIME then
			p:Kick("You were away too long. Your progress is saved - come back any time!")
		elseif away >= C.AFK_TIME - C.AFK_WARN and not a.warned then
			a.warned = true
			notice(p, "Still there? Move or you'll be sent off in a minute")
		end
	end
end

------------------------------------------------------------------------------------------------ invites
local function invited(player: Player)
	local ok, data = pcall(function()
		return player:GetJoinData()
	end)
	local from = if ok and type(data) == "table" then (data :: any).ReferredByPlayerId else nil
	if type(from) ~= "number" or from == 0 or from == player.UserId then
		return
	end
	local deadline = os.clock() + 30
	while player.Parent and ProfileService.get(player) == nil and os.clock() < deadline do
		task.wait(1)
	end
	local profile = ProfileService.get(player)
	if profile == nil or profile.Referred ~= 0 or profile.Games > 0 or player:GetAttribute("SaveOff") == true then
		return
	end
	profile.Referred = 1
	ProfileService.changed(player)
	CosmeticsService.give(player, C.INVITE_SIGILS)
	notice(player, string.format("Invited by a friend: %d Blood Sigils!", C.INVITE_SIGILS))
	local friend = Players:GetPlayerByUserId(from)
	if friend then
		CosmeticsService.give(friend, C.INVITE_SIGILS)
		notice(friend, string.format("%s joined you: %d Blood Sigils!", player.DisplayName, C.INVITE_SIGILS))
	end
end

function LiveService.init()
	local folder = Instance.new("Folder")
	folder.Name = C.REMOTES_FOLDER
	local redeemFn = Instance.new("RemoteFunction")
	redeemFn.Name = "Redeem"
	redeemFn.OnServerInvoke = redeem
	redeemFn.Parent = folder
	local prestige = Instance.new("RemoteEvent")
	prestige.Name = "Prestige"
	prestige.OnServerEvent:Connect(function(player: Player)
		if allowed(player) and ProfileService.prestige(player) then
			CosmeticsService.give(player, C.PRESTIGE_SIGILS)
			notice(player, "Prestige! You rise again at rank 1")
		end
	end)
	prestige.Parent = folder
	local kick = Instance.new("RemoteEvent")
	kick.Name = "VoteKick"
	kick.OnServerEvent:Connect(voteKick)
	kick.Parent = folder
	folder.Parent = ReplicatedStorage
end

function LiveService.start()
	if started then
		return
	end
	started = true
	refreshEvent()
	task.spawn(watchLiveSettings)
	local function joined(player: Player)
		if barred[player.UserId] then
			player:Kick("This team voted you out. Try another server.")
			return
		end
		task.spawn(invited, player)
	end
	Players.PlayerAdded:Connect(joined)
	for _, p in Players:GetPlayers() do
		joined(p)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		lastCall[player] = nil
		active[player] = nil
		votes[player.UserId] = nil
		for _, list in votes do
			list[player] = nil
		end
	end)
	task.spawn(function()
		local n = 0
		while true do
			task.wait(5)
			checkAfk()
			n += 1
			if n % 12 == 0 then
				refreshEvent()
			end
		end
	end)
end

return LiveService
