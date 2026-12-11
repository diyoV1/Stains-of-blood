--!strict
-- Client bootstrap: shows the main menu on join (UI only; no server involvement), then starts player movement and the weapon once
-- the menu has closed. Movement stays off while the menu is up: MenuController freezes the character and owns the camera, and
-- sets the Player attribute "MenuOpen" (true while shown, false after teardown).

local Players = game:GetService("Players")

local MenuController = require(script.Parent:WaitForChild("MainMenu"):WaitForChild("MenuController"))
require(script.Parent:WaitForChild("Weapon"):WaitForChild("CamoPreload")).start() -- 2026-12-06 camo images load early
-- 2026-12-06: camo animations (atoms, elemental pieces) also run in the menu's gunsmith preview, not only in a match
require(script.Parent:WaitForChild("Weapon"):WaitForChild("CamoFx")).start()
-- D-118: kill auras on every player (lobby and match)
require(script.Parent:WaitForChild("Cosmetics"):WaitForChild("AuraFx")).start()
require(script.Parent:WaitForChild("Cosmetics"):WaitForChild("KillFx")).start() -- D-120
require(script.Parent:WaitForChild("Cosmetics"):WaitForChild("BladeSkin")).start() -- D-120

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
	require(movement:WaitForChild("ThirdPerson")).start() -- D-138
	-- The weapon system reads movement state and drives the camera zoom, so it starts after both (architecture/weapons.md).
	require(script.Parent:WaitForChild("Weapon"):WaitForChild("WeaponController")).start()
	-- Adrenaline Shot (D-021) drives the weapon holster, camera FOV and stamina, so it starts last.
	require(script.Parent:WaitForChild("Adrenaline"):WaitForChild("AdrenalineController")).start()
end

task.spawn(require(script.Parent:WaitForChild("Hud"):WaitForChild("EventFx")).start) -- D-134
MenuController.start() -- sets MenuOpen = true synchronously
-- D-065: an all-maps place loads its map (and creates every remote) only after the first player picks it, so the
-- game HUD and controllers start once the server says ServerReady (their remote waits have timeouts).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
while ReplicatedStorage:GetAttribute("ServerReady") ~= true do
	ReplicatedStorage:GetAttributeChangedSignal("ServerReady"):Wait()
end
-- D-117: the Lobby place has no game: after WALK IN LOBBY only movement and the lobby overlay start.
task.spawn(require(script.Parent:WaitForChild("MusicController")).start) -- D-131

if ReplicatedStorage:GetAttribute("GameMode") == "Lobby" then
	require(script.Parent:WaitForChild("MainMenu"):WaitForChild("SettingsSync")).start()
	local function startLobby()
		local movement = script.Parent:WaitForChild("Movement")
		require(movement:WaitForChild("MovementController")).start()
		require(movement:WaitForChild("CameraFeelController")).start()
		require(script.Parent:WaitForChild("Lobby"):WaitForChild("LobbyHud")).start()
	end
	if player:GetAttribute("MenuOpen") == false then
		startLobby()
	else
		local conn: RBXScriptConnection
		conn = player:GetAttributeChangedSignal("MenuOpen"):Connect(function()
			if player:GetAttribute("MenuOpen") == false then
				conn:Disconnect()
				startLobby()
			end
		end)
	end
	return
end
-- D-049: load the saved settings and save every change
require(script.Parent:WaitForChild("MainMenu"):WaitForChild("SettingsSync")).start()
-- HUD hides itself while MenuOpen is true, so it can start right away.
local HudController = require(script.Parent:WaitForChild("Hud"):WaitForChild("HudController"))
HudController.start()
-- D-090: the PvP free-for-all has no rounds, perks, bosses or windows: its own HUD starts first and the zombie-only
-- screens are skipped (they wait for zombie remotes that never come, which held up everything after them).
local PVP = ReplicatedStorage:GetAttribute("GameMode") == "Deathmatch"
task.spawn(require(script.Parent:WaitForChild("Hud"):WaitForChild("DeathmatchHud")).start)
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
if not PVP then
	require(script.Parent:WaitForChild("Hud"):WaitForChild("RoundStatus")).start()
	task.spawn(require(script.Parent:WaitForChild("Hud"):WaitForChild("RankHud")).start) -- D-098 rank
	task.spawn(require(script.Parent:WaitForChild("Hud"):WaitForChild("DailyHud")).start) -- D-099 daily
end -- round state line (D-022)
if not PVP then
	require(script.Parent:WaitForChild("Hud"):WaitForChild("LastStandHud")).start()
end -- downed / dead screen (D-024)
if not PVP then
	require(script.Parent:WaitForChild("Hud"):WaitForChild("PerkHud")).start()
end -- perk badges + revive speed (D-028)
-- Run item 5: stamina + adrenaline pips, game-over end card
require(script.Parent:WaitForChild("Hud"):WaitForChild("VitalsHud")).start()
if not PVP then
	require(script.Parent:WaitForChild("Hud"):WaitForChild("GameOverScreen")).start()
end
-- D-040: final-round boss bar + victory vote, slam / roar effects
if not PVP then
	require(script.Parent:WaitForChild("Hud"):WaitForChild("BossHud")).start()
end
-- D-043 / D-046 / D-047: power-up timers + banner, quest line, combo popups
if not PVP then
	require(script.Parent:WaitForChild("Hud"):WaitForChild("FunHud")).start()
