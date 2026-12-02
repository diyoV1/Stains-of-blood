--!strict
-- Client bootstrap: shows the main menu on join (UI only; no server involvement), then starts player movement and the weapon once
-- the menu has closed. Movement stays off while the menu is up: MenuController freezes the character and owns the camera, and
-- sets the Player attribute "MenuOpen" (true while shown, false after teardown).

local Players = game:GetService("Players")

local MenuController = require(script.Parent:WaitForChild("MainMenu"):WaitForChild("MenuController"))

local player = Players.LocalPlayer

local function startMovement()
	local movement = script.Parent:WaitForChild("Movement")
	require(movement:WaitForChild("MovementController")).start()
	require(movement:WaitForChild("CameraFeelController")).start()
	-- The weapon system reads movement state and drives the camera zoom, so it starts after both (architecture/weapons.md).
	require(script.Parent:WaitForChild("Weapon"):WaitForChild("WeaponController")).start()
	-- Adrenaline Shot (D-021) drives the weapon holster, camera FOV and stamina, so it starts last.
	require(script.Parent:WaitForChild("Adrenaline"):WaitForChild("AdrenalineController")).start()
end

MenuController.start() -- sets MenuOpen = true synchronously
-- HUD hides itself while MenuOpen is true, so it can start right away.
local HudController = require(script.Parent:WaitForChild("Hud"):WaitForChild("HudController"))
HudController.start()
-- "+points" popup (D-023): the server tells only the earner; the amount is display only (the total is the Points attribute).
task.spawn(function()
	local remotes = game:GetService("ReplicatedStorage"):WaitForChild("EconomyRemotes", 30)
	local awarded = remotes and remotes:WaitForChild("PointsAwarded", 30)
	if awarded and awarded:IsA("UnreliableRemoteEvent") then
		awarded.OnClientEvent:Connect(function(amount: any, headshot: any)
			if type(amount) == "number" and player:GetAttribute("MenuOpen") ~= true then
				HudController.showPoints(amount, headshot == true)
			end
		end)
	end
end)
require(script.Parent:WaitForChild("Hud"):WaitForChild("RoundStatus")).start() -- round state line (D-022)
require(script.Parent:WaitForChild("Hud"):WaitForChild("LastStandHud")).start() -- downed / dead screen (D-024)
require(script.Parent:WaitForChild("Hud"):WaitForChild("PerkHud")).start() -- perk badges + revive speed (D-028)
-- Run item 5: stamina + adrenaline pips, game-over end card
require(script.Parent:WaitForChild("Hud"):WaitForChild("VitalsHud")).start()
require(script.Parent:WaitForChild("Hud"):WaitForChild("GameOverScreen")).start()
-- D-040: final-round boss bar + victory vote, slam / roar effects
require(script.Parent:WaitForChild("Hud"):WaitForChild("BossHud")).start()
require(script.Parent:WaitForChild("Zombies"):WaitForChild("BossFx")).start()
-- Zombie hit reactions, ragdolls and headshot mist (D-020): presentation only, independent of the menu.
require(script.Parent:WaitForChild("Zombies"):WaitForChild("ZombieFxController")).start()
-- Run item 1: Studio-only zombie counter (F7 / "/zombies"): server alive vs client visible.
require(script.Parent:WaitForChild("Debug"):WaitForChild("ZombieDebug")).start()
if player:GetAttribute("MenuOpen") == false then
	startMovement()
else
	local connection: RBXScriptConnection? = nil
	connection = player:GetAttributeChangedSignal("MenuOpen"):Connect(function()
		if player:GetAttribute("MenuOpen") == false then
			if connection then
				connection:Disconnect()
			end
			startMovement()
		end
	end)
end
