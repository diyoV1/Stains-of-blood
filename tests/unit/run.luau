--!strict
-- Runs every gameplay unit test with the project harness (D-007).
-- From the repo root:  lune run tests/unit/run.luau
-- Exit code 0 = all passed, 1 = at least one failure.
-- Fixture: tests/unit/fixtures/RoundFormulasExpected.luau is generated from the oracle with
--   python tests/unit/fixtures/generate_round_formulas_fixture.py

local process = require("@lune/process")
local T = require("../TestHarness")

local specs: { (typeof(T)) -> () } = {
	require("./Config.spec"),
	require("./SafeStore.spec"), -- D-129
	require("./Lobby.spec"),
	require("./Cosmetics.spec"),
	require("./Phone.spec"),
	require("./Story.spec"),
	require("./Turned.spec"),
	require("./Banner.spec"),
	require("./Attachment.spec"),
	require("./GunStats.spec"),
	require("./Ping.spec"),
	require("./Extraction.spec"),
	require("./Lore.spec"),
	require("./Cutscene.spec"),
	require("./Foley.spec"),
	require("./Spectate.spec"),
	require("./BossLogic.spec"),
	require("./ArmoryLogic.spec"),
	require("./PeekLogic.spec"),
	require("./RoundFormulas.spec"),
	require("./ZombieHealth.spec"),
	require("./Signal.spec"),
	require("./MenuSettings.spec"),
	require("./MarkerSchema.spec"),
	require("./ZoneGraph.spec"),
	require("./SpawnScheduler.spec"),
	require("./ZombieAILogic.spec"),
	require("./RepathScheduler.spec"),
	require("./MovementConfig.spec"),
	require("./MovementMath.spec"),
	require("./MovementStateMachine.spec"),
	require("./ZombiePresentationLogic.spec"),
	require("./HudMath.spec"),
	require("./WeaponConfig.spec"),
	require("./Credits.spec"),
	require("./ZombieLook.spec"),
	require("./Grenade.spec"),
	require("./Gum.spec"),
	require("./Loot.spec"),
	require("./HealthRegen.spec"),
	require("./Hound.spec"),
	require("./Lure.spec"),
	require("./Trap.spec"),
	require("./Shield.spec"),
	require("./Rite.spec"),
	require("./Specialist.spec"),
	require("./Profile.spec"),
	require("./Guide.spec"),
	require("./Crawler.spec"),
	require("./GamepadLayout.spec"),
	require("./AimAssist.spec"),
	require("./PerkExtra.spec"),
	require("./Deathmatch.spec"),
	require("./Mine.spec"),
	require("./Ritual.spec"),
	require("./Difficulty.spec"),
	require("./SkullHunt.spec"),
	require("./SoulSeals.spec"), -- D-114
	require("./Daily.spec"),
	require("./Live.spec"), -- D-134
	require("./Rewind.spec"), -- D-135
	require("./MapExtras.spec"), -- D-137
	require("./Camo.spec"),
	require("./Keybind.spec"),
	require("./WeaponMath.spec"),
	require("./WeaponAnim.spec"),
	require("./WeaponSwitch.spec"),
	require("./ZombieBodyLogic.spec"),
	require("./FxSettings.spec"),
	require("./HitReactionLogic.spec"),
	require("./AdrenalineLogic.spec"),
	require("./RoundLogic.spec"),
	require("./EconomyLogic.spec"),
	require("./LastStandLogic.spec"),
	require("./BarricadeLogic.spec"),
	require("./PerkLogic.spec"),
	require("./HazardLogic.spec"),
	require("./PowerupLogic.spec"),
	require("./FunPack.spec"),
}

for _, register in specs do
	register(T)
end

local failed = T.run()
process.exit(if failed == 0 then 0 else 1)
