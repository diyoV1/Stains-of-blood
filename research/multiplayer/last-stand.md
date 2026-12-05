# Last stand (downed state) & revive — early notes

> Status: DRAFT (found while researching the core five; full research later) · Last updated: 2026-12-01
> Overall confidence: mixed — see table

## Evidence so far
| Claim | Origin | Confidence | Source |
|---|---|---|---|
| Base revive time 3 s; halved with the quick-revive perk (`specialty_quickrevive`); persistent upgrade can halve again | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_laststand.gsc :: revive_get_revive_time` |
| Revive trigger radius dvar set to 75 by `_zm.gsc` (laststand default 40) | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Bleed-out time read from engine dvar `player_lastStandBleedoutTime` (can be multiplied per player) | [DECOMP] | STRONGLY SUPPORTED (mechanism); **value UNKNOWN** | S01 |
| `player_base_health` = 100 | [DECOMP] | STRONGLY SUPPORTED | S01 defaults |
| Downed: lose 5% points; bleeding out: teammates lose 10% | [DECOMP] | STRONGLY SUPPORTED | see economy doc |
| Dead players respawn at end of round in co-op | [DECOMP] | STRONGLY SUPPORTED | S01 `round_think` |
| Player health regeneration: after 2.4 s without new damage health returns to full; at or below 20 % health the player instead waits 5 s, then regains 10 % of max per 0.05 s tick; short invulnerability (0.3-0.5 s) after a large hit; red overlay at <= 20 % (added 2026-12-05, `research/gap-analysis-2026-12-05.md`) | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_playerhealth.gsc :: playerhealthregen`, `playerinvul`, `healthoverlay` |
| Downed players get their best owned pistol (else the map last-stand pistol) with max ammo; a pistol they did not own is taken back after revive (added 2026-12-05) | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_laststand.gsc :: laststand_give_pistol` and its caller |

## Unknowns
UQ-015 bleed-out duration · UQ-016 player regen (answered 2026-12-05, see table; whether our build regenerates is UQ-042) · UQ-017 zombie melee damage to players (links UQ-011).

## Roblox note
Downed state = server-owned player state machine (`Alive → Downed → (Revived | BledOut) → Spectating → Respawn at round end`). Revive is a hold-interaction validated on the server (distance, line of sight, reviver state, continuous hold).
