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
| Player health regeneration rules | — | UNKNOWN for BO3 zombies (a Fandom page describes regen for other CoD modes) | |

## Unknowns
UQ-015 bleed-out duration · UQ-016 player regen · UQ-017 zombie melee damage to players (links UQ-011).

## Roblox note
Downed state = server-owned player state machine (`Alive → Downed → (Revived | BledOut) → Spectating → Respawn at round end`). Revive is a hold-interaction validated on the server (distance, line of sight, reviver state, continuous hold).
