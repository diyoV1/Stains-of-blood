--!strict
-- ReturnService (D-117, match side): BACK TO LOBBY. A player who asks is teleported to the lobby place with the
-- party id the match came with (ReplicatedStorage attribute PartyId, set by MapSelect from the lobby ticket), so the
-- party re-forms there (InviteService reads it). Only the asking player moves: nobody can send someone else.
-- Until the experience is published (LobbyConfig.LOBBY_PLACE_ID = 0) the button is hidden (attribute LobbyReturn).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local LobbyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LobbyConfig"))

local ReturnService = {}

local REMOTE = "BackToLobby"
local COOLDOWN = 3

local lastTry: { [Player]: number } = {}
local sending: { [Player]: boolean } = {}

local function remotes(): Folder
	local f = ReplicatedStorage:FindFirstChild(LobbyConfig.REMOTES_FOLDER)
	if f == nil then
		f = Instance.new("Folder")
		f.Name = LobbyConfig.REMOTES_FOLDER
		f.Parent = ReplicatedStorage
	end
	return f :: Folder
end

local function send(player: Player)
	local data: { [string]: any } = {}
	local partyId = ReplicatedStorage:GetAttribute("PartyId")
	if type(partyId) == "string" then
		data[LobbyConfig.PARTY_KEY] = partyId
	end
	local options = Instance.new("TeleportOptions")
	options:SetTeleportData(data)
	for attempt = 1, LobbyConfig.TELEPORT_RETRIES do
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(LobbyConfig.LOBBY_PLACE_ID, { player }, options)
		end)
		if ok then
			return
		end
		warn(string.format("[ReturnService] teleport try %d failed: %s", attempt, tostring(err)))
		task.wait(1)
	end
	sending[player] = nil
end

function ReturnService.init()
	local remote = Instance.new("RemoteEvent")
	remote.Name = REMOTE
	remote.Parent = remotes()
	ReplicatedStorage:SetAttribute("LobbyReturn", LobbyConfig.LOBBY_PLACE_ID > 0)
	remote.OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		if now - (lastTry[player] or -math.huge) < COOLDOWN or sending[player] then
			return
		end
		lastTry[player] = now
		if LobbyConfig.LOBBY_PLACE_ID <= 0 then
			return
		end
		sending[player] = true
		task.spawn(send, player)
	end)
	TeleportService.TeleportInitFailed:Connect(function(player: Player)
		sending[player] = nil
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastTry[player] = nil
		sending[player] = nil
	end)
end

function ReturnService.start() end

return ReturnService
