# Lure grenade (BO3 "Cymbal Monkey") and points of interest

## 1. Subject
How BO3 Zombies makes zombies chase a thrown distraction instead of players, and what our "Wailing Doll" copies.

## 2. Explanation
A lure is a **point of interest (POI)**: an entity registered with an attract distance. While it is active, each zombie's
"find flesh" pass asks for the nearest active POI within that distance; if there is one, the zombie goes to it instead
of a player and does not melee. When the POI is switched off, zombies go back to players. The Cymbal Monkey is a thrown
item that becomes a POI after landing, makes noise for a while, then explodes.

## 3. Evidence
| Claim | Origin | Confidence | Source |
|---|---|---|---|
| POI created with an attract distance (default 1536 units, stored squared), a number of attractor slots, an optional added value, on/off flag | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_utility.gsc :: create_zombie_point_of_interest` |
| A zombie takes the nearest active POI (distance² minus `added_poi_value`) inside its radius, skipping ignored ones; goal = ground position under the POI (or an attractor slot around it) | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_utility.gsc :: get_zombie_point_of_interest` |
| A POI overrides the player target in find flesh | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_behavior.gsc :: zombiefindflesh` (see research/ai/zombie-ai.md) |
| No melee while a POI holds the zombie | [DECOMP] | STRONGLY SUPPORTED | S01 `shared/ai/zombie.gsc :: zombieshouldmeleecondition` |
| Monkey: from the Mystery Box, a few per pickup, active for several seconds after landing, then explodes | [STOCK] play memory | HYPOTHESIS | the weapon script `_zm_weap_cymbal_monkey.gsc` is **not** in our copy of S01 (checked 2026-12-05) |

## 4. Sources and URLs
- S01 https://github.com/ate47/bo3-source @ `fe040b1` (git-ignored clone `ext/bo3-source/`), read 2026-12-05.
- Weapon script for the monkey: NOT ACCESSED (missing from the clone). Mod Tools copy: not checked.

## 5. Code references
`scripts/zm/_zm_utility.gsc :: create_zombie_point_of_interest`, `create_zombie_point_of_interest_attractor_positions`,
`get_zombie_point_of_interest`, `activate_zombie_point_of_interest`, `deactivate_zombie_point_of_interest`.

## 6. Verified behaviour
Nothing VERIFIED (no Mod Tools cross-check, no in-game test).

## 7. Assumptions
- Lifetime 8 s, 3 per box pickup, explosion at the end, box-only — HYPOTHESIS (play memory).
- 1536 units → 110 studs — [ROBLOX] HYPOTHESIS (unit conversion open, D-002).
- Attractor slots (zombies spread in a ring around the POI) are simplified to "stop within 4 studs".

## 8. Unknowns
Exact monkey lifetime, explosion damage/radius, count per pickup, refill rules, and whether dogs follow POIs (UNKNOWN).

## 9. Roblox implementation considerations
Server-only: `ZombieAIService.addLure/removeLure` keeps a list of active points; `LureConfig.logic.pick` (pure, tested)
chooses the nearest within radius each AI tick; the path scheduler already repaths to `targetPosition`, so lures reuse
normal pathfinding. The client only sends a throw intent (`GrenadeRemotes.Throw`, kind "lure"); the server validates
count, cooldown, origin and life state. Design and status: D-072.
