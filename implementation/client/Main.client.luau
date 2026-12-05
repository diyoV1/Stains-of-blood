--!strict
-- Client bootstrap: shows the main menu on join (UI only; no server involvement), then starts player movement and the weapon once
-- the menu has closed. Movement stays off while the menu is up: MenuController freezes the character and owns the camera, and
-- sets the Player attribute "MenuOpen" (true while shown, false after teardown).

local Players = game:GetService("Players")

local MenuController = require(script.Parent:WaitForChild("MainMenu"):WaitForChild("MenuController"))

local player = Players.LocalPlayer

-- next-steps #14: tell the server this player left the menu, so round 1 can start (RoundConfig.START_AFTER_PLAY).
local function sendReady()
	task.spawn(function()
		local remotes = game:GetService("ReplicatedStorage"):WaitForChild("RoundRemotes", 30)
		local ready = remotes and remotes:WaitForChild("PlayerReady", 30)
		if ready and ready:IsA("RemoteEvent") then
			ready:FireServer()
		end
	end)
end

local function startMovement()
	sendReady()
	local movement = script.Parent:WaitForChild("Movement")
	require(movement:WaitForChild("MovementController")).start()
	local cameraFeel = require(movement:WaitForChild("CameraFeelController"))
	cameraFeel.start()
	-- D-048: send my peek, show other players' leans
	task.spawn(require(movement:WaitForChild("LeanReplicator")).start, cameraFeel.getPeek)
	-- The weapon system reads movement state and drives the camera zoom, so it starts after both (architecture/weapons.md).
	require(script.Parent:WaitForChild("Weapon"):WaitForChild("WeaponController")).start()
	-- Adrenaline Shot (D-021) drives the weapon holster, camera FOV and stamina, so it starts last.
	require(script.Parent:WaitForChild("Adrenaline"):WaitForChild("AdrenalineController")).start()
end

MenuController.start() -- sets MenuOpen = true synchronously
-- D-065: an all-maps place loads its map (and creates every remote) only after the first player picks it, so the
-- game HUD and controllers start once the server says ServerReady (their remote waits have timeouts).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
while ReplicatedStorage:GetAttribute("ServerReady") ~= true do
	ReplicatedStorage:GetAttributeChangedSignal("ServerReady"):Wait()
end
-- D-049: load the saved settings and save every change
require(script.Parent:WaitForChild("MainMenu"):WaitForChild("SettingsSync")).start()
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
-- D-043 / D-046 / D-047: power-up timers + banner, quest line, combo popups
require(script.Parent:WaitForChild("Hud"):WaitForChild("FunHud")).start()
require(script.Parent:WaitForChild("Zombies"):WaitForChild("BossFx")).start()
-- Zombie hit reactions, ragdolls and headshot mist (D-020): presentation only, independent of the menu.
require(script.Parent:WaitForChild("Zombies"):WaitForChild("ZombieFxController")).start()
require(script.Parent:WaitForChild("Weapon"):WaitForChild("GrenadeController")).start() -- 2026-12-04 frags (T / R1)
require(script.Parent:WaitForChild("Weapon"):WaitForChild("FlashlightController")).start() -- 2026-12-04 (V)
require(script.Parent:WaitForChild("Weapon"):WaitForChild("MeleeController")).start() -- 2026-12-05 knife (H)
require(script.Parent:WaitForChild("Hud"):WaitForChild("SpectateController")).start() -- 2026-12-05 gap step 6
require(script.Parent:WaitForChild("Zombies"):WaitForChild("HoundFx")).start() -- 2026-12-05 gap step 7
require(script.Parent:WaitForChild("Hud"):WaitForChild("HexballKey")).start() -- 2026-12-05 gap step 16
require(script.Parent:WaitForChild("Hud"):WaitForChild("NoticeToast")).start() -- 2026-12-05 one-line notices
require(script.Parent:WaitForChild("Hud"):WaitForChild("WrathHud")).start() -- 2026-12-05 gap step 17
require(script.Parent:WaitForChild("Hud"):WaitForChild("TeamHud")).start() -- 2026-12-05 gap step 19
require(script.Parent:WaitForChild("Hud"):WaitForChild("GuideHud")).start() -- 2026-12-05 gap step 21
require(script.Parent:WaitForChild("Hud"):WaitForChild("TouchLayout")).start() -- 2026-12-05 gap step 25
require(script.Parent:WaitForChild("Weapon"):WaitForChild("AimAssist")).start() -- 2026-12-05 controller / touch aim assist
require(script.Parent:WaitForChild("Weapon"):WaitForChild("RepairController")).start() -- 2026-12-05 hold-to-repair feedback + hammer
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
