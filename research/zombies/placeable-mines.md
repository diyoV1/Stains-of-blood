# Placeable mines (BO3 "claymore") — research note

## 1. Subject
The wall-bought placeable mine in BO3 Zombies, re-made as our "Grave Charge" (D-091).

## 2. Explanation
In BO3 Zombies a player buys a pack of mines from a wall, plants one in front of them, and it explodes when a zombie
walks into its front arc. The mines are refilled over time. Our version keeps that loop with our own name and art.

## 3. Evidence
All from ate47/bo3-source @ `fe040b1` (S01), local clone in `ext/bo3-source/` (not committed). [DECOMP]
- `scripts/zm/_zm_spawner.gsc :: zombie_damage`: when the damaging weapon is a placeable mine (and the hit is not an
  impact), the zombie takes **round_number × randomintrange(100, 200)** damage, unless the zombie has a custom handler.
  STRONGLY SUPPORTED.
- `scripts/zm/_zm.gsc :: player_damage_override`: damage from a placeable mine to a player is **0**. STRONGLY SUPPORTED.
- `scripts/zm/_zm.gsc :: spectator_respawn`: a player brought back after dying **loses their mine weapon**. STRONGLY SUPPORTED.
- `_zm.gsc` loads `scripts/zm/_zm_placeable_mine`, but that file is **not in the dump**. So the buy cost, how many mines
  you hold, the per-round refill, the trigger arc/distance and the plant limit are all **UNKNOWN** from code.

## 4. Sources and URLs
- S01 https://github.com/ate47/bo3-source (decompiled; never treated as Treyarch's original text).
- No community page was read for this note.

## 5. Code references
See section 3. Ours: `implementation/shared/MineConfig.luau` (values + rules, spec `tests/unit/Mine.spec.luau`),
`implementation/server/MineService.luau`, `implementation/client/Weapon/MineController.luau`.

## 6. Verified behaviour
Nothing observed in the shipped game.

## 7. Assumptions [HYPOTHESIS]
- Cost 1000, hold 2, refilled to 2 at each round start (as commonly remembered; not checked against a source).
- Front arc ±60°, trigger reach 5 studs, armed 1 s after planting, blast radius 10 studs (damage falls to 50 % at the edge).
- At most 6 planted per player; planting a 7th removes the oldest.

## 8. Unknowns
The real values for everything in section 7 (`_zm_placeable_mine.gsc` missing). Check against the Mod Tools copy in
`share/raw/scripts/zm/_zm_placeable_mine.gsc` when available.

## 9. Roblox implementation considerations
- The server owns mines (positions, arming, the trigger check on Heartbeat at 10 Hz). The client only sends "plant".
- The blast uses `DamageService.explode`, so walls block it, kills give points, and players are never hurt (matches BO3).
- Dying (bleed-out) takes the mines away. Planted mines stay until a new game.
