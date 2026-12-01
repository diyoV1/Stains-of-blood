# Networking

> Status: **PROPOSED**

## Model
Clients send **intents**; the server validates and decides. State reaches clients by **attributes** (cheap, automatic replication) and a few events for one-shot effects.

## Replicated state (draft)
| State | Where | Written by |
|---|---|---|
| Round number, round state, zombies remaining | `ReplicatedStorage.GameState` attributes | RoundService |
| Player points | Player attribute `Points` | EconomyService |
| Player life state | Player attribute `LifeState` | PlayerStateService |
| Zombie health (for hit markers) | not replicated; server sends hit-confirm events | DamageService |

## Remotes (draft)
| Remote | Dir | Args | Validation | Rate limit | Server action |
|---|---|---|---|---|---|
| `FireWeapon` | C→S | origin: Vector3, direction: Vector3 (unit), shotId: number | alive & not downed; has weapon equipped; ammo > 0; fire-rate interval; origin within N studs of head; direction is unit vector | per weapon RPM + small tolerance | server raycast → DamageService |
| `Reload` | C→S | — | has weapon, reserve > 0, not already reloading | 1 / 0.2 s | start server reload timer |
| `Interact` | C→S | targetId: string | target exists; within range; line of sight; player state allows; enough points | 1 / 0.25 s | InteractionService |
| `HoldInteract` | C→S | targetId: string, holding: boolean | same + continuous hold tracked on server time | 4 / s | revive / repair progress |
| `HitConfirm` | S→C | kind, position | — | — | hit marker / FX |
| `Announce` | S→C | message id | — | — | round start/end UI, power on, etc. |

## Open questions
- Lag compensation for hitscan (rewind targets by client latency?) — prototype without, measure, then decide.
- `UnreliableRemoteEvent` for cosmetic tracers.
