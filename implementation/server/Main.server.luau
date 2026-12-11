--!strict
-- Server bootstrap: calls every service's init() in order, then every start() in the same order
-- (architecture/game-systems.md, D-003). Add services as they are implemented, dependencies first.
--
-- Order: MapMarkers -> ZoneService -> NPCService -> MovementGuard -> DamageService -> WeaponService -> EconomyService -> AdrenalineService -> PlayerStateService -> PerkService -> BarricadeService -> SpawnService -> ZombieAIService
-- (+ PlayerPlacement, interim) -> InteractionService -> RoundService.
-- MapMarkers errors (stopping start-up) when Workspace.Map exists but is invalid (D-011). When there is no
-- Workspace.Map (e.g. a place built from default.project.json alone, menu only) it prints a warning and
-- ZoneService / SpawnService / ZombieAIService / PlayerPlacement are not started; NPCService still is.
--
-- Debug (implementation/shared/Config.luau):
--   DEBUG_SPAWN_ZOMBIES_ON_START: spawn DEBUG_SPAWN_COUNT zombies in a row near the world origin on start. If nothing
--     is under the origin (e.g. a place built with `rojo build`, which has no Baseplate) a small DebugFloor is created.
--   DEBUG_AUTOSTART_ROUND: with a map loaded, wait for the first player to join, wait DEBUG_AUTOSTART_DELAY seconds,
--     then call SpawnService.startRound(1, current player count). Zombies appear at the active ZombieSpawn markers.
--     Temporary until RoundService (step 5).
--   DEBUG_SHOW_MARKERS: keep the marker parts visible (Transparency 0.7) so you can see zones and spawns.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local MovementGuard = require(script.Parent:WaitForChild("MovementGuard"))
local WeaponService = require(script.Parent:WaitForChild("WeaponService"))
local WeaponConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeaponConfig"))
local NPCService = require(script.Parent:WaitForChild("NPCService"))

type Service = { init: () -> (), start: () -> () }

-- Loading speed (owner 2026-12-05): weapon downloads and the zombie template start now, while players are still in the
-- menu, so they are ready (or nearly) when the map is picked.
task.spawn(require(script.Parent:WaitForChild("WeaponAssetLoader")).preload)
task.spawn(NPCService.prepareTemplate)
-- D-109 (2026-12-06): saved profile and camo progress load now, while players are in the menu, so PROFILE and CAMOS
-- show real numbers and can equip before any map is picked. These two need no map and no other service at init.
-- D-110: KitService (weapon kits) too; it is not in SERVICES, it only runs here.
-- D-111: OwnerService (owner unlocks + test panel) first, so the others can ask it who the owner is.
local EARLY: { [string]: boolean } = { CamoService = true, ProfileService = true }
-- D-117: ReturnService (BACK TO LOBBY) needs no map either. D-118: CosmeticsService (LOCKER) neither.
for _, name in
	{
		"OwnerService",
		"CamoService",
		"ProfileService",
		"KitService",
		"ReturnService",
		"CosmeticsService",
		"LiveService",
	}
do
	local svc = require(script.Parent:WaitForChild(name)) :: any
	svc.init()
	svc.start()
end
-- D-117: the Lobby place (Workspace.LobbyHub, maps/lobby/lobby.project.json) runs only the lobby services: parties,
-- the open-servers list and the match launch. No map, no zombies, no weapons.
if Workspace:FindFirstChild("LobbyHub") then
	local lobby = script.Parent:WaitForChild("lobby")
	local list = {}
	for _, name in { "PartyService", "LaunchService", "OpenServersService" } do
		local svc = require(lobby:WaitForChild(name)) :: any
		svc.init()
		table.insert(list, svc)
	end
	for _, svc in list do
		svc.start()
	end
	local PartyService = require(lobby:WaitForChild("PartyService")) :: any
	local LaunchService = require(lobby:WaitForChild("LaunchService")) :: any
	PartyService.setHooks(LaunchService.launch, function() end)
	ReplicatedStorage:SetAttribute("GameMode", "Lobby")
	ReplicatedStorage:SetAttribute("ServerReady", true)
	print("[Main] lobby place ready")
	return
end
-- D-065: an all-maps place waits here for the first player's map choice (moves it to Workspace.Map).
require(script.Parent:WaitForChild("MapSelect")).resolve()

-- D-090: a map whose Mode is "Deathmatch" (MapSelect copies it to ReplicatedStorage.GameMode; a fixed Workspace.Map
-- can carry the attribute itself) runs the PvP free-for-all instead of the zombie game: no markers, no zombie services.
local mapFolder = Workspace:FindFirstChild("Map")
local isDeathmatch = ReplicatedStorage:GetAttribute("GameMode") == "Deathmatch"
	or (mapFolder ~= nil and mapFolder:GetAttribute("Mode") == "Deathmatch")
-- MapMarkers first: its result decides which services exist.
if not isDeathmatch then
	MapMarkers.init()
