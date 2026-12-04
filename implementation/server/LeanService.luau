--!strict
-- LeanService (server, D-048): other players see your shoulder peek as a body tilt.
-- The client sends LeanRemotes.LeanIntent (UnreliableRemoteEvent): (lean: integer -SEND_STEPS..SEND_STEPS), only when it
-- changes and at most every SEND_INTERVAL. The server checks it (PeekLogic.sanitize: type, finite, whole, range), drops
-- messages faster than SERVER_MIN_INTERVAL, forces 0 for anyone not Alive, and writes the character attribute
-- Lean = value / SEND_STEPS (-1..1). Cosmetic only: hit detection never reads it (shots already start at the camera).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PeekConfig = require(Shared:WaitForChild("PeekConfig"))
local PeekLogic = require(Shared:WaitForChild("PeekLogic"))

local LeanService = {}
local initialised = false
local started = false
local remote: UnreliableRemoteEvent
local lastMessage: { [Player]: number } = {}

local function setLean(player: Player, value: number)
	local character = player.Character
	if character then
		character:SetAttribute(PeekConfig.LEAN_ATTRIBUTE, value / PeekConfig.SEND_STEPS)
	end
end

local function onIntent(player: Player, value: any)
	local t = os.clock()
	if t - (lastMessage[player] or -math.huge) < PeekConfig.SERVER_MIN_INTERVAL then
		return
	end
	lastMessage[player] = t
	local lean = PeekLogic.sanitize(value, PeekConfig.SEND_STEPS)
	if lean == nil then
		return
	end
	if player:GetAttribute("LifeState") ~= nil and player:GetAttribute("LifeState") ~= "Alive" then
		lean = 0
	end
	setLean(player, lean)
end

function LeanService.init()
	if initialised then
		return
	end
	initialised = true
	local folder = ReplicatedStorage:FindFirstChild(PeekConfig.REMOTES_FOLDER)
	if folder == nil then
		local f = Instance.new("Folder")
		f.Name = PeekConfig.REMOTES_FOLDER
		f.Parent = ReplicatedStorage
		folder = f
	end
	local old = (folder :: Instance):FindFirstChild(PeekConfig.REMOTE_NAME)
	if old then
		old:Destroy()
	end
	local r = Instance.new("UnreliableRemoteEvent")
	r.Name = PeekConfig.REMOTE_NAME
	r.Parent = folder
	remote = r
end

function LeanService.start()
	assert(initialised, "[LeanService] start() called before init()")
	if started then
		return
	end
	started = true
	remote.OnServerEvent:Connect(onIntent)
	local function watch(player: Player)
		player:GetAttributeChangedSignal("LifeState"):Connect(function()
			if player:GetAttribute("LifeState") ~= "Alive" then
				setLean(player, 0)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		lastMessage[player] = nil
	end)
end

return LeanService
