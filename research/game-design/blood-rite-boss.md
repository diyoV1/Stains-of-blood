# Blood rite final boss (D-092)

## 1. Subject
The final-round boss fight of Stains of Blood: a soul harvest, a rite, and an arena fight against THE BLOOD ABBOT.

## 2. Explanation
Owner request (2026-12-05): the boss fight should feel like a ritual, with a five-point star with blood everywhere, a flat map with no cover, a much harder boss, and zombie souls leaving their bodies and kneeling in worship before the fight. This is **original design**, not a BO3 mechanic. BO3 boss fights and arenas were not researched for it.

Flow:
1. **Harvest** (round FINAL_ROUND-1): each zombie death frees a soul that kneels in rings at the start spawns, bowing together. [ROBLOX]
2. **Rite** (round FINAL_ROUND): the souls spiral up, the Blood Heart falls, a 10 s countdown runs, then all players are pulled into the Blood Pit. [ROBLOX]
3. **Fight:** a 3-phase boss. Attacks: swipe, geysers under players, charges, homing soul swarms, and blood rain (extra geysers) in phase 3. [ROBLOX]
4. **Return:** RETURN_DELAY s after the kill, everyone goes back to the map. The existing victory and endless vote (D-040) is unchanged. [ROBLOX]

## 3. Evidence
None from BO3. Our design. Studio test results are in decision D-092.

## 4. Sources and URLs
Owner request only.

## 5. Code references
- `implementation/shared/RitualConfig.luau`: numbers + pure logic (tested in `tests/unit/Ritual.spec.luau`).
- `implementation/server/RitualArena.luau`: the arena build.
- `implementation/server/RitualService.luau`: the flow and the boss AI.
- `implementation/server/BossService.luau`: hooks (`setRitual`, `adopt`, `cancelPending`, `fx`, `knock`, `setEnraged`).
- `implementation/client/Zombies/RitualFx.luau`: souls, banners, telegraphs, pit lighting and rain.

## 6. Verified behaviour
Solo Studio run with damage zeroed: every step from harvest to return works. See D-092.

## 7. Assumptions
Every number is a **HYPOTHESIS** balance placeholder. The boss is meant to be very hard: a player who stands still dies within seconds.

## 8. Unknowns
- Whether it is fair in a real 4-player game.
- Behaviour when players are downed in the pit (revive works as normal, but this is untested).
- The cost of the 70 blood pools on phones.

## 9. Roblox implementation considerations
- The arena sits at (3000,400,3000), far from any map.
- Teleports go through `MovementGuard.grantTeleport`.
- The boss uses the Humanoid's MoveTo directly (flat floor, no pathfinding needed).
- All damage goes through `PlayerStateService.damage`, so Armor and Last Stand still apply.
- The client only draws effects; all damage is decided on the server.