end
local hasMap = MapMarkers.hasMap()
local GumService: any = nil
local MapExtrasService: any = nil -- D-137
local TrapService: any = nil -- gap step 13
local ShieldService: any = nil -- gap step 14
local RiteService: any = nil -- gap step 15
local LootService: any = nil
local MineService: any = nil -- D-091
local RitualService: any = nil -- D-092
local SoulSealsService: any = nil -- D-114
local SkullHuntService: any = nil -- D-097

local SERVICES: { { name: string, service: Service } } = {
	{
		name = "MapMarkers",
		service = if isDeathmatch then { init = function() end, start = function() end } else MapMarkers,
	},
	-- Uploaded weapon models into ReplicatedStorage.SoBWeapons before anything builds a gun (waits in init).
	{ name = "WeaponAssetLoader", service = require(script.Parent:WaitForChild("WeaponAssetLoader")) },
}
local ZoneService, SpawnService, ZombieAIService, InteractionService, RoundService, PlayerStateService
local BarricadeService, PerkService, BossService, ArmoryService, VariantService, QuestService
local HoundService: any = nil -- gap step 7
local StoryService: any = nil -- D-107
local CutsceneService: any = nil -- D-128
local TurnedService: any = nil -- D-139
if hasMap then
	ZoneService = require(script.Parent:WaitForChild("ZoneService"))
	table.insert(SERVICES, { name = "ZoneService", service = ZoneService })
