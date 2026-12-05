--!strict
-- HealthRegenService (gap step 3, owner go 2026-12-05): BO3-style health regeneration on the server
-- (HealthRegenConfig: wait 2.4 s after the last hit, 5 s if it left you at 20 % or less, then climb fast to full).
-- Roblox's default character "Health" script is replaced by an empty one (implementation/character/Health.server.luau).
-- Only "Alive" players regenerate; downed players stay at 1 hp until revived.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local HealthRegen = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HealthRegenConfig"))
local PlayerStateService = require(script.Parent:WaitForChild("PlayerStateService"))

local HealthRegenService = {}

type Track = { lastHit: number, healthAtHit: number }
local tracks: { [Player]: Track } = {}
local connection: RBXScriptConnection? = nil

function HealthRegenService.init()
	PlayerStateService.Hurt.connect(function(player: Player, before: number)
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		tracks[player] = {
			lastHit = os.clock(),
			healthAtHit = if humanoid then humanoid.Health else before,
		}
	end)
end

function HealthRegenService.start()
	Players.PlayerRemoving:Connect(function(p: Player)
		tracks[p] = nil
	end)
	connection = RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			local life = player:GetAttribute("LifeState")
			if life ~= nil and life ~= "Alive" then
				continue
			end
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid == nil or humanoid.Health <= 0 or humanoid.Health >= humanoid.MaxHealth then
				continue
			end
			local t = tracks[player]
			local sinceHit = if t then now - t.lastHit else math.huge
			local atHit = if t then t.healthAtHit else humanoid.Health
			local nextHealth = HealthRegen.logic.step(humanoid.Health, humanoid.MaxHealth, atHit, sinceHit, dt)
			if nextHealth ~= humanoid.Health then
				humanoid.Health = nextHealth
			end
		end
	end)
end

function HealthRegenService.stop()
	if connection then
		connection:Disconnect()
		connection = nil
	end
end

return HealthRegenService
