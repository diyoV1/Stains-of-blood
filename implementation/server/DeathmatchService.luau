--!strict
-- DeathmatchService (server, D-090; owner 2026-12-05: "start working on the pvp mode with a small death match map").
-- Runs instead of the zombie services when the chosen map's Mode is "Deathmatch" (Main.server decides).
--   * Spawning: a player spawns when they leave the menu (RoundRemotes.PlayerReady), at the DMSpawns point farthest
--     from every living enemy, with one random primary + the sidearm (full ammo) and SPAWN_SHIELD s of protection
--     (ends early when they hit someone). Death -> RESPAWN_DELAY s -> respawn.
--   * Damage: DamageService's player-hit hook. Server raycast (the same validated shot path as zombies), damage from
--     DeathmatchConfig.logic.damage. D-135: HitRewind adds lag compensation.
--   * Health regen after REGEN_DELAY s without damage.
--   * Score: player attributes DMKills / DMDeaths; ReplicatedStorage.Deathmatch attributes State ("Playing" /
--     "Results"), EndsAt (server time), KillLimit, Leader, Winner; RemoteEvent KillFeed (killer, victim, weaponId,
--     headshot) to everyone. First to KILL_LIMIT or the leader at TIME_LIMIT wins; results show for RESULTS_TIME s,
--     then the scores reset and everyone respawns.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeathmatchConfig = require(Shared:WaitForChild("DeathmatchConfig"))
local RoundConfig = require(Shared:WaitForChild("RoundConfig"))
local WeaponMath = require(Shared:WaitForChild("WeaponMath"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local WeaponService = require(script.Parent:WaitForChild("WeaponService"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))
local CosmeticsService = require(script.Parent:WaitForChild("CosmeticsService"))
local HitRewind = require(script.Parent:WaitForChild("HitRewind"))
local CharacterService = require(script.Parent:WaitForChild("CharacterService"))

local C = DeathmatchConfig
local L = DeathmatchConfig.logic

local DeathmatchService = {}

local initialised, started = false, false
local folder: Folder? = nil
local killFeed: RemoteEvent? = nil
local spawns: { BasePart } = {}
local ready: { [Player]: boolean } = {}
local shieldUntil: { [Player]: number } = {}
local lastHit: { [Player]: number } = {}
local lastAttacker: { [Player]: { player: Player, at: number, weaponId: string, head: boolean } } = {}
local credited: { [Model]: boolean } = {}
local spawnToken: { [Player]: number } = {}
local state = "Playing"
local matchStart = 0
local rules = C.DEFAULT_RULES -- D-103: "ffa" | "gungame" (read at start)
local limit = C.KILL_LIMIT

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function humanoidOf(player: Player): Humanoid?
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if h and h.Health > 0 then
		return h
	end
	return nil
end

local function stat(player: Player, name: string): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

local function teamOf(player: Player): number
	return stat(player, C.TEAM_ATTRIBUTE)
end

-- D-135: the sides' scores live on the folder (a player who leaves keeps their kills on the board).
local function teamScores(): { number }
	local f = folder :: Folder
	return { (f:GetAttribute("Team1") :: number?) or 0, (f:GetAttribute("Team2") :: number?) or 0 }
end

local function joinTeam(player: Player)
	if rules ~= "team" then
		return
	end
	local sizes = { 0, 0 }
	for _, p in Players:GetPlayers() do
		local t = if p ~= player then teamOf(p) else 0
		if sizes[t] then
			sizes[t] += 1
		end
	end
	player:SetAttribute(C.TEAM_ATTRIBUTE, L.teamFor(sizes, teamScores()))
end

local function sameTeam(a: Player, b: Player): boolean
	return rules == "team" and teamOf(a) ~= 0 and teamOf(a) == teamOf(b)
end

local function refreshLeader()
	local scores = {}
	for _, p in Players:GetPlayers() do
		table.insert(scores, { name = p.Name, kills = stat(p, "DMKills"), deaths = stat(p, "DMDeaths") })
	end
	local lead = L.leader(scores)
	if folder then
		folder:SetAttribute("Leader", if lead and lead.kills > 0 then lead.name else "")
	end
	return lead
end

local function pickSpawn(player: Player): CFrame
	local pos: { { number } } = {}
	for _, s in spawns do
		table.insert(pos, { s.Position.X, s.Position.Y, s.Position.Z })
	end
	local enemies: { { number } } = {}
	for _, p in Players:GetPlayers() do
		local root = p ~= player
			and not sameTeam(p, player)
			and humanoidOf(p)
			and (p.Character :: Model):FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(enemies, { root.Position.X, root.Position.Y, root.Position.Z })
		end
	end
	local i = L.pickSpawn(pos, enemies, math.random(1, math.max(1, #spawns)))
	local s = spawns[i]
	if s == nil then
		return CFrame.new(0, 10, 0)
	end
	-- face the middle of the map (whatever way the marker points)
	local middle = Vector3.zero
	for _, m in spawns do
		middle += m.Position / #spawns
	end
	local at = s.Position + Vector3.new(0, 3, 0)
	return CFrame.lookAt(at, Vector3.new(middle.X, at.Y, middle.Z + 0.01))
end

local function spawnPlayer(player: Player)
	if not player.Parent or not ready[player] then
		return
	end
	spawnToken[player] = (spawnToken[player] or 0) + 1
	local token = spawnToken[player]
	CharacterService.load(player)
	if spawnToken[player] ~= token or not player.Parent then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character == nil or humanoid == nil then
		return
	end
	humanoid.MaxHealth = C.MAX_HEALTH
	humanoid.Health = C.MAX_HEALTH
	character:PivotTo(pickSpawn(player))
	shieldUntil[player] = os.clock() + C.SPAWN_SHIELD
	lastHit[player] = -math.huge
	lastAttacker[player] = nil
	if rules == "gungame" then
		WeaponService.giveLoadout(player, { L.gunFor(stat(player, "DMKills")) }) -- D-103: your place on the ladder
	else
		local primary = L.primaryFor(player:GetAttribute("MainGun"), C.PRIMARIES[math.random(1, #C.PRIMARIES)]) -- D-119
		WeaponService.giveLoadout(player, { primary, C.SIDEARM })
	end
	humanoid.Died:Connect(function()
		WeaponService.take(player)
		if not credited[character] then
			-- a death nobody caused directly (fall, reset): credit the last attacker within 8 s, else a suicide
			local a = lastAttacker[player]
			local killer = if a and os.clock() - a.at < 8 and a.player.Parent then a.player else nil
			DeathmatchService.recordKill(killer, player, if a then a.weaponId else "", false)
		end
		credited[character] = nil
		task.delay(C.RESPAWN_DELAY, function()
			if spawnToken[player] == token and state == "Playing" then
				spawnPlayer(player)
			end
		end)
	end)
end

function DeathmatchService.recordKill(killer: Player?, victim: Player, weaponId: string, head: boolean)
	victim:SetAttribute("DMDeaths", stat(victim, "DMDeaths") + 1)
	if killer and killer ~= victim then -- D-120: the killer's kill FX on the body
		local char = victim.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local ok, KillFx =
				pcall(require, (script.Parent :: Instance):FindFirstChild("KillFxService") :: ModuleScript)
			if ok and KillFx then
				KillFx.play(killer, root.Position, head)
			end
		end
	end
	if killer and killer ~= victim and state == "Playing" then
		if rules == "team" and folder and teamOf(killer) ~= 0 then
			local key = "Team" .. teamOf(killer)
			folder:SetAttribute(key, ((folder:GetAttribute(key) :: number?) or 0) + 1)
		end
		local kills = stat(killer, "DMKills") + 1
		killer:SetAttribute("DMKills", kills)
		ProfileService.addXp(killer, C.XP_KILL) -- D-132
		-- D-103 Gun Game: the next gun right away (the winning kill ends the match instead)
		if rules == "gungame" and kills < limit and humanoidOf(killer) then
			task.defer(WeaponService.giveLoadout, killer, { L.gunFor(kills) })
		end
	end
	refreshLeader()
	local feed = killFeed
	if feed then
		feed:FireAllClients(if killer then killer.Name else "", victim.Name, weaponId, head)
	end
end

-- DamageService hook: one bullet from `shooter` hit `victim`'s character part `partName`.
local function onPlayerHit(
	shooter: Player,
	victim: Player,
	def: any,
	distance: number,
	partName: string,
	_hitPos: Vector3
): string?
	if state ~= "Playing" then
		return nil
	end
	local shooterHum = humanoidOf(shooter)
	local humanoid = humanoidOf(victim)
	if shooterHum == nil or humanoid == nil or sameTeam(shooter, victim) then
		return nil
	end
	shieldUntil[shooter] = 0 -- firing at someone ends your own spawn shield
	if os.clock() < (shieldUntil[victim] or 0) then
		return nil
	end
	local location = WeaponMath.locationOf(partName)
	if partName == "UpperTorso" or partName == "LowerTorso" then
		location = "torso_upper" -- R15 torso parts (WeaponMath's names are the zombie rig's)
	end
	local amount = L.damage(def.DAMAGE or 0, WeaponMath.falloff(def, distance), location)
	if amount <= 0 then
		return nil
	end
	local head = location == "head"
	lastHit[victim] = os.clock()
	lastAttacker[victim] = { player = shooter, at = os.clock(), weaponId = def.id or "", head = head }
	local character = victim.Character :: Model
	local killed = humanoid.Health - amount <= 0
	if killed then
		credited[character] = true
		humanoid.Health = 0
		DeathmatchService.recordKill(shooter, victim, def.id or "", head)
		return if head then "headkill" else "kill"
	end
	humanoid.Health -= amount
	return if head then "head" else "hit"
end

local function resetMatch()
	for _, p in Players:GetPlayers() do
		p:SetAttribute("DMKills", 0)
		p:SetAttribute("DMDeaths", 0)
	end
	state = "Playing"
	matchStart = now()
	local f = folder :: Folder
	f:SetAttribute("Winner", "")
	f:SetAttribute("WinnerTeam", 0)
	f:SetAttribute("Team1", 0)
	f:SetAttribute("Team2", 0)
	if rules == "team" then -- fresh, even sides
		for _, p in Players:GetPlayers() do
			p:SetAttribute(C.TEAM_ATTRIBUTE, nil)
		end
		for _, p in Players:GetPlayers() do
			if ready[p] then
				joinTeam(p)
			end
		end
	end
	f:SetAttribute("EndsAt", matchStart + C.TIME_LIMIT)
	f:SetAttribute("State", state)
	refreshLeader()
end

local function endMatch()
	state = "Results"
	local lead = refreshLeader()
	local f = folder :: Folder
	local won = if rules == "team" then L.leadingTeam(teamScores()) else 0
	f:SetAttribute("WinnerTeam", won)
	f:SetAttribute("Winner", if lead and lead.kills > 0 then lead.name else "")
	f:SetAttribute("State", state)
	local function isWinner(p: Player): boolean
		if rules == "team" then
			return won ~= 0 and teamOf(p) == won
		end
		return lead ~= nil and p.Name == lead.name
	end
	-- D-132 rewards: everyone who played (scored or died at least once), and the winner
	if lead and lead.kills > 0 and #Players:GetPlayers() >= C.MIN_REWARD_PLAYERS then
		for _, p in Players:GetPlayers() do
			if stat(p, "DMKills") + stat(p, "DMDeaths") > 0 then
				ProfileService.addXp(p, C.XP_MATCH + (if isWinner(p) then C.XP_WIN else 0))
			end
			if isWinner(p) and stat(p, "DMKills") + stat(p, "DMDeaths") > 0 then
				CosmeticsService.award(p, "pvp")
			end
		end
	end
	task.delay(C.RESULTS_TIME, function()
		resetMatch()
		for _, p in Players:GetPlayers() do
			if ready[p] then
				task.spawn(spawnPlayer, p)
			end
		end
	end)
end

function DeathmatchService.init()
	if initialised then
		return
	end
	initialised = true
	Players.CharacterAutoLoads = false
	local f = Instance.new("Folder")
	f.Name = "Deathmatch"
	f:SetAttribute("KillLimit", C.KILL_LIMIT)
	local feed = Instance.new("RemoteEvent")
	feed.Name = "KillFeed"
	feed.Parent = f
	f.Parent = ReplicatedStorage
	folder, killFeed = f, feed
	local map = Workspace:FindFirstChild("Map")
	local spawnFolder = map and map:FindFirstChild(C.SPAWN_TAG_FOLDER)
	if spawnFolder then
		for _, s in spawnFolder:GetChildren() do
			if s:IsA("BasePart") then
				s.Transparency = 1
				s.CanCollide = false
				s.CanQuery = false
				s.CanTouch = false
				table.insert(spawns, s)
			end
		end
	end
	if #spawns == 0 then
		warn("[DeathmatchService] Workspace.Map." .. C.SPAWN_TAG_FOLDER .. " has no spawn parts")
	end
	-- the client's "left the menu" signal (same remote the zombie modes use)
	local remotes = ReplicatedStorage:FindFirstChild(RoundConfig.REMOTES_FOLDER)
	if remotes == nil then
		remotes = Instance.new("Folder")
		remotes.Name = RoundConfig.REMOTES_FOLDER
		remotes.Parent = ReplicatedStorage
	end
	local readyRemote = Instance.new("RemoteEvent")
	readyRemote.Name = RoundConfig.READY_REMOTE
	readyRemote.Parent = remotes
	readyRemote.OnServerEvent:Connect(function(player: Player)
		if ready[player] then
			return
		end
		ready[player] = true
		joinTeam(player)
		player:SetAttribute("DMKills", stat(player, "DMKills"))
		player:SetAttribute("DMDeaths", stat(player, "DMDeaths"))
		task.spawn(spawnPlayer, player)
	end)
	DamageService.setPlayerHitHook(onPlayerHit)
	HitRewind.start() -- D-135 lag compensation
end

function DeathmatchService.start()
	if started then
		return
	end
	started = true
	ReplicatedStorage:SetAttribute("GameMode", C.MODE)
	local wanted = ReplicatedStorage:GetAttribute(C.RULES_ATTRIBUTE)
	rules = if L.isRules(wanted) then wanted :: string else C.DEFAULT_RULES
	limit = L.killLimit(rules)
	local f = folder :: Folder
	f:SetAttribute("KillLimit", limit)
	f:SetAttribute("Rules", rules)
	resetMatch()
	Players.PlayerRemoving:Connect(function(player: Player)
		ready[player] = nil
		shieldUntil[player] = nil
		lastHit[player] = nil
		lastAttacker[player] = nil
		spawnToken[player] = nil
		refreshLeader()
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.25 then
			return
		end
		local step = acc
		acc = 0
		local t = os.clock()
		for _, p in Players:GetPlayers() do
			local h = humanoidOf(p)
			if h and h.Health < h.MaxHealth and t - (lastHit[p] or -math.huge) >= C.REGEN_DELAY then
				h.Health = math.min(h.MaxHealth, h.Health + C.REGEN_PER_SECOND * step)
			end
		end
		if state == "Playing" then
			local lead = refreshLeader()
			local top = if lead then lead.kills else 0
			if rules == "team" then
				top = math.max(table.unpack(teamScores()))
			end
			if L.isOver(top, now() - matchStart, limit) then
				endMatch()
			end
		end
	end)
	print(string.format("[DeathmatchService] %d spawn point(s), rules %s, first to %d kills", #spawns, rules, limit))
end

return DeathmatchService