end
table.insert(SERVICES, { name = "NPCService", service = NPCService })
-- MovementGuard needs no map (it only samples character positions); PlayerPlacement below calls grantTeleport on it.
table.insert(SERVICES, { name = "MovementGuard", service = MovementGuard })
-- D-048: shoulder peek seen by others (character attribute Lean). No map needed.
table.insert(SERVICES, { name = "LeanService", service = require(script.Parent:WaitForChild("LeanService")) })
-- D-049: settings saved between sessions (DataStore). No map needed.
table.insert(SERVICES, { name = "SettingsService", service = require(script.Parent:WaitForChild("SettingsService")) })
-- Gun (D-015): DamageService needs only NPCService; WeaponService needs DamageService. No map needed.
table.insert(SERVICES, { name = "DamageService", service = DamageService })
table.insert(SERVICES, { name = "WeaponService", service = WeaponService })
local GrenadeService = require(script.Parent:WaitForChild("GrenadeService")) -- 2026-12-04 frag grenades
table.insert(SERVICES, { name = "GrenadeService", service = GrenadeService })
GrenadeService.setSelfDamage(function(player: Player, amount: number)
	if PlayerStateService then -- set further down when a map exists
		PlayerStateService.damage(player, amount) -- gap step 24: cooked too long
	end
end)
local SpecialistService = require(script.Parent:WaitForChild("SpecialistService")) -- gap step 17: Wrath meter
table.insert(SERVICES, { name = "SpecialistService", service = SpecialistService })
local ProfileService = require(script.Parent:WaitForChild("ProfileService")) -- gap step 20: saved stats, leaderboard
table.insert(SERVICES, { name = "ProfileService", service = ProfileService })
-- 2026-12-05 quick knife (H): needs DamageService.
local MeleeService = require(script.Parent:WaitForChild("MeleeService"))
table.insert(SERVICES, { name = "MeleeService", service = MeleeService })
-- 2026-12-04 flashlight (V): no map needed.
table.insert(
	SERVICES,
	{ name = "FlashlightService", service = require(script.Parent:WaitForChild("FlashlightService")) }
)
-- Points (D-023): needs DamageService (ZombieDamaged). No map needed.
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
table.insert(SERVICES, { name = "EconomyService", service = EconomyService })
EconomyService.Changed.connect(ProfileService.onPoints) -- D-098: points earned -> XP
-- D-099 daily challenges: kills (ZombieDamaged), points / repairs / skulls (economy), rounds (RoundStarted, below).
local CosmeticsService = require(script.Parent:WaitForChild("CosmeticsService"))
local DailyService = require(script.Parent:WaitForChild("DailyService"))
table.insert(SERVICES, { name = "DailyService", service = DailyService })
DailyService.setDeps({
	addXp = function(player: Player, amount: number)
		ProfileService.addXp(player, amount)
		CosmeticsService.award(player, "daily") -- D-132: Blood Sigils
	end,
	weeklyDone = function(player: Player)
		CosmeticsService.give(
			player,
			require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DailyConfig")).WEEKLY_SIGILS
		) -- D-134
	end,
})
EconomyService.Changed.connect(function(player: Player, _value: number, delta: number, reason: string?)
	if reason == "boss" and delta > 0 then
		CosmeticsService.award(player, "boss") -- D-132
	end
end)
EconomyService.Changed.connect(DailyService.onPoints)
DamageService.ZombieDamaged.connect(DailyService.onZombieDamaged)
DamageService.ZombieDamaged.connect(function(info: any) -- D-140 achievements
	local who = info.attacker
	if info.killed and info.damageType == "melee" and typeof(who) == "Instance" and who:IsA("Player") then
		ProfileService.addStat(who, "Knife", 1)
	end
end)
EconomyService.Changed.connect(function(player: Player, _value: number, delta: number, reason: string?)
	if delta > 0 and reason == "rebuild_board" then
		ProfileService.addStat(player, "Boards", 1)
	elseif delta > 0 and reason == "boss" then
		ProfileService.addStat(player, "Bosses", 1)
	end
end)
-- D-134 Roblox analytics (funnel, game overs, spending)
local AnalyticsHooks = require(script.Parent:WaitForChild("AnalyticsHooks"))
table.insert(SERVICES, { name = "AnalyticsHooks", service = AnalyticsHooks })
DamageService.ZombieDamaged.connect(AnalyticsHooks.onZombieDamaged)
EconomyService.Changed.connect(AnalyticsHooks.onPoints)
-- D-100 weapon camos: kills per gun unlock camo tiers (cosmetic).
local CamoService = require(script.Parent:WaitForChild("CamoService"))
table.insert(SERVICES, { name = "CamoService", service = CamoService })
DamageService.ZombieDamaged.connect(CamoService.onZombieDamaged)
-- D-043 power-up drops (needs NPCService, EconomyService, WeaponService; map zones optional) and D-047 combos.
local PowerupService = require(script.Parent:WaitForChild("PowerupService"))
table.insert(SERVICES, { name = "PowerupService", service = PowerupService })
local ComboService = require(script.Parent:WaitForChild("ComboService"))
table.insert(SERVICES, { name = "ComboService", service = ComboService })
-- D-120: worn kill FX play for everyone on each credited kill (zombies here, players in DeathmatchService)
local KillFxService = require(script.Parent:WaitForChild("KillFxService"))
table.insert(SERVICES, { name = "KillFxService", service = KillFxService })
DamageService.ZombieDamaged.connect(KillFxService.onZombieDamaged)
-- D-050: per-game stats (kills, headshots, earned, downs, revives) for the player list and the game-over card.
local StatsService = require(script.Parent:WaitForChild("StatsService"))
table.insert(SERVICES, { name = "StatsService", service = StatsService })
StatsService.Changed.connect(function(player: Player, stat: string, by: number)
	ProfileService.addStat(player, stat, by) -- gap step 20: lifetime stats ("Earned" is not saved)
end)
-- Adrenaline Shot (D-021): needs no other service; WeaponService reads its server-written AdrenalinePhase attribute.
table.insert(
	SERVICES,
	{ name = "AdrenalineService", service = require(script.Parent:WaitForChild("AdrenalineService")) }
)
if hasMap then
	-- Run item 3: survivor body (imported StarterCharacter or placeholder description); PlayerStateService loads with it.
	table.insert(
		SERVICES,
		{ name = "CharacterService", service = require(script.Parent:WaitForChild("CharacterService")) }
	)
	-- Last stand (D-024): loads characters itself, downs instead of killing, revive / bleed-out; needs EconomyService.
	PlayerStateService = require(script.Parent:WaitForChild("PlayerStateService"))
	table.insert(SERVICES, { name = "PlayerStateService", service = PlayerStateService })
	-- gap step 3 (2026-12-05): BO3 health regeneration
	table.insert(
		SERVICES,
		{ name = "HealthRegenService", service = require(script.Parent:WaitForChild("HealthRegenService")) }
	)
	-- 2026-12-04 loot drops, inventory, kevlar armor: needs NPCService, PlayerStateService.
	LootService = require(script.Parent:WaitForChild("LootService"))
	table.insert(SERVICES, { name = "LootService", service = LootService })
	-- Perks (D-028): needs MapMarkers, ZoneService, EconomyService, PlayerStateService.
	PerkService = require(script.Parent:WaitForChild("PerkService"))
	table.insert(SERVICES, { name = "PerkService", service = PerkService })
	-- Radiation / fire areas (D-029): needs MapMarkers only.
	table.insert(SERVICES, { name = "HazardService", service = require(script.Parent:WaitForChild("HazardService")) })
	-- Window boards + repair (D-026): needs MapMarkers, EconomyService; ZombieAIService reads it through hooks.
	BarricadeService = require(script.Parent:WaitForChild("BarricadeService"))
	table.insert(SERVICES, { name = "BarricadeService", service = BarricadeService })
	SpawnService = require(script.Parent:WaitForChild("SpawnService"))
	table.insert(SERVICES, { name = "SpawnService", service = SpawnService })
	-- D-044 special zombies: SpawnService calls VariantService.decorate (hook below).
	VariantService = require(script.Parent:WaitForChild("VariantService"))
	table.insert(SERVICES, { name = "VariantService", service = VariantService })
	ZombieAIService = require(script.Parent:WaitForChild("ZombieAIService"))
	table.insert(SERVICES, { name = "ZombieAIService", service = ZombieAIService })
	-- 2026-12-07 ping to mark (co-op): no dependencies.
	table.insert(SERVICES, { name = "PingService", service = require(script.Parent:WaitForChild("PingService")) })
	-- D-122 attachment effects on zombies (Cinder Rounds burn, Blind Light glare): needs NPCService, DamageService, AI.
	table.insert(SERVICES, { name = "KitFxService", service = require(script.Parent:WaitForChild("KitFxService")) })
	table.insert(
		SERVICES,
		{ name = "PlayerPlacement", service = require(script.Parent:WaitForChild("PlayerPlacement")) }
	)
	-- Buyable doors (D-023): needs MapMarkers, ZoneService, EconomyService.
	InteractionService = require(script.Parent:WaitForChild("InteractionService"))
	table.insert(SERVICES, { name = "InteractionService", service = InteractionService })
	-- D-046 side quest "The Conduit": needs MapMarkers, WeaponService; drops a power-up through a hook.
	QuestService = require(script.Parent:WaitForChild("QuestService"))
	table.insert(SERVICES, { name = "QuestService", service = QuestService })
	-- D-097 map secret "The Watching Skulls": needs MapMarkers; shots reach it through DamageService's world-hit hook.
	SkullHuntService = require(script.Parent:WaitForChild("SkullHuntService"))
	table.insert(SERVICES, { name = "SkullHuntService", service = SkullHuntService })
	-- Reliquary box + Blood Forge (D-041): needs InteractionService, EconomyService, WeaponService.
	ArmoryService = require(script.Parent:WaitForChild("ArmoryService"))
	table.insert(SERVICES, { name = "ArmoryService", service = ArmoryService })
	-- 2026-12-04 Hexball machine: needs MapMarkers, EconomyService, WeaponService, PerkService, PowerupService.
	GumService = require(script.Parent:WaitForChild("GumService"))
	table.insert(SERVICES, { name = "GumService", service = GumService })
	TrapService = require(script.Parent:WaitForChild("TrapService")) -- gap step 13: Shock Gate traps
	table.insert(SERVICES, { name = "TrapService", service = TrapService })
	MapExtrasService = require(script.Parent:WaitForChild("MapExtrasService")) -- D-137 turret, gates, springs
	table.insert(SERVICES, { name = "MapExtrasService", service = MapExtrasService })
	ShieldService = require(script.Parent:WaitForChild("ShieldService")) -- gap step 14: Coffin Lid shield
	table.insert(SERVICES, { name = "ShieldService", service = ShieldService })
	RiteService = require(script.Parent:WaitForChild("RiteService")) -- gap step 15: Forge rites
	table.insert(SERVICES, { name = "RiteService", service = RiteService })
	-- D-091 Grave Charge placeable mines: needs MapMarkers, InteractionService, EconomyService, DamageService.
	MineService = require(script.Parent:WaitForChild("MineService"))
	table.insert(SERVICES, { name = "MineService", service = MineService })
	-- Round loop (D-022): needs SpawnService + NPCService; starts last so everything it drives is ready.
	RoundService = require(script.Parent:WaitForChild("RoundService"))
	table.insert(SERVICES, { name = "RoundService", service = RoundService })
	-- D-125 lore pieces per map: needs MapMarkers, ProfileService (saved finds).
	table.insert(SERVICES, { name = "LoreService", service = require(script.Parent:WaitForChild("LoreService")) })
	-- D-124 rescue / extraction ending: needs MapMarkers, ZoneService, EconomyService, InteractionService, RoundService.
	table.insert(
		SERVICES,
		{ name = "ExtractionService", service = require(script.Parent:WaitForChild("ExtractionService")) }
	)
	-- Final-round boss (D-040): RoundService drives it through hooks (set below).
	BossService = require(script.Parent:WaitForChild("BossService"))
	table.insert(SERVICES, { name = "BossService", service = BossService })
	-- D-092 the blood rite: soul harvest, the Blood Heart, the Blood Pit arena and the Abbot's attacks.
	RitualService = require(script.Parent:WaitForChild("RitualService"))
	table.insert(SERVICES, { name = "RitualService", service = RitualService })
	-- D-114 Soul Seals mission (Hollowmere only; idle on other maps)
	SoulSealsService = require(script.Parent:WaitForChild("SoulSealsService"))
	table.insert(SERVICES, { name = "SoulSealsService", service = SoulSealsService })
	-- Gap step 7 (2026-12-05): Hound Night special rounds, driven by RoundService through hooks (set below).
	HoundService = require(script.Parent:WaitForChild("HoundService"))
	table.insert(SERVICES, { name = "HoundService", service = HoundService })
	-- D-107 STORY mode (inactive unless MapSelect set ReplicatedStorage.StoryChapter)
	StoryService = require(script.Parent:WaitForChild("StoryService"))
	table.insert(SERVICES, { name = "StoryService", service = StoryService })
	-- D-139 the players as the monster (idle until StoryService starts a fight)
	TurnedService = require(script.Parent:WaitForChild("TurnedService"))
	table.insert(SERVICES, { name = "TurnedService", service = TurnedService })
	-- D-128 story cutscenes (idle until StoryService plays one)
	CutsceneService = require(script.Parent:WaitForChild("CutsceneService"))
	table.insert(SERVICES, { name = "CutsceneService", service = CutsceneService })
