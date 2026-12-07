--!strict
-- CutsceneService (server, D-128): plays STORY cutscenes (CutsceneConfig) to every player at once.
--   play(ids, onDone): ReplicatedStorage.Cutscene gets Queue ("a,b,c") and StartAt (server time + FIRST_DELAY); every
--   client (CutscenePlayer) runs the same timeline from that clock, so a party watches together and a late joiner
--   drops in at the right moment. While it plays: players carry InCutscene (no damage: a PlayerStateService filter),
--   their characters and every zombie are anchored, and spawning is paused. It ends when the queue runs out or when
--   more than half of the players voted skip (Skip remote, once per player per queue). Then everything is released
--   and onDone runs.
-- Security: the only client input is a skip vote with no arguments (rate-limited, one per player).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Cutscene = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CutsceneConfig"))
local C, L = Cutscene.config, Cutscene.logic

local CutsceneService = {}

type Deps = {
	setPaused: (boolean) -> (),
	aliveZombies: () -> { any },
	addDamageFilter: ((Player, number) -> number) -> (),
}

local deps: Deps? = nil
local folder: Folder
local token = 0
local playing = false
local votes: { [Player]: boolean } = {}
local frozen: { BasePart } = {}
local finish: (() -> ())? = nil

local function anchorAll()
	for _, p in Players:GetPlayers() do
		p:SetAttribute(C.ATTRIBUTE_IN, true)
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and not root.Anchored then
			root.Anchored = true
			table.insert(frozen, root)
		end
	end
	local d = deps
	if d then
		for _, h in d.aliveZombies() do
			local root = h.root
			if typeof(root) == "Instance" and root:IsA("BasePart") and not root.Anchored then
				root.Anchored = true
				table.insert(frozen, root)
			end
		end
	end
end

local function release()
	for _, part in frozen do
		if part.Parent then
			part.Anchored = false
		end
	end
	table.clear(frozen)
	for _, p in Players:GetPlayers() do
		p:SetAttribute(C.ATTRIBUTE_IN, nil)
	end
end

local function stop(my: number)
	if my ~= token or not playing then
		return
	end
	playing = false
	token += 1
	folder:SetAttribute("Queue", nil)
	folder:SetAttribute("StartAt", nil)
	folder:SetAttribute("Votes", 0)
	table.clear(votes)
	release()
	local d = deps
	if d then
		d.setPaused(false)
	end
	local f = finish
	finish = nil
	if f then
		task.spawn(f)
	end
end

local function needVotes(): number
	return L.skipNeed(#Players:GetPlayers())
end

-- Plays scenes in order; onDone runs once when they end or are skipped. Returns false when nothing can play.
function CutsceneService.play(ids: { string }, onDone: (() -> ())?): boolean
	local q: { string } = {}
	for _, id in ids do
		if C.SCENES[id] then
			table.insert(q, id)
		end
	end
	if #q == 0 then
		if onDone then
			task.spawn(onDone)
		end
		return false
	end
	if playing then
		stop(token)
	end
	token += 1
	local my = token
	playing = true
	finish = onDone
	table.clear(votes)
	folder:SetAttribute("Votes", 0)
	folder:SetAttribute("Need", needVotes())
	folder:SetAttribute("StartAt", Workspace:GetServerTimeNow() + C.FIRST_DELAY)
	folder:SetAttribute("Queue", table.concat(q, ","))
	local d = deps
	if d then
		d.setPaused(true)
	end
	anchorAll()
	task.delay(C.FIRST_DELAY + L.queueLength(q) + 0.3, stop, my)
	-- zombies that were mid-spawn when it started get frozen too
	task.delay(1, function()
		if my == token and playing then
			anchorAll()
		end
	end)
	return true
end

function CutsceneService.isPlaying(): boolean
	return playing
end

-- New game / wipe: drop the scene without running its onDone.
function CutsceneService.cancel()
	if playing then
		finish = nil
		stop(token)
	end
end

function CutsceneService.setDeps(d: Deps)
	deps = d
	d.addDamageFilter(function(player: Player, amount: number): number
		return if playing and player:GetAttribute(C.ATTRIBUTE_IN) == true then 0 else amount
	end)
end

function CutsceneService.init()
	local f = Instance.new("Folder")
	f.Name = C.FOLDER
	f:SetAttribute("Votes", 0)
	f:SetAttribute("Need", 1)
	local skip = Instance.new("RemoteEvent")
	skip.Name = C.SKIP_REMOTE
	skip.Parent = f
	f.Parent = ReplicatedStorage
	folder = f
	local last: { [Player]: number } = {}
	skip.OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		if not playing or votes[player] or now - (last[player] or -math.huge) < 0.5 then
			return
		end
		last[player] = now
		votes[player] = true
		local n = 0
		for p in votes do
			if p.Parent == Players then
				n += 1
			end
		end
		folder:SetAttribute("Votes", n)
		folder:SetAttribute("Need", needVotes())
		if n >= needVotes() then
			stop(token)
		end
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		votes[p] = nil
		last[p] = nil
		if playing then
			folder:SetAttribute("Need", math.max(1, L.skipNeed(#Players:GetPlayers() - 1)))
		end
	end)
	-- a player who spawns during a scene is held too
	Players.PlayerAdded:Connect(function(p: Player)
		p.CharacterAdded:Connect(function()
			if playing then
				task.wait(0.5)
				if playing then
					anchorAll()
				end
			end
		end)
	end)
end

function CutsceneService.start() end

return CutsceneService
