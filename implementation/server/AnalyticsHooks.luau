--!strict
-- AnalyticsHooks (server, D-134): Roblox analytics (Creator Hub > Analytics). One onboarding funnel (the first time a
-- player ever does each step), a game-over event and what Blood is spent on. Counts only, nothing personal. Roblox
-- counts a funnel step once per player by itself; `sent` only keeps repeats off the rate limit. Never yields or throws
-- into the game. Roblox records nothing from Studio.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RoundConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RoundConfig"))

local AnalyticsHooks = {}

local STEPS = { "Joined", "Left the menu", "First kill", "First purchase", "Round 3", "Round 5", "Round 10" }
local ROUND_STEP: { [number]: number } = { [3] = 5, [5] = 6, [10] = 7 }

local sent: { [Player]: { [number]: boolean } } = {}

local function step(player: Player, n: number)
	local mine = sent[player]
	if mine == nil or mine[n] then
		return
	end
	mine[n] = true
	task.spawn(function()
		pcall(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, n, STEPS[n])
		end)
	end)
end

-- DamageService.ZombieDamaged
function AnalyticsHooks.onZombieDamaged(info: any)
	if info.killed and typeof(info.attacker) == "Instance" and info.attacker:IsA("Player") then
		step(info.attacker, 3)
	end
end

-- EconomyService.Changed
function AnalyticsHooks.onPoints(player: Player, value: number, delta: number, reason: string?)
	if delta >= 0 or reason == "downed" or reason == "no_revive" or reason == "reset" then
		return
	end
	step(player, 4)
	local sku = string.match(reason or "spend", "^[%w_]+") or "spend" -- "trap:gate_1" -> "trap"
	task.spawn(function()
		pcall(function()
			AnalyticsService:LogEconomyEvent(
				player,
				Enum.AnalyticsEconomyFlowType.Sink,
				"Blood",
				-delta,
				value,
				Enum.AnalyticsEconomyTransactionType.Gameplay.Name,
				sku
			)
		end)
	end)
end

function AnalyticsHooks.onRound(round: number)
	local n = ROUND_STEP[round]
	if n then
		for _, p in Players:GetPlayers() do
			step(p, n)
		end
	end
end

function AnalyticsHooks.onGameOver(round: number, victory: boolean)
	local map = tostring(ReplicatedStorage:GetAttribute("CurrentMap") or "fixed")
	for _, p in Players:GetPlayers() do
		task.spawn(function()
			pcall(function()
				AnalyticsService:LogCustomEvent(p, if victory then "Victory" else "GameOverRound", round, {
					[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = map,
					[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = tostring(
						ReplicatedStorage:GetAttribute("Difficulty") or "normal"
					),
				})
			end)
		end)
	end
end

function AnalyticsHooks.init() end

function AnalyticsHooks.start()
	local function joined(player: Player)
		sent[player] = {}
		step(player, 1)
		local function entered()
			if player:GetAttribute(RoundConfig.IN_GAME_ATTRIBUTE) == true then
				step(player, 2)
			end
		end
		player:GetAttributeChangedSignal(RoundConfig.IN_GAME_ATTRIBUTE):Connect(entered)
		entered()
	end
	Players.PlayerAdded:Connect(joined)
	for _, p in Players:GetPlayers() do
		joined(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		sent[p] = nil
	end)
end

return AnalyticsHooks