end

if isDeathmatch then
	-- D-090: survivor bodies + the free-for-all (spawns, PvP damage, score, respawns); starts after the gun services.
	table.insert(
		SERVICES,
		{ name = "CharacterService", service = require(script.Parent:WaitForChild("CharacterService")) }
	)
	table.insert(
		SERVICES,
		{ name = "DeathmatchService", service = require(script.Parent:WaitForChild("DeathmatchService")) }
	)
end
for _, entry in SERVICES do
	if not EARLY[entry.name] then
		entry.service.init()
	end
end
for _, entry in SERVICES do
	if not EARLY[entry.name] then
		entry.service.start()
	end
end
print("[Main] services started; NPC rig source: " .. NPCService.getTemplateSource())
-- D-065: clients wait for this before starting the game HUD and controllers (their remotes now exist).
ReplicatedStorage:SetAttribute("ServerReady", true)

-- D-023: every new game resets points to the start value and closes the doors.
if RoundService then
	RoundService.GameOver.connect(function(round: number)
		ProfileService.endGame(round, false) -- gap step 20
	end)
	RoundService.RoundEnded.connect(ProfileService.onRoundEnded) -- D-098 round XP
	RoundService.RoundStarted.connect(DailyService.onRound) -- D-099
	RoundService.RoundStarted.connect(AnalyticsHooks.onRound)
	RoundService.GameOver.connect(function(round: number)
		AnalyticsHooks.onGameOver(round, false)
	end)
	RoundService.Victory.connect(function(round: number)
		AnalyticsHooks.onGameOver(round, true)
	end)
	RoundService.GameStarted.connect(ProfileService.resetGameXp) -- D-101
	RoundService.Victory.connect(function(round: number)
		ProfileService.endGame(round, true) -- gap step 20
	end)
	RoundService.Extracted.connect(function(round: number)
		ProfileService.endGame(round, true) -- D-124 an escape counts as a win
	end)
	local interaction = InteractionService
	local states = PlayerStateService
	local windows = BarricadeService
	RoundService.GameStarted.connect(function()
		if windows then
			windows.resetAll() -- D-026: every board back on a new game
		end
		EconomyService.resetAll()
		if interaction then
			interaction.resetDoors()
		end
		if states then
			states.respawnAll() -- D-024: everyone not standing gets a fresh character
		end
		if PerkService then
			PerkService.resetGame() -- D-028
		end
		if ArmoryService then
			ArmoryService.resetBox() -- D-041: the box starts each game at a random spot
		end
		PowerupService.resetGame() -- D-043: thresholds, timers and pickups
		GrenadeService.resetGame()
		if LootService then
			LootService.resetGame()
		end
		if GumService then
			GumService.resetGame()
		end
		StatsService.resetGame() -- D-050
		if QuestService then
			QuestService.resetGame() -- D-046: new Storm Cells
		end
		if HoundService then
			HoundService.resetGame() -- gap step 7: new hound-night schedule
		end
		if TrapService then
			TrapService.resetGame() -- gap step 13
		end
		if MapExtrasService then
			MapExtrasService.resetGame()
		end
		if ShieldService then
			ShieldService.resetGame() -- gap step 14
		end
		if RiteService then
			RiteService.resetGame() -- gap step 15
		end
		SpecialistService.resetGame() -- gap step 17
		MeleeService.resetGame() -- gap step 23
		if MineService then
			MineService.resetGame() -- D-091
		end
		-- D-138 Arcade: the whole map is open from the first second (never in the story, where doors are the mission)
		if
			interaction
			and ReplicatedStorage:GetAttribute("Difficulty") == "arcade"
			and ReplicatedStorage:GetAttribute("StoryChapter") == nil
		then
			interaction.devOpenAll()
			interaction.devPowerOn()
		end
	end)
	if HoundService then
		local HoundConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HoundConfig"))
		HoundService.setDropHook(PowerupService.dropAt)
		RoundService.setSpecialHooks({
			isSpecialRound = HoundService.isSpecialRound,
			beginNight = HoundService.beginNight,
			remaining = HoundService.remaining,
			finishNight = HoundService.finishNight,
			aftermath = HoundConfig.config.AFTERMATH,
		})
	end
	-- D-024: dead players come back at the end of every round (co-op rule).
	-- D-026: repair point totals restart every round (cap min(50 x round, 500)).
	RoundService.RoundStarted.connect(function(newRound: number)
		if windows then
			windows.resetRoundTotals()
		end
		GrenadeService.onRoundStarted(newRound)
		if GumService then
			GumService.onRoundStarted(newRound) -- gap step 16: BO3 price scaling
		end
		PowerupService.onRoundStarted() -- D-043: 4 drops per round
	end)
	RoundService.RoundEnded.connect(function()
		if states then
			states.respawnDead()
		end
	end)
