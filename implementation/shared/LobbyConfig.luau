--!strict
-- LobbyConfig (D-117): numbers and names for the lobby, parties and the open-servers list. Our own Roblox design
-- [ROBLOX]; nothing here comes from BO3. Design: architecture/lobby.md.

local LobbyConfig = {}

-- Party (= "server" in the PLAY menu) size per mode. Story plays like zombies (co-op).
LobbyConfig.PARTY_MAX = table.freeze({ Zombies = 4, Story = 4, Versus = 8 })
LobbyConfig.MODES = table.freeze({ "Zombies", "Story", "Versus" })
LobbyConfig.DEFAULT_MODE = "Zombies"

-- The maps of the Match place (same ids as maps/tools/build_all_maps.py MAPS; a unit test keeps them in step).
-- mapMode "Deathmatch" = a Versus map. The lobby has no map files, so it validates picks against this list.
LobbyConfig.MAPS = table.freeze({
	table.freeze({ id = "Hollowmere", name = "Hollowmere", mapMode = "Zombies" }),
	table.freeze({ id = "Zone7", name = "Zone-7", mapMode = "Zombies" }),
	table.freeze({ id = "Ashfall", name = "Ashfall Depot", mapMode = "Zombies" }), -- D-128
	table.freeze({ id = "TestArena", name = "Test Arena", mapMode = "Zombies" }),
	table.freeze({ id = "ThePit", name = "The Pit", mapMode = "Deathmatch" }),
	table.freeze({ id = "CinderWorks", name = "Cinder Works", mapMode = "Deathmatch" }), -- D-135
	table.freeze({ id = "DrownedCourt", name = "Drowned Court", mapMode = "Deathmatch" }),
})

LobbyConfig.START_COUNTDOWN = 5 -- s between START and the teleport
LobbyConfig.TELEPORT_RETRIES = 3

-- Open-servers list (MemoryStoreSortedMap). A party with FILL on and a free slot is written every OPEN_REFRESH s
-- and expires after OPEN_EXPIRY s if its lobby server stops refreshing it (crash, shutdown).
LobbyConfig.OPEN_MAP = "OpenServers"
LobbyConfig.OPEN_REFRESH = 5
LobbyConfig.OPEN_EXPIRY = 30
LobbyConfig.OPEN_LIST_MAX = 100
LobbyConfig.MATCH_MAP = "FriendMatches" -- D-135 MemoryStoreHashMap: user id -> the match server they were sent to
LobbyConfig.MATCH_EXPIRY = 5400 -- s
LobbyConfig.FRIENDS_CHECKED = 5 -- online friends looked up per list request
LobbyConfig.LIST_COOLDOWN = 3 -- s between two list requests from one player

-- Remotes (ReplicatedStorage.LobbyRemotes) and replicated state (ReplicatedStorage.Parties.<partyId> attributes).
LobbyConfig.REMOTES_FOLDER = "LobbyRemotes"
LobbyConfig.PARTIES_FOLDER = "Parties"
LobbyConfig.REMOTE_RATE = 4 -- intents per second per player per remote

-- Place ids, filled after the owner publishes the experience (0 = not published: teleports are refused politely).
LobbyConfig.LOBBY_PLACE_ID = 0
LobbyConfig.MATCH_PLACE_ID = 0

-- Teleport data key that carries a match ticket / a party id.
LobbyConfig.TICKET_KEY = "sobTicket"
LobbyConfig.PARTY_KEY = "p"

return table.freeze(LobbyConfig)
