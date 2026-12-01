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
| `FireWeapon` | C→S | origin: Vector3, direction: Vector3 (unit), shotId: number, claim: number? (log-only) | full ordered table in `weapons.md` §4: types/finite; unit dir; monotonic shotId; alive & not downed; has weapon; not reloading; ammo > 0; fire bucket; origin within slack of server head + LOS | token bucket RPM/60, burst 3 | WeaponService → DamageService raycast |
| `Reload` | C→S | — | has weapon, mag < max, reserve > 0, not already reloading | 1 / 0.2 s | start server reload timer |
| `WeaponFx` | S→C unreliable | shooter, origin, hitPos, surface | client ignores own/far | ≤ accepted shots | others' flash/tracer/impact (`weapons.md`) |
| `Interact` | C→S | targetId: string | target exists; within range; line of sight; player state allows; enough points | 1 / 0.25 s | InteractionService |
| `HoldInteract` | C→S | targetId: string, holding: boolean | same + continuous hold tracked on server time | 4 / s | revive / repair progress |
| `HitConfirm` | S→C | shotId, kind (hit/head/kill/headkill) | — | — | hit/kill feedback (`weapons.md`) |
| `Announce` | S→C | message id | — | — | round start/end UI, power on, etc. |

## Open questions
- Lag compensation for hitscan — v1 measures client-hit/server-miss via `claim`, rewind later if needed (`weapons.md` §5, D-015).
- ~~`UnreliableRemoteEvent` for cosmetic tracers~~ — proposed as server-relayed `WeaponFx` (`weapons.md`, D-015).