end
-- D-040: the round-25 boss (spawn outside the budget, AI multipliers, player damage, reward points).
-- D-091: mines top up each round; a bleed-out takes the carried ones.
if RoundService and MineService then
	RoundService.RoundStarted.connect(MineService.onRound)
end
if PlayerStateService and not isDeathmatch then
	-- D-094: the difficulty scales the damage players take (zombies, bosses, hazards)
	local DifficultyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DifficultyConfig"))
	PlayerStateService.addDamageFilter(function(_player: Player, amount: number): number
		return amount * DifficultyConfig.logic.preset(ReplicatedStorage:GetAttribute(DifficultyConfig.ATTRIBUTE)).DAMAGE
	end)
end
if PlayerStateService and MineService then
	PlayerStateService.Died.connect(MineService.onDeath)
end
if RoundService and BossService and SpawnService then
	BossService.setDeps({
		spawnSpecial = SpawnService.spawnSpecial,
		refreshSpeed = if ZombieAIService then ZombieAIService.refreshSpeed else nil,
		damagePlayer = if PlayerStateService then PlayerStateService.damage else nil,
		award = EconomyService.award,
		dropPowerup = if PowerupService
			then function(at: Vector3)
				return PowerupService.dropAt(at, nil)
			end
			else nil,
	})
	RoundService.setBossHooks(BossService.hooks())
	-- D-093: The Foreman as the mid-game mini-boss
	RoundService.RoundStarted.connect(BossService.onRound)
	RoundService.GameStarted.connect(BossService.resetGame)
	if RitualService and ZombieAIService and PlayerStateService then
		-- D-092: the final round becomes the blood rite (RitualService drives the arena boss)
		local boss = BossService
		RitualService.setDeps({
			spawnAt = SpawnService.spawnAt,
			release = ZombieAIService.release,
			makeBoss = NPCService.makeBoss,
			adopt = boss.adopt,
			cancelPending = boss.cancelPending,
			bossFx = boss.fx,
			knock = boss.knock,
			damagePlayer = PlayerStateService.damage,
			setEnraged = boss.setEnraged,
			stopSpawns = SpawnService.stopRound,
		})
		BossService.setRitual(RitualService.begin)
		if StoryService and QuestService then
			StoryService.setDeps({
				roundSignals = RoundService,
				questClaimed = QuestService.Claimed,
				startHarvest = RitualService.startHarvest,
				spawnSpecial = SpawnService.spawnSpecial,
				aliveCount = NPCService.aliveCount,
				zombieDamaged = DamageService.ZombieDamaged,
				addStat = ProfileService.addStat,
				addXp = ProfileService.addXp,
				playCutscene = if CutsceneService then CutsceneService.play else nil,
				cancelCutscene = if CutsceneService then CutsceneService.cancel else nil,
				applyVariant = NPCService.applyVariant,
				npcDied = NPCService.Died,
				award = EconomyService.award,
				-- D-130
				zoneEnabled = ZoneService.isZoneEnabled,
				damagePlayer = PlayerStateService.damage,
				despawn = NPCService.despawn,
				isAlive = NPCService.isAlive,
				setPaused = SpawnService.setPaused,
				setNextRound = RoundService.devSetNextRound,
				openDoors = InteractionService.devOpenAll,
				powerOn = InteractionService.devPowerOn,
				turned = TurnedService,
				getAlive = NPCService.getAlive,
				-- D-140
				respawnDead = PlayerStateService.respawnDead,
				saveStory = function(player: Player, n: number, value: number)
					local profile = ProfileService.get(player)
					if profile then
						(profile :: any)["Save" .. n] = value
						ProfileService.changed(player)
					end
				end,
			})
			TurnedService.setDeps({ -- D-139 Chapter 4
				spawnAt = SpawnService.spawnAt,
				applyVariant = NPCService.applyVariant,
				damageNpc = NPCService.damage,
				despawn = NPCService.despawn,
				getAlive = NPCService.getAlive,
				npcDied = NPCService.Died,
				damagePlayer = PlayerStateService.damage,
				addDamageFilter = PlayerStateService.addDamageFilter,
				excuse = MovementGuard.excuse,
			})
			if CutsceneService and PlayerStateService then
				CutsceneService.setDeps({
					setPaused = SpawnService.setPaused,
					aliveZombies = NPCService.getAlive,
					addDamageFilter = PlayerStateService.addDamageFilter,
				})
			end
		end
		RoundService.setBossHooks(BossService.hooks()) -- again: the horde share changes with the rite
		RoundService.RoundStarted.connect(RitualService.onRound)
		RoundService.GameStarted.connect(RitualService.reset)
	end
	if SoulSealsService and PlayerStateService then
		SoulSealsService.setDeps({
			spawnAt = SpawnService.spawnAt,
			setPaused = SpawnService.setPaused,
			damagePlayer = PlayerStateService.damage,
			addStat = ProfileService.addStat,
			currentRound = SpawnService.getRound,
		})
		RoundService.setHold(SoulSealsService.holding)
		RoundService.RoundStarted.connect(SoulSealsService.onRound)
		RoundService.GameStarted.connect(SoulSealsService.reset)
	end
