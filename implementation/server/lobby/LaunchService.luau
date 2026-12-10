--!strict
-- LaunchService (D-117, lobby place only): after the START countdown, sends every member of the party to a new
-- private (reserved) match server with the match ticket in the teleport data. Retries TELEPORT_RETRIES times, then
-- tells the party "Could not start the match" and keeps it together. Until the experience is published
-- (LobbyConfig.MATCH_PLACE_ID = 0) it refuses politely instead of failing.

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local LobbyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LobbyConfig"))
local PartyService = require(script.Parent:WaitForChild("PartyService"))

local LaunchService = {}

local function members(party: any): { Player }
	local list: { Player } = {}
	for _, uid in party.members do
		local p = Players:GetPlayerByUserId(uid)
		if p then
			table.insert(list, p)
		end
	end
	return list
end

local function tellAll(list: { Player }, text: string)
	for _, p in list do
		PartyService.notify(p, text)
	end
end

function LaunchService.launch(party: any)
	local list = members(party)
	if #list == 0 then
		return
	end
	if LobbyConfig.MATCH_PLACE_ID <= 0 then
		PartyService.cancelStart(party)
		tellAll(list, "Publish the game to start matches (no Match place id yet).")
		return
	end
	local ticket = { mode = party.pick.mode, map = party.pick.map, opt = party.pick.opt, p = party.id }
	local options = Instance.new("TeleportOptions")
	options.ShouldReserveServer = true
	options:SetTeleportData({ [LobbyConfig.TICKET_KEY] = ticket })
	party.started = true -- nobody joins while the teleport runs
	for attempt = 1, LobbyConfig.TELEPORT_RETRIES do
		local result: TeleportAsyncResult? = nil
		local ok, err = pcall(function()
			result = TeleportService:TeleportAsync(LobbyConfig.MATCH_PLACE_ID, list, options)
		end)
		if ok then
			-- D-135: remember where they went, so friends can follow (OpenServersService)
			local code = if result then result.ReservedServerAccessCode else nil
			if code and code ~= "" then
				for _, p in list do
					local userId, host = p.UserId, p.DisplayName
					task.spawn(function()
						pcall(function()
							MemoryStoreService:GetHashMap(LobbyConfig.MATCH_MAP):SetAsync(
								tostring(userId),
								{ code = code, host = host, ticket = ticket },
								LobbyConfig.MATCH_EXPIRY
							)
						end)
					end)
				end
			end
			PartyService.markStarted(party, true)
			return
		end
		warn(string.format("[LaunchService] teleport try %d failed: %s", attempt, tostring(err)))
		task.wait(1 + attempt)
		list = members(party)
		if #list == 0 then
			return
		end
	end
	PartyService.markStarted(party, false)
	tellAll(list, "Could not start the match, try again.")
end

function LaunchService.init()
	TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult, message: string)
		warn(string.format("[LaunchService] %s: %s %s", player.Name, tostring(result), message))
		local party = PartyService.partyOf(player)
		if party and party.started then
			PartyService.markStarted(party, false)
		end
		PartyService.notify(player, "Could not start the match, try again.")
	end)
end

function LaunchService.start() end

return LaunchService
