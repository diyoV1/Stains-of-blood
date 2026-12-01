# Zombie spawning & zone management

> Status: DRAFT · Last updated: 2026-12-01 · Agent: bo3-researcher + gsc-analyst
> Overall confidence: **STRONGLY SUPPORTED** for the default logic; map data (zone layouts) UNKNOWN per map

## 1. Subject
Where and how fast zombies spawn during a round, how many may be alive at once, and how the zone system decides which spawn points are active.

## 2. Explanation
Maps are divided into **zones** (named volumes). Each zone owns spawn locations (marked structs in the map with a type such as `spawn_location`, `riser_location`, `faller_location`). Zones become **enabled** when players open doors/debris (flags), and are linked by **adjacency**.

About once per second the zone manager marks as **active** every enabled zone that contains a player, plus every enabled zone connected to it. Only spawn locations in active zones (where spawning is allowed) are used. If no player is in any valid zone, it falls back to the start zone.

The round spawner loop then: waits while 24 zombies are alive or the budget is empty → picks a spawner → spawns → decrements the budget → waits the spawn delay. The delay shrinks 5% per round and is shorter with more players.

A **failsafe** watches each zombie: if it is below the world, or hasn't moved much for a long time, it is killed and the budget is incremented so it respawns.

## 3. Evidence
| Claim | Origin | Confidence | Source |
|---|---|---|---|
| Alive cap `level.zombie_ai_limit` default 24; total actor cap `zombie_actor_limit` 31 (corpses cleared when hit) | [DECOMP] | STRONGLY SUPPORTED (default) | S01 |
| Spawner loop waits if alive ≥ cap or budget ≤ 0; also waits for flag `spawn_zombies` and at least one active zombie location | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Spawn delay: base 2.0 / 1.5 / 0.89 / 0.67 s for 1/2/3/4 players; ×0.95 for each round after 1; minimum 0.1 s; rounds above 60 treated as 60 | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Spawn delay is recomputed when the round number increments | [DECOMP] | STRONGLY SUPPORTED | S01 |
| "Respawned" zombies (from failsafe) use a 0.1 s delay instead | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Zone manager updates every ~1 s; active = occupied enabled zones + their connected enabled adjacent zones | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Fallback to the initial zone if no player is in an active spawning zone | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Spawn location types `spawn_location`, `riser_location`, `faller_location`, `custom_spawner_entry` all feed the generic `zombie_location` list; other tokens (e.g. dog locations) get their own lists | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Zone adjacency is created with flags (e.g. door opened) and can be one-way | [DECOMP] | STRONGLY SUPPORTED | S01 (`add_adjacent_zone(a, b, flag, one_way)`) |
| Failsafe: checks every 30 s (`level.failsafe_waittime`); below-world check at z < −1000; "not moved" threshold 24 units (distance² < 576); re-adds the zombie to the budget | [DECOMP] | STRONGLY SUPPORTED (exact conditions partly read) | S01 |
| How spawn points within the active list are chosen (random vs nearest) | — | UNKNOWN | spawner selection is `array::random` over *spawner entities*; location selection inside `spawn_zombie` not yet read |

## 4. Sources and URLs
- S01 https://github.com/ate47/bo3-source @ fe040b1
- Modme wiki zone tutorials (S10) — not yet read in full.

## 5. Relevant code references
- `scripts/zm/_zm.gsc :: round_spawning` — spawner loop.
- `scripts/zm/_zm.gsc :: get_zombie_spawn_delay(n_round)` — pseudocode:
  ```
  r = min(n_round, 60)
  d = {1: 2, 2: 1.5, 3: 0.89, 4: 0.67}[player_count]
  repeat (r - 1) times: d *= 0.95; if d <= 0.1: return 0.1
  return d
  ```
- `scripts/zm/_zm_zonemgr.gsc :: manage_zones(initial_zone)` — 1 s update loop; `zone_init`, `enable_zone`, `add_adjacent_zone`, `create_spawner_list(zkeys)`, `get_active_zone_names`.
- `scripts/shared/ai/zombie_utility.gsc :: round_spawn_failsafe`, `spawn_zombie`, `get_current_zombie_count`.
- Hooks: `level.fn_custom_round_ai_spawn`, `level.fn_custom_zombie_spawner_selection`, `level.zone_occupied_func`, `level.create_spawner_list_func`, `level.move_failsafe_override`, `register_custom_ai_spawn_check` (special enemies).

## 6. Verified behaviour
None at VERIFIED yet.

## 7. Assumptions
- Distances are BO3 world units; conversion to studs is a project decision (UQ-006).
- Map designers place spawn locations at windows/barricades or as risers; the code doesn't care which.

## 8. Unknowns
- UQ-007 How `spawn_zombie` picks a location among active `zombie_location`s.
- UQ-008 Special enemy (dogs etc.) scheduling — handled through custom spawn checks; not yet researched.
- UQ-006 Unit conversion.

## 9. Roblox implementation considerations
1. **BO3:** zones are map-authored volumes with flags and adjacency; a manager thread rebuilds the active spawn list each second.
2. **Purpose:** spawn zombies near players but not on top of them; unlock new areas progressively.
3. **Roblox differences:** no zone primitive. We can use tagged invisible parts (`CollectionService` tag `Zone`) with attributes (`ZoneId`, `Adjacent`, `Flag`) and spawn points tagged `ZombieSpawn` with a `Zone` attribute. Occupancy via spatial queries (`GetPartBoundsInBox`) or by checking which zone part contains each player's root.
4. **Proposal:** `ZoneService` (server): graph of zones + flags; recompute active set every 1 s (cheap: only players × zones). `SpawnService`: the BO3 loop using the active spawn list, alive cap and delay from `RoundFormulas`. Failsafe as a periodic sweep in a central NPC manager, not one thread per zombie.
5. **Trade-offs:** a 24-alive cap is probably too many *Humanoid* NPCs for a Roblox server with pathfinding; the cap must be benchmarked (risk R2 in roadmap). Keep cap configurable; a lower cap with faster spawn delay keeps similar pacing.