end
-- D-043: Bounty doubles every award; Deathtouch makes any player damage lethal (boss spared).
EconomyService.setPointScalar(PowerupService.pointScalar)
DamageService.setDamageModifier(PowerupService.damageModifier)
if BarricadeService then
	local windows = BarricadeService
	PowerupService.setHooks({
		destroyedWindows = function(): number
			local n = 0
			for _, b in MapMarkers.getBarricades() do
				if windows.closedCount(b.barricadeId) == 0 then
					n += 1
				end
			end
			return n
		end,
		rebuildAll = windows.resetAll,
		-- gap step 11: Open Reliquary (fire sale)
		boxHasMoved = if ArmoryService then ArmoryService.boxHasMoved else nil,
		fireSaleChanged = if ArmoryService then ArmoryService.refreshText else nil,
	})
end
if ArmoryService then
	ArmoryService.setFireSaleCheck(function(): boolean
		return PowerupService.isActive("fire_sale")
	end)
	if RiteService then
		local RiteConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RiteConfig"))
		ArmoryService.setRepackHook({ cost = RiteConfig.REPACK_COST, apply = RiteService.reforge })
	end
end
-- Gap step 8 (2026-12-05): the Wailing Doll lure. Thrown through GrenadeService, followed by the zombie AI, won from the box.
do
	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local LureConfig = require(Shared:WaitForChild("LureConfig")).config
	local LureModel = require(Shared:WaitForChild("LureModel"))
	if ZombieAIService then
		GrenadeService.setLureHooks({ add = ZombieAIService.addLure, remove = ZombieAIService.removeLure })
	end
	if ArmoryService then
		ArmoryService.addExtraItem(LureConfig.ID, {
			rarity = LureConfig.RARITY,
			displayName = LureConfig.DISPLAY_NAME,
			build = function(): Model
				return LureModel.build(1.6) -- bigger in the box so it reads like the guns
			end,
			canTake = function(player: Player): boolean
				return not GrenadeService.hasMaxLures(player)
			end,
			give = GrenadeService.giveLures,
		})
	end
