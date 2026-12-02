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
require(script.Parent:WaitForChild("Hud"):WaitForChild("HudController")).start()
require(script.Parent:WaitForChild("Hud"):WaitForChild("RoundStatus")).start() -- round state line (D-022)
-- Zombie hit reactions, ragdolls and headshot mist (D-020): presentation only, independent of the menu.
require(script.Parent:WaitForChild("Zombies"):WaitForChild("ZombieFxController")).start()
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
