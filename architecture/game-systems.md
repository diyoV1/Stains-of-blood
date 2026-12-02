# Game systems overview

> Status: **APPROVED** by owner 2026-12-01 (D-003). First gameplay implementation still needs owner go-ahead (CLAUDE.md rule 8).

## Guiding principles
- Server-authoritative: all rules and state on the server.
- Pure logic separated from Roblox services (testable outside Studio).
- One service per responsibility; explicit init/start order; no circular requires.

## Proposed services (server)
| Service | Responsibility | Depends on | Research |
|---|---|---|---|
| `RoundService` | Round state machine, budget, end-of-round, break timer | RoundFormulas, SpawnService, PlayerStateService | round-management.md |
| `SpawnService` | Spawn loop (alive cap, delay), failsafe sweep | ZoneService, NPCService, RoundFormulas | spawning-and-zones.md |
| `ZoneService` | Zone graph, flags, active spawn list (1 s) | — | spawning-and-zones.md |
| `NPCService` | Create/pool/destroy zombie models, server health, network ownership | — | zombie-health.md |
| `ZombieAIService` | Fixed-tick AI for all zombies (target, path, melee) | NPCService, PlayerStateService | zombie-ai.md |
| `DamageService` | Apply validated hits, hit-location multipliers, emit `ZombieDamaged` (D-015) | NPCService | zombie-health.md, weapons.md |
| `EconomyService` | Points award/spend/penalties | — | points-economy.md |
| `PlayerStateService` | Alive/Downed/Spectating, revive, respawn | EconomyService | last-stand.md |
| `WeaponService` | Server weapon state, shot validation, server raycast (D-015) | DamageService, PlayerStateService | weapons.md |
| `InteractionService` | Buy/repair/open/revive prompts, validation | EconomyService, ZoneService | TBD |
| `BarricadeService` | Boards per window, zombie tearing, player repair + rewards (D-012) | MapMarkers, EconomyService, NPCService | barricades.md |
| `MovementGuard` | Server sanity checks on player movement: speed/teleport/fly → pull back + log, never kick (D-014) | PlayerStateService | movement.md |
| `MapMarkers` (+ pure `MarkerSchema`) | Read & validate map markers once at start; stop on a broken map (D-011) | — | map-markers.md |

## Pure shared modules
`RoundFormulas` (count, health, spawn delay, speed roll), `PointsTable`, `Config` (all tunables with research citation + confidence).

## Client
`InputController`, `MovementController` + `CameraFeelController` (D-014; pure `MovementConfig`/`MovementStateMachine`/`MovementMath` in shared), `WeaponController` (viewmodel, recoil, local effects), `HudController` (round, points, prompts), `AudioController`.

## Prototype order (see roadmap Phase 3)
RoundFormulas → Config → NPCService → ZoneService(1 zone) → SpawnService → ZombieAIService(basic chase/melee) → DamageService + WeaponService(1 hitscan gun, moved before RoundService per D-015) → RoundService → EconomyService → PlayerStateService(down/game over) → HUD.

## Decisions requested from owner
1. ~~Approve this service split~~ — APPROVED (D-003).
2. ~~Unit conversion~~ — DECIDED (D-002): character-height ratio in `Config.UNITS_TO_STUDS`.
3. NPC approach: Humanoid zombies (simple, costly) vs custom lightweight rigs (faster, more work) — decide after benchmark R2.