end
if not PVP then
	require(script.Parent:WaitForChild("Zombies"):WaitForChild("BossFx")).start()
end
-- Zombie hit reactions, ragdolls and headshot mist (D-020): presentation only, independent of the menu.
if not PVP then
	require(script.Parent:WaitForChild("Zombies"):WaitForChild("ZombieFxController")).start()
end
if not PVP then
	require(script.Parent:WaitForChild("Zombies"):WaitForChild("ZombieHealthBars")).start() -- owner 2026-12-07
end
require(script.Parent:WaitForChild("Weapon"):WaitForChild("GrenadeController")).start() -- 2026-12-04 frags (T / R1)
require(script.Parent:WaitForChild("Weapon"):WaitForChild("FlashlightController")).start() -- 2026-12-04 (V)
require(script.Parent:WaitForChild("Weapon"):WaitForChild("MineController")).start() -- D-091 Grave Charge (5 / hold D-pad down)
require(script.Parent:WaitForChild("Weapon"):WaitForChild("MeleeController")).start() -- 2026-12-05 knife (H)
require(script.Parent:WaitForChild("Weapon"):WaitForChild("CamoFx")).start() -- D-105 animated mastery camos
if not PVP then
	require(script.Parent:WaitForChild("Hud"):WaitForChild("SpectateController")).start()
end -- 2026-12-05 gap step 6
if not PVP then
	require(script.Parent:WaitForChild("Zombies"):WaitForChild("HoundFx")).start()
	task.spawn(require(script.Parent:WaitForChild("Zombies"):WaitForChild("RitualFx")).start) -- D-092 blood rite
	task.spawn(require(script.Parent:WaitForChild("Zombies"):WaitForChild("SpitterFx")).start) -- D-095 spitter
	task.spawn(require(script.Parent:WaitForChild("Zombies"):WaitForChild("SkullHuntFx")).start) -- D-097 secret
	task.spawn(require(script.Parent:WaitForChild("Zombies"):WaitForChild("SoulSealsFx")).start) -- D-114 Soul Seals
	require(script.Parent:WaitForChild("Zombies"):WaitForChild("MapExtrasFx")).start() -- D-137
end -- 2026-12-05 gap step 7
if not PVP then
	require(script.Parent:WaitForChild("Hud"):WaitForChild("HexballKey")).start()
end -- 2026-12-05 gap step 16
require(script.Parent:WaitForChild("Hud"):WaitForChild("AchievementToast")).start() -- D-140
require(script.Parent:WaitForChild("Hud"):WaitForChild("NoticeToast")).start() -- 2026-12-05 one-line notices
require(script.Parent:WaitForChild("Hud"):WaitForChild("GameSounds")).start() -- 2026-12-06 groans, hurt, buys, stings
if not PVP then
	require(script.Parent:WaitForChild("Hud"):WaitForChild("WrathHud")).start()
end -- 2026-12-05 gap step 17
if not PVP then
	require(script.Parent:WaitForChild("Hud"):WaitForChild("TeamHud")).start()
	task.spawn(require(script.Parent:WaitForChild("Hud"):WaitForChild("PowerLights")).start) -- D-133
	require(script.Parent:WaitForChild("Hud"):WaitForChild("NameTags")).start() -- D-132 titles + emblems
end -- 2026-12-05 gap step 19
if not PVP then
	require(script.Parent:WaitForChild("Hud"):WaitForChild("GuideHud")).start()
	task.spawn(require(script.Parent:WaitForChild("Hud"):WaitForChild("FirstNight")).start) -- D-136
end -- 2026-12-05 gap step 21
if not PVP then
	task.spawn(require(script.Parent:WaitForChild("Hud"):WaitForChild("PingHud")).start)
	task.spawn(require(script.Parent:WaitForChild("Hud"):WaitForChild("ExtractionHud")).start) -- D-124
end -- 2026-12-07 ping to mark (J / middle mouse / D-pad right)
if not PVP then
	require(script.Parent:WaitForChild("Hud"):WaitForChild("PhoneController")).start()
end -- D-104 tracker phone (M / hold Y / touch "Phone")
if not PVP then
	task.spawn(require(script.Parent:WaitForChild("Hud"):WaitForChild("StoryHud")).start)
	task.spawn(require(script.Parent:WaitForChild("Story"):WaitForChild("CutscenePlayer")).start) -- D-128
	task.spawn(require(script.Parent:WaitForChild("Story"):WaitForChild("StoryDirector")).start) -- D-130
	task.spawn(require(script.Parent:WaitForChild("Story"):WaitForChild("TurnedController")).start) -- D-139
end -- D-107 STORY mode texts, banners, ending
require(script.Parent:WaitForChild("Hud"):WaitForChild("TouchLayout")).start() -- 2026-12-05 gap step 25
require(script.Parent:WaitForChild("Weapon"):WaitForChild("AimAssist")).start() -- 2026-12-05 controller / touch aim assist
if not PVP then
	require(script.Parent:WaitForChild("Weapon"):WaitForChild("RepairController")).start()
end -- 2026-12-05 hold-to-repair feedback + hammer
require(script.Parent:WaitForChild("Hud"):WaitForChild("OwnerPanel")).start() -- D-111 owner test panel (F8)
-- Run item 1: Studio-only zombie counter (F7 / "/zombies"): server alive vs client visible.
if not PVP then
	require(script.Parent:WaitForChild("Debug"):WaitForChild("ZombieDebug")).start()
end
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
