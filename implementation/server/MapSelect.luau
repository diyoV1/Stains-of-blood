--!strict
-- MapSelect (owner request 2026-12-05: "select the map I'm on"; owner chose "all maps in one place", D-065).
-- A place built from maps/all-maps.project.json holds every map in ServerStorage.Maps.<MapId>:
--   Map (the map folder), LightingFx (Atmosphere / Bloom / ColorCorrection / Sky ... to move into Lighting),
--   LightingProps (StringValue: JSON of Lighting properties), attributes DisplayName, Blurb, Order.
-- When that folder exists and Workspace.Map does not, Main.server calls MapSelect.resolve() BEFORE any service:
--   * it publishes ReplicatedStorage.MapSelect (attribute Maps = JSON list, Pending = true) + RemoteEvent Choose,
--   * waits for the first valid Choose(mapId) from any player (validated: string, known id, rate-limited),
--   * moves that map to Workspace.Map, applies its lighting, destroys the other maps, sets Pending = false and
--     ReplicatedStorage attribute CurrentMap.
-- A place with a fixed Workspace.Map (the single-map builds) skips all this. Main.server sets ReplicatedStorage
-- attribute ServerReady once every service has started; clients wait for it before starting the game HUD.

local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local DifficultyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DifficultyConfig"))
local StoryConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StoryConfig")) -- D-107
local DeathmatchConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DeathmatchConfig")) -- D-103
local LobbyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LobbyConfig")) -- D-117
local LiveConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LiveConfig")) -- D-134
local MatchTicket = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MatchTicket")) -- D-117

local MapSelect = {}

type Entry = { id: string, name: string, blurb: string, order: number }

local function entries(maps: Instance): { Entry }
	local list: { Entry } = {}
	for _, f in maps:GetChildren() do
		if f:FindFirstChild("Map") then
			local name = f:GetAttribute("DisplayName")
			local blurb = f:GetAttribute("Blurb")
			local order = f:GetAttribute("Order")
			table.insert(list, {
				id = f.Name,
				name = if type(name) == "string" then name else f.Name,
				blurb = if type(blurb) == "string" then blurb else "",
				order = if type(order) == "number" then order else 99,
				mode = if type(f:GetAttribute("Mode")) == "string" then f:GetAttribute("Mode") else "Zombies", -- D-103
			})
		end
	end
	table.sort(list, function(a, b)
		return a.order < b.order
	end)
	return list
end

local function toValue(prop: string, v: any): any
	if type(v) == "table" and #v == 3 and type(v[1]) == "number" then
		return Color3.new(v[1], v[2], v[3])
	end
	if type(v) == "string" and prop == "Technology" then
		return (Enum.Technology :: any)[v]
	end
	return v
end

local function applyLighting(entry: Instance)
	local props = entry:FindFirstChild("LightingProps")
	if props and props:IsA("StringValue") then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, props.Value)
		if ok and type(decoded) == "table" then
			for prop, v in decoded do
				local set, err = pcall(function()
					(Lighting :: any)[prop] = toValue(prop, v)
				end)
				if not set then
					-- e.g. Technology is not settable from scripts: the place's own Lighting keeps its value
					warn(string.format("[MapSelect] Lighting.%s not applied (%s)", tostring(prop), tostring(err)))
				end
			end
		end
	end
	local fx = entry:FindFirstChild("LightingFx")
	if fx then
		for _, old in Lighting:GetChildren() do
			if old:IsA("PostEffect") or old:IsA("Atmosphere") or old:IsA("Sky") or old:IsA("Clouds") then
				old:Destroy()
			end
		end
		for _, child in fx:GetChildren() do
			child.Parent = Lighting
		end
	end
end

