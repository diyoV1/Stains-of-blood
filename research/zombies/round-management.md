# Round management & zombie count per round

> Status: DRAFT · Last updated: 2026-12-01 · Agent: bo3-researcher + gsc-analyst
> Overall confidence: **STRONGLY SUPPORTED** (decompiled stock code + independent community data agree)

## 1. Subject
How BO3 Zombies runs the round loop (start → spawn → wait for clear → intermission → next round) and how many zombies a round contains. Default behaviour from the shared zombies scripts; individual maps can override parts through hooks.

## 2. Explanation
A round is a fixed **budget** of zombies (`zombie_total`). The spawner keeps spawning until the budget is used up, but never has more than a cap alive at once (24 by default). The round ends when the budget is zero **and** no round enemies are alive. Then there is a 10-second break, the round number goes up, and a new budget is computed from the round number and the number of players.

The budget grows roughly with the **square** of the round number after round 10, and it scales with player count (solo gets a reduced bonus). Rounds 1–5 are deliberately scaled down.

## 3. Evidence
| Claim | Origin | Confidence | Source |
|---|---|---|---|
| Round loop order: compute health → set budget → spawn thread → `start_of_round` → wait until clear → `end_of_round` → (respawn spectators, round-end logic) → round number +1 → recompute spawn delay → 10 s break | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Budget formula (see §5) | [DECOMP] | STRONGLY SUPPORTED | S01; matches S20/S21 tables for R1–9 exactly and R10–100 except float artefact UQ-002 |
| Default base 24, per-player term 6 | [DECOMP] | STRONGLY SUPPORTED | S01 (`set_zombie_var` defaults) |
| Round end = no live round enemies AND budget 0 (polled every 1 s), or an `end_round_wait` flag forces it | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Between-round delay `zombie_between_round_time` = 10 s (overridable via `level.func_get_delay_between_rounds`) | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Separate `zombie_intermission_time` = 15 s exists | [DECOMP] | HYPOTHESIS that it is the game-over intermission, not the between-round break | S01 |
| Player count used for the budget is `level.players.size` at the moment the round's budget is set | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Downed/spectating players are respawned at the end of a round in co-op; if *all* players are down with `no_end_game_check`, they are auto-revived | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Survivors get lethal grenades topped up at round start (2/3/4 depending on how empty they were) | [DECOMP] | STRONGLY SUPPORTED | S01 |
| "Max 70 zombies per round from round 30" | [COMMUNITY] | **Contradicted** by S01, S20, S21 — rejected | S24 |

## 4. Sources and URLs
- S01 ate47/bo3-source @ fe040b1 — https://github.com/ate47/bo3-source
- S20 Zombacus — https://www.zombacus.com
- S21 jackhanke.github.io "The Math of COD Zombies" — https://jackhanke.github.io/posts/zombies
- S24 (rejected) expertbeacon.com article
- Not yet checked: S02 Mod Tools `share/raw` copy (needed for VERIFIED).

## 5. Relevant code references
All from S01, `scripts/zm/_zm.gsc` unless noted.

- `round_think` — main loop (structure in §3, first row).
- `round_spawning` — sets `level.zombie_total = get_zombie_count_for_round(level.round_number, level.players.size)`, then spawns (see spawning doc).
- `round_wait` — every 1 s: finish when `current live zombies == 0 AND zombie_total <= 0 AND not intermission`, or when flag `end_round_wait` is set.
- `round_over` — waits `get_delay_between_rounds()` (default 10 s).
- `get_zombie_count_for_round(n_round, n_players)` — pseudocode:
  ```
  total = 24                                   # zombie_max_ai
  m = n_round / 5; if m < 1: m = 1
  if n_round >= 10: m = m * (n_round * 0.15)
  if n_players == 1: total += int(0.5 * 6 * m)
  else:              total += int((n_players - 1) * 6 * m)
  return max_zombie_func(total, n_round)        # default below; maps may replace
  ```
- `scripts/shared/ai/zombie_utility.gsc :: default_max_zombie_func` — early-round scaling: R1 ×0.25, R2 ×0.3, R3 ×0.5, R4 ×0.7, R5 ×0.9 (each `int()`), R6+ unchanged.
- Hooks a map can use: `level.max_zombie_func`, `level.zombie_total_set_func`, `level.func_get_delay_between_rounds`, `level.round_wait_func`, `level.round_spawn_func`, `level.round_end_custom_logic`.

Worked values (from `tests/reference-model/bo3_formulas.py`):

| Round | 1p | 2p | 3p | 4p |
|---|---|---|---|---|
| 1 | 6 | 7 | 9 | 10 |
| 5 | 24 | 27 | 32 | 37 |
| 10 | 33 | 42 | 60 | 78 |
| 20 | 60 | 96 | 168 | 240 |
| 30 | 105 | 186 | 348 | 510 |

## 6. Verified behaviour
None yet at VERIFIED level (policy: decompiled code needs S02 cross-check or observation).

## 7. Assumptions
- The decompiled control flow is faithful to the original.
- Map-specific overrides are not active (we model the default/"stock template" behaviour).
- `int()` truncates toward zero (all values here are positive, so equivalent to floor).

## 8. Unknowns
- UQ-002 float-precision boundary cases (does the engine compute `(r/5)*(r*0.15)` in 32-bit float? Our float32 re-check gave the same results as float64).
- UQ-004 which stock maps override `max_zombie_func` or the between-round delay.
- UQ-005 exact meaning of `zombie_intermission_time` (15 s).

## 9. Roblox implementation considerations
1. **BO3:** a level-wide thread (`round_think`) with global variables and events (`notify`/`waittill`).
2. **Purpose:** pacing — rising pressure each round with breathing room in between; player-count scaling keeps co-op challenging.
3. **Roblox differences:** no GSC-style threads/notify; use a server `RoundService` with an explicit state machine (`Intermission → Spawning → Clearing → BetweenRounds → …`) driven by `task` scheduling and signals. Players can join/leave mid-round more freely than in BO3 lobbies.
4. **Proposal:** pure `RoundFormulas` module (count/health/delay, unit-tested against the reference model) + `RoundService` state machine on the server; replicate `round number` and `state` via attributes for the HUD.
5. **Trade-offs:** Following BO3 exactly means a 4-player R30 round has 510 zombies — fine with a 24-alive cap, but late rounds get long. Keeping formula and cap as config lets us tune for Roblox session lengths. Decide how mid-round joins count (BO3 reads player count only when the budget is set).
