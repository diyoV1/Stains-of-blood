# Deathmatch (PvP free-for-all) mode — research note

## 1. Subject
A versus mode for Stains of Blood: every player against every other on a small map (owner request 2026-12-05, "start
working on the pvp mode with a small death match map"). Decision D-090.

## 2. Explanation
Free-for-all deathmatch is a standard shooter mode: players spawn, kill each other, respawn after a short delay. The
first to a kill target wins, or whoever leads when the timer ends. It is **not** part of BO3 Zombies. BO3 multiplayer has
a free-for-all mode, but nothing here is taken from its data or scripts. All values are our own tuning.

## 3. Evidence
- No BO3 Zombies source applies (Zombies has no PvP). [HYPOTHESIS]
- The genre conventions below come from general shooter design knowledge, not from a source we inspected: kill target
  plus time limit, spawns away from enemies, short spawn protection, a kill feed. [HYPOTHESIS]

## 4. Sources and URLs
None consulted. No values below are VERIFIED.

## 5. Code references
- `implementation/shared/DeathmatchConfig.luau`: values and pure rules (`damage`, `pickSpawn`, `leader`, `isOver`).
  Spec: `tests/unit/Deathmatch.spec.luau`.
- `implementation/server/DeathmatchService.luau`: spawns, PvP damage hook, regen, score, match loop.
- `implementation/server/DamageService.luau :: setPlayerHitHook`: bullet rays may hit other players only while a hook is set.
- `implementation/client/Hud/DeathmatchHud.luau`: score, timer, kill feed, results.
- Map: `maps/the-pit/` (builder `tools/build_greybox.py`).

## 6. Verified behaviour (Studio, solo, 2026-12-05) [ROBLOX]
- Choosing "The Pit (PvP)" starts deathmatch mode. No zombie services run, and the DM HUD shows at once.
- The player spawns on a DMSpawns point with a random primary (seen: Warden DMR, Bastion AR) plus the Cinder P9.
- On death: Deaths +1, respawn after 3 s at another spawn.
- Reaching 20 kills → Results with the winner named → 12 s later scores reset and everyone respawns.
- **Not tested:** one player actually shooting another. That needs a 2-player Studio test (Test tab → Clients and
  Servers → 2 players).

## 7. Assumptions [HYPOTHESIS]
- KILL_LIMIT 20, TIME_LIMIT 8 min, RESPAWN 3 s, SPAWN_SHIELD 2 s, REGEN after 4 s at 40/s.
- Damage = weapon DAMAGE × falloff × (head 1.6 / body 1 / limbs 0.85). An assault rifle (38) needs 3 body shots.

## 8. Unknowns
- How the time to kill feels with real players and ping.
- Whether 8 spawns are enough for more than 6 players.

## 9. Roblox implementation considerations
- Server-authoritative: the shot goes through the same validated WeaponService → DamageService path as zombie shots.
- **No lag compensation (v1):** the server raycasts against live positions, so at high ping a moving target can be missed
  even though the shooter's screen showed a hit. Possible fix later: store character position history and rewind.
- Only bullet weapons damage players. The knife, grenades, launchers and beams do not yet (the DM loadout has none of them).
- The zombie HUD's ROUND box and points still show in PvP; they should be hidden in a later pass.