-- Blocks until a map is chosen (only when the place holds ServerStorage.Maps and no Workspace.Map).
-- Returns the chosen map id, or nil when this place has a fixed map.
function MapSelect.resolve(): string?
	local maps = ServerStorage:FindFirstChild("Maps")
	if maps == nil or Workspace:FindFirstChild("Map") then
		return nil
	end
	local list = entries(maps)
	if #list == 0 then
		return nil
	end
	-- no map yet: nobody spawns (they would fall into the void); PlayerStateService loads characters after
	Players.CharacterAutoLoads = false
	local folder = Instance.new("Folder")
	folder.Name = "MapSelect"
	folder:SetAttribute("Maps", HttpService:JSONEncode(list))
	folder:SetAttribute("Pending", true)
	local choose = Instance.new("RemoteEvent")
	choose.Name = "Choose"
	choose.Parent = folder
	folder.Parent = ReplicatedStorage

	local chosen: string? = nil
	local lastTry: { [Player]: number } = {}
	local signal = Instance.new("BindableEvent")
	local difficulty = DifficultyConfig.DEFAULT
	local storyChapter: number? = nil
	-- One choice, from the menu remote or from a lobby ticket (D-117). Returns whether it was taken.
	local function tryChoose(id: any, wanted: any, mode: any): boolean
		if chosen ~= nil or type(id) ~= "string" or #id > 64 then
			return false
		end
		local entry = maps:FindFirstChild(id)
		if entry == nil or entry:FindFirstChild("Map") == nil then
			return false
		end
		chosen = id
		-- D-094: the difficulty comes with the map choice (unknown -> Normal)
		if DifficultyConfig.logic.isValid(wanted) then
			difficulty = wanted
		end
		-- D-103: a PvP map comes with its rules instead (unknown -> free-for-all)
		if DeathmatchConfig.logic.isRules(wanted) then
			ReplicatedStorage:SetAttribute(DeathmatchConfig.RULES_ATTRIBUTE, wanted)
		end
		-- D-107: STORY mode (3rd argument "story"); only for the chapter's own map, anything else plays normal rounds
		storyChapter = StoryConfig.logic.chapterFor(id, mode, nil)
		signal:Fire()
		return true
	end
	-- D-134: with several players here the map is a vote: the first pick starts MAP_VOTE_TIME s (shorter once everyone
	-- has picked). `Vote` (attribute) = the standings, for the menu.
	local ballots: { [Player]: { id: string, wanted: any, mode: any } } = {}
	local voteEnds: number? = nil
	local function runVote(first: string)
		voteEnds = os.clock() + LiveConfig.MAP_VOTE_TIME
		while chosen == nil and os.clock() < (voteEnds :: number) do
			local voted, here = {}, Players:GetPlayers()
			for p, b in ballots do
				if p.Parent then
					voted[p] = b.id
				end
			end
			local count: { [string]: number } = {}
			local n = 0
			for _, id in voted do
				count[id] = (count[id] or 0) + 1
				n += 1
			end
			local parts = {}
			for _, e in list do
				if count[e.id] then
					table.insert(parts, e.name .. " " .. count[e.id])
				end
			end
			local left = math.ceil((voteEnds :: number) - os.clock())
			folder:SetAttribute("Vote", string.format("VOTE  %s  -  %d s", table.concat(parts, "  ·  "), left))
			if n >= #here then
				break
			end
			task.wait(0.5)
		end
		folder:SetAttribute("Vote", nil)
		local voted = {}
		for p, b in ballots do
			if p.Parent then
				voted[p] = b.id
			end
		end
		local winner = LiveConfig.logic.mapWinner(voted, first)
		for _, b in ballots do
			if b.id == winner then
				tryChoose(b.id, b.wanted, b.mode)
				return
			end
		end
		tryChoose(first, nil, nil)
	end
	local conn = choose.OnServerEvent:Connect(function(player: Player, id: any, wanted: any, mode: any)
		local now = os.clock()
		if now - (lastTry[player] or -math.huge) < 0.5 then
			return
		end
		lastTry[player] = now
		if #Players:GetPlayers() < 2 then
			tryChoose(id, wanted, mode)
			return
		end
		local entry = if type(id) == "string" and #id <= 64 then maps:FindFirstChild(id) else nil
		if chosen ~= nil or entry == nil or entry:FindFirstChild("Map") == nil then
			return
		end
		ballots[player] = { id = id, wanted = wanted, mode = mode }
		if voteEnds == nil then
			runVote(id)
		end
	end)
	-- D-117: a party sent here from the lobby carries a match ticket in its teleport data. The client can edit
	-- teleport data, so the ticket is validated like a menu choice (choices only, nothing else is trusted).
	local known: any = {
		mapMode = {},
		isDifficulty = DifficultyConfig.logic.isValid,
		isRules = DeathmatchConfig.logic.isRules,
		isStoryMap = function(m: string): boolean
			return StoryConfig.logic.chapterFor(m, StoryConfig.MODE_ID, nil) ~= nil
		end,
	}
	for _, e in list do
		known.mapMode[e.id] = if (e :: any).mode == "Deathmatch" then "Deathmatch" else "Zombies"
	end
	local function readTicket(player: Player)
		if chosen ~= nil then
			return
		end
		local ok, data = pcall(function()
			return player:GetJoinData().TeleportData
		end)
		if not ok or type(data) ~= "table" then
			return
		end
		local ticket = MatchTicket.validate((data :: any)[LobbyConfig.TICKET_KEY], known)
		if ticket and tryChoose(MatchTicket.toChoice(ticket, StoryConfig.MODE_ID)) then
			folder:SetAttribute("FromLobby", true)
			if ticket.p then
				ReplicatedStorage:SetAttribute("PartyId", ticket.p) -- ReturnService sends the party back together
			end
			print("[MapSelect] lobby ticket from " .. player.Name)
		end
	end
	local joinConn = Players.PlayerAdded:Connect(readTicket)
	for _, p in Players:GetPlayers() do
		task.spawn(readTicket, p)
	end
	print(string.format("[MapSelect] waiting for a map choice (%d maps)", #list))
	if chosen == nil then
		signal.Event:Wait()
	end
	conn:Disconnect()
	joinConn:Disconnect()
	signal:Destroy()

	local id = chosen :: string
	local entry = maps:FindFirstChild(id) :: Instance
	local map = entry:FindFirstChild("Map") :: Instance
	map.Parent = Workspace
	applyLighting(entry)
	maps:Destroy() -- the other maps' tagged markers must not reach MapMarkers
	folder:SetAttribute("Pending", false)
	ReplicatedStorage:SetAttribute("CurrentMap", id)
	ReplicatedStorage:SetAttribute(DifficultyConfig.ATTRIBUTE, difficulty)
	local mode = entry:GetAttribute("Mode") -- D-090: "Deathmatch" maps run the PvP mode (Main.server reads this)
	ReplicatedStorage:SetAttribute("GameMode", if type(mode) == "string" then mode else "Zombies")
	if storyChapter and mode == nil then
		ReplicatedStorage:SetAttribute(StoryConfig.ATTRIBUTE, storyChapter) -- D-107 StoryService runs the chapter
	end
	print("[MapSelect] map: " .. id .. ", difficulty: " .. difficulty)
	return id
end

return MapSelect