end
-- D-044: special zombies on regular spawns; a Bloater burst hurts through last stand.
if SpawnService and VariantService then
	SpawnService.setSpawnDecorator(VariantService.decorate)
	if ZombieAIService then
		ZombieAIService.MeleeHit.connect(VariantService.onMeleeHit) -- D-127 Grave Robber
	end
	if PlayerStateService then
		VariantService.setDamageHook(PlayerStateService.damage)
	end
	if RoundService then
		RoundService.GameStarted.connect(VariantService.resetGame) -- D-095: acid puddles
	end
end
-- D-046: the charged Conduit drops a power-up.
if SkullHuntService then
	SkullHuntService.setDeps({
		award = EconomyService.award,
		grantPerk = if PerkService then PerkService.grantRandom else nil,
	})
	DamageService.setWorldHitHook(SkullHuntService.onWorldHit)
	if RoundService then
		RoundService.GameStarted.connect(SkullHuntService.resetGame)
	end
end
if QuestService then
	QuestService.setDropHook(function(position: Vector3): boolean
		return PowerupService.dropAt(position)
	end)
end
-- D-047: going down ends your kill streak.
if PlayerStateService then
	PlayerStateService.Downed.connect(ComboService.resetPlayer)
	-- D-050: downs and revives for the stats
	PlayerStateService.Downed.connect(function(player: Player)
		StatsService.add(player, "Downs")
	end)
	PlayerStateService.Revived.connect(function(player: Player, reviver: any)
		if typeof(reviver) == "Instance" and reviver:IsA("Player") and reviver ~= player then
			StatsService.add(reviver, "Revives")
		end
	end)
end

-- Gap step 5 (2026-12-05): a downed player shoots their best pistol; their guns come back on revive.
if PlayerStateService then
	local LastStandConfig =
		require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("LastStandConfig"))
	PlayerStateService.Downed.connect(function(player: Player)
		WeaponService.enterLastStand(player, LastStandConfig.LAST_STAND_PISTOL)
	end)
	PlayerStateService.Revived.connect(function(player: Player)
		WeaponService.exitLastStand(player, true)
	end)
	PlayerStateService.Died.connect(function(player: Player)
		WeaponService.exitLastStand(player, false)
	end)
end

-- Gap step 9: Spare Holster changes how many guns WeaponService lets you carry.
if PerkService then
	PerkService.setSlotLimitHook(WeaponService.setSlotLimit)
end

-- D-028: solo Second Wind lets a downed player get back up.
if PlayerStateService and PerkService then
	PlayerStateService.setSelfReviveCheck(PerkService.selfReviveTime)
end
-- D-026: zombies at a window tear its boards before climbing in.
if ZombieAIService and BarricadeService then
	ZombieAIService.setBarricadeHooks({ closedCount = BarricadeService.closedCount, tear = BarricadeService.tear })
end
-- D-024: zombie hits go through PlayerStateService so a fatal hit downs the player.
if ZombieAIService and PlayerStateService then
	ZombieAIService.setDamageHook(PlayerStateService.damage)
end

