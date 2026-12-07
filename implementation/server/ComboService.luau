--!strict
-- ComboService (server, D-047): style points (ComboConfig / ComboLogic). Listens to DamageService.ZombieDamaged kills
-- by players; every reward with a bonus goes through EconomyService.award (reason "combo", so Bounty doubles it),
-- and the label goes to the earner on EconomyRemotes.ComboFx (RemoteEvent): (label: string, bonus: number).
-- resetPlayer(player) ends the streak (Main wires it to PlayerStateService.Downed).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ComboConfig = require(Shared:WaitForChild("ComboConfig"))
local ComboLogic = require(Shared:WaitForChild("ComboLogic"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))

local ComboService = {}
local initialised = false
local started = false
local states: { [Player]: ComboLogic.State } = {}
local remote: RemoteEvent

local function stateOf(player: Player): ComboLogic.State
	local s = states[player]
	if s == nil then
		s = ComboLogic.new()
		states[player] = s
	end
	return s
end

function ComboService.resetPlayer(player: Player)
	player:SetAttribute("Streak", 0) -- D-118 aura calms down
	local s = states[player]
	if s then
		ComboLogic.reset(s)
	end
end

local function healthShare(player: Player): number
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.MaxHealth <= 0 then
		return 1
	end
	return math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
end

local function onDamaged(info: any)
	local player = info.attacker
	if not info.killed or typeof(player) ~= "Instance" or not player:IsA("Player") or player.Parent == nil then
		return
	end
	local rewards = ComboLogic.onKill(stateOf(player), {
		now = os.clock(),
		shotId = if type(info.shotId) == "number" then info.shotId else -1,
		headshot = info.hitLocation == "head",
		melee = info.damageType == "melee",
		healthShare = healthShare(player),
	}, ComboConfig)
	-- D-118: kill auras flare with the streak (client AuraFx reads these; StreakAt = server time of the last kill)
	player:SetAttribute("Streak", stateOf(player).streak)
	player:SetAttribute("StreakAt", workspace:GetServerTimeNow())
	for _, r in rewards do
		if r.bonus > 0 then
			EconomyService.award(player, r.bonus, "combo")
		end
		remote:FireClient(player, r.label, r.bonus)
	end
end

function ComboService.init()
	if initialised then
		return
	end
	initialised = true
	local folder = ReplicatedStorage:FindFirstChild(EconomyConfig.REMOTES_FOLDER)
	if folder == nil then
		local f = Instance.new("Folder")
		f.Name = EconomyConfig.REMOTES_FOLDER
		f.Parent = ReplicatedStorage
		folder = f
	end
	local old = (folder :: Instance):FindFirstChild(ComboConfig.REMOTE_NAME)
	if old then
		old:Destroy()
	end
	local r = Instance.new("RemoteEvent")
	r.Name = ComboConfig.REMOTE_NAME
	r.Parent = folder
	remote = r
end

function ComboService.start()
	assert(initialised, "[ComboService] start() called before init()")
	if started then
		return
	end
	started = true
	DamageService.ZombieDamaged.connect(onDamaged)
	Players.PlayerRemoving:Connect(function(player: Player)
		states[player] = nil
	end)
end

return ComboService