-- D-087: Static Coil (shock on reload / when downed) and Black Silk (webs). Needs a map (perks, AI).
if ZombieAIService and PlayerStateService and PerkService then
	local PerkEffectsService = require(script.Parent:WaitForChild("PerkEffectsService"))
	local ai = ZombieAIService
	PerkEffectsService.start({
		hasPerk = PerkService.hasPerk,
		getAlive = NPCService.getAlive :: any,
		isAlive = NPCService.isAlive,
		getHandle = NPCService.getHandle :: any,
		damage = function(player: Player, id: number, amount: number): boolean
			if NPCService.damage(id, amount, player) then
				EconomyService.awardKill(player)
				return true
			end
			return false
		end,
		award = function(player: Player, amount: number, reason: string)
			EconomyService.award(player, amount, reason)
		end,
		stun = ai.stun,
		stagger = ai.stagger,
		useFrag = GrenadeService.useOne,
		giveAmmo = WeaponService.addReserve,
		dropPouch = function(at: Vector3)
			PowerupService.dropAt(at, "silk_pouch")
		end,
	})
	NPCService.Died.connect(function(id: number, source: any, position: any) -- D-137 kill perks
		if typeof(source) == "Instance" and source:IsA("Player") and typeof(position) == "Vector3" then
			PerkEffectsService.onKill(source, id, position)
		end
	end)
	GrenadeService.setWebCheck(function(player: Player): boolean
		return PerkService.hasPerk(player, "perk_silk")
	end)
	WeaponService.setReloadHook(PerkEffectsService.onReload)
	MeleeService.setHitHook(PerkEffectsService.onKnifeHit)
	GrenadeService.setDetonateHook(PerkEffectsService.onFragBlast)
	PerkService.setDownedHook(PerkEffectsService.onDowned)
	ZombieAIService.setDamageHook(function(player: Player, amount: number)
		PerkEffectsService.onZombieHit(player)
		PlayerStateService.damage(player, amount)
	end)
end

-- D-020: a non-lethal headshot briefly slows the zombie (ZombieAIService only exists when a map is loaded).
if ZombieAIService then
	local ZombieFxConfig =
		require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ZombieFxConfig"))
	local ai = ZombieAIService
	DamageService.setStaggerHook(function(zombieId: number)
		ai.stagger(zombieId, ZombieFxConfig.HEADSHOT_STAGGER_TIME, ZombieFxConfig.HEADSHOT_STAGGER_SPEED_MULT)
	end)
	-- knife stun (owner 2026-12-05): a zombie you cut can't hit you until your knife animation is over
	local MeleeConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MeleeConfig"))
	DamageService.ZombieDamaged.connect(function(info: any)
		if info.damageType == "melee" and not info.killed then
			ai.stun(info.zombieId, MeleeConfig.STUN_TIME, MeleeConfig.STUN_SPEED_MULT)
		end
	end)
	-- Gap step 22 (2026-12-05): blasts low enough that do not kill take the legs (CrawlerConfig).
	local Crawler = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CrawlerConfig"))
	DamageService.setBlastHook(function(id: number, center: Vector3, damage: number, healthBefore: number)
		local handle = NPCService.getHandle(id)
		if handle == nil or not NPCService.isAlive(id) then
			return
		end
		if Crawler.logic.shouldCrawl(center.Y, handle.root.Position.Y, damage, healthBefore) then
			if NPCService.makeCrawler(id, Crawler.SPEED_MULT, Crawler.LEG_HEIGHT) then
				ai.refreshSpeed(id)
			end
		end
	end)
end

-- Every spawn starts with the starter sidearm only; slot 2 comes from a wall gun (D-025). Places without a map (no wall
-- guns) keep the two test guns so the weapon can still be tried there.
if not isDeathmatch then -- D-090: deathmatch gives a random loadout per life itself
	WeaponService.giveOnSpawn(if hasMap then WeaponConfig.START_LOADOUT else WeaponConfig.DEFAULT_LOADOUT)
end

-- Rounds (D-022): RoundService (registered above when a map exists) starts the game by itself when the first player joins
-- (RoundConfig.AUTO_START). Config.DEBUG_AUTOSTART_ROUND / DEBUG_AUTOSTART_DELAY are no longer used.

local DEBUG_SPACING = 4 -- studs between debug zombies — [ROBLOX] presentation only
local DEBUG_ROW_Z = -12 -- studs; row in front of a default SpawnLocation at the origin — [ROBLOX]

local function debugFloorY(): number
	local hit = Workspace:Raycast(Vector3.new(0, 100, DEBUG_ROW_Z), Vector3.new(0, -200, 0))
	if hit then
		return hit.Position.Y
	end
	local floor = Instance.new("Part")
	floor.Name = "DebugFloor"
	floor.Anchored = true
	floor.Size = Vector3.new(128, 1, 128)
	floor.CFrame = CFrame.new(0, -0.5, 0)
	floor.Parent = Workspace
	return 0
end

if Config.DEBUG_SPAWN_ZOMBIES_ON_START then
	local y = debugFloorY()
	local count = math.min(Config.DEBUG_SPAWN_COUNT, Config.ZOMBIE_AI_LIMIT)
	local width = (count - 1) * DEBUG_SPACING
	for i = 1, count do
		local feet = Vector3.new(-width / 2 + (i - 1) * DEBUG_SPACING, y, DEBUG_ROW_Z)
		-- face the origin (+Z)
		local handle = NPCService.spawn(CFrame.lookAt(feet, feet + Vector3.zAxis), Config.DEBUG_SPAWN_ROUND)
		if handle then
			print(string.format("[Main] debug zombie %d spawned (health %d)", handle.id, handle.maxHealth))
		end
	end
end
