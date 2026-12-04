# Round management & zombie count per round

> Status: DRAFT · Last updated: 2026-12-04 · Agent: bo3-researcher (+ gsc-analyst earlier reads)
> Overall confidence: **STRONGLY SUPPORTED** (decompiled stock code re-read 2026-12-04 + independent community data agree on counts)

## 1. Subject
How BO3 Zombies runs the round loop (start → pre-spawn beat → spawn → wait for clear → between-round break → next round), how many zombies a round contains, round-start pacing and late-game scaling. Default behaviour from the shared zombies scripts; maps can override parts through hooks. Special (dog) rounds: `research/zombies/dog-rounds.md`.

## 2. Explanation
A round is a fixed **budget** of zombies (`zombie_total`). The spawner keeps spawning until the budget is used, never with more than 24 alive at once. The round ends when the budget is zero **and** no round enemies are alive (checked once per second). Then there is a **10-second break**, the round number goes up, and at the start of the next round there is a short **2.5-second beat** (8.25 s before the very first round) during which the round-start music/announcer plays and nothing spawns yet. Then health is recomputed and spawning begins.

So the real gap between killing the last zombie and the next zombie appearing is about **12.5-13.5 s** (up to 1 s poll + 10 s break + 2.5 s beat + first spawn).

The budget grows with the **square** of the round number after round 10 and with player count (solo gets half a player's worth). Rounds 1-5 are scaled down. Health rises +100 per round to R9 and +10 % per round from R10 (see `zombie-health.md`). Spawn delay shrinks 5 % per round (see `spawning-and-zones.md`). Late game is therefore: all sprinters from R19, many more zombies per round, health growing exponentially, and spawn delay reaching its 0.1 s floor at R60 solo / R54 2p / R44 3p / R39 4p (our arithmetic from the delay formula).

## 3. Evidence
All [DECOMP] = S01 @ `fe040b1`, `_zm.gsc` re-read 2026-12-04 unless noted.

| Claim | Origin | Confidence | Source |
|---|---|---|---|
| Loop: set barrier repair cap → `round_one_up` (wait) → power-up round start, reset repair reward, grenade top-up → start spawn thread (`round_spawning`: health, budget, speed-up thread, loop) → `start_of_round` → `round_wait` → `end_of_round` → respawn spectators (co-op) → set speed base → round +1 → recompute spawn delay → `round_over` (break) → repeat | [DECOMP] | STRONGLY SUPPORTED | S01 `round_think` |
| Pre-spawn beat: first round waits 6.25 s + 2 s = 8.25 s (intro); every later round waits 2.5 s, before the spawn thread starts | [DECOMP] | STRONGLY SUPPORTED (new 2026-12-04) | S01 `round_one_up` |
| Round-start music state: first round `round_start_first`; rounds 2-5 `round_start`; 6+ `round_start_short`; round end `round_end`; special rounds skip these | [DECOMP] | STRONGLY SUPPORTED (state names only; audio content not researched) | S01 `round_think`, `round_wait` |
| Announcer line on rounds 5, 10, 20, 35, 50 (random player) | [DECOMP] | STRONGLY SUPPORTED | S01 `round_one_up` |
| Budget formula (§5) | [DECOMP] | STRONGLY SUPPORTED | S01 `get_zombie_count_for_round`; matches S20/S21 R1-9 tables (S21 re-read 2026-12-04: R1 6-10, R2 8-12 for 1-4 players) |
| Default base 24, per-player term 6 | [DECOMP] | STRONGLY SUPPORTED | S01 `set_zombie_var` block |
| Budget uses `level.players.size` when the round's budget is set (round start) | [DECOMP] | STRONGLY SUPPORTED | S01 `round_spawning` |
| Round end = no live round enemies AND budget ≤ 0 AND not intermission; first check after 1 s, then every 1 s; flag `end_round_wait` forces it | [DECOMP] | STRONGLY SUPPORTED | S01 `round_wait` |
| Between-round break `zombie_between_round_time` = 10 s (hook `level.func_get_delay_between_rounds`) | [DECOMP] | STRONGLY SUPPORTED | S01 `round_over`, `get_delay_between_rounds` |
| `zombie_intermission_time` = 15 s is the **game-over** wait (scoreboard) before the end-game screen is torn down | [DECOMP] | STRONGLY SUPPORTED (resolves UQ-005) | S01 `end_game` (wait after `intermission()`) |
| Co-op: downed/spectating players respawned at round end; with `no_end_game_check`, auto-revive too | [DECOMP] | STRONGLY SUPPORTED | S01 `round_think` |
| Survivors' lethal grenades topped up at round start to 2/3/4 (if < 25 % / < 50 % / else) | [DECOMP] | STRONGLY SUPPORTED | S01 `award_grenades_for_survivors` |
| Barrier repair point cap per round = min(50 × round, 500) | [DECOMP] | STRONGLY SUPPORTED | S01 `round_think`; barricades.md |
| Zombie health recomputed at spawn-thread start, not at round end | [DECOMP] | STRONGLY SUPPORTED | S01 `round_spawning` → `ai_calculate_health` |
| Speed base set at round end from the completed round (×4), before the increment | [DECOMP] | STRONGLY SUPPORTED | S01 `round_think` |
| No per-round cap on count or health other than the integer overflow guard on health | [DECOMP] | STRONGLY SUPPORTED | S01; zombie-health.md |
| "Max 70 zombies per round from round 30" | [COMMUNITY] | **Contradicted** by S01, S20, S21 — rejected | S24 |

## 4. Sources and URLs
- S01 ate47/bo3-source @ `fe040b1` — https://github.com/ate47/bo3-source (raw files re-fetched 2026-12-04 into git-ignored `ext/`)
- S20 Zombacus — https://www.zombacus.com (calculator page fetched 2026-12-04: covers BO3 under "Normal"; values computed client-side, none shown in text)
- S21 jackhanke.github.io "The Math of COD Zombies" — https://jackhanke.github.io/posts/zombies (ACCESSED 2026-12-04)
- S24 (rejected) expertbeacon.com
- Not yet checked: S02 Mod Tools `share/raw` (needed for VERIFIED).

## 5. Relevant code references
`scripts/zm/_zm.gsc` unless noted.

- `round_think` — main loop; `round_one_up` — pre-spawn beat and round-start voice; `round_spawning` — health, budget, `zombie_speed_up` thread (round < 10), spawn loop; `round_wait`; `round_over`; `get_delay_between_rounds`; `award_grenades_for_survivors`; `end_game`.
- `get_zombie_count_for_round(n_round, n_players)`:
  ```
  total = 24
  m = n_round / 5; if m < 1: m = 1
  if n_round >= 10: m = m * (n_round * 0.15)
  if n_players == 1: total += int(0.5 * 6 * m)
  else:              total += int((n_players - 1) * 6 * m)
  return max_zombie_func(total, n_round)   # default: R1 x0.25, R2 x0.3, R3 x0.5, R4 x0.7, R5 x0.9 (int)
  ```
- Hooks: `level.max_zombie_func`, `level.zombie_total_set_func`, `level.func_get_delay_between_rounds`, `level.round_wait_func`, `level.round_spawn_func`, `level.round_end_custom_logic`, `level.zombie_round_change_custom` (replaces the pre-spawn beat), `level.round_start_custom_func`.

Timeline of one round transition (default):
```
last zombie dies ─(≤1 s poll)→ round_end music ─ 10 s break ─ round number +1
 → 2.5 s beat (round_start music) → health/budget set → first spawn → next spawn after spawn delay …
```

Worked counts (reference model):

| Round | 1p | 2p | 3p | 4p |
|---|---|---|---|---|
| 1 | 6 | 7 | 9 | 10 |
| 5 | 24 | 27 | 32 | 37 |
| 10 | 33 | 42 | 60 | 78 |
| 20 | 60 | 96 | 168 | 240 |
| 30 | 105 | 186 | 348 | 510 |

## 6. Verified behaviour
None at VERIFIED yet.

## 7. Assumptions
- Decompiled control flow is faithful; `round_one_up` is called without `thread`, so its waits block the loop (as written in the dump).
- Map overrides not active.
- `int()` truncates toward zero.

## 8. Unknowns
- UQ-002 float boundary cases (low priority).
- UQ-004 which stock maps override count/delay/break.
- Round music lengths (audio assets) — not needed; we use our own audio.

## 9. Roblox implementation considerations
1. **BO3:** one level thread with notifies; fixed rhythm of break (10 s) + beat (2.5 s).
2. **Purpose:** tension/release. The break gives time to buy and repair; the beat is a clear "here they come" signal; the exponential late game forces progression and eventually ends runs.
3. **Roblox differences:** `RoundService` state machine with `task` waits; players join and leave mid-game; session lengths are shorter than BO3 high-round play.
4. **Comparison with our implementation (read 2026-12-04, no code edited):**

| # | Area | BO3 | Ours | Gap / recommendation | Fun impact |
|---|---|---|---|---|---|
| R1 | Pre-spawn beat | 2.5 s (8.25 s first round) with round-start music before spawning | `RoundService.runGame`: `START_DELAY` 5 s before R1 only; every round spawns the moment "Active" is set | Add a `ROUND_START_BEAT` (2.5 s; first round could reuse START_DELAY) with banner + stinger. Biggest cheap pacing win; pairs with backlog #13 | High |
| R2 | Round-end cue | `round_end` music when the round clears | No round-end beat besides the state change | Fire a stinger on RoundEnded (audio backlog #1) | Medium |
| R3 | Budget player count | `level.players.size` at round start | `#Players:GetPlayers()` incl. players still in the main menu | Count only players with `InGame` (or alive in game) so a menu idler does not raise the count | Low-medium |
| R4 | Formulas | count / health / delay / speed | `RoundFormulas` matches the reference model | Parity | — |
| R5 | Break length | 10 s | 10 s | Parity | — |
| R6 | Game-over wait | 15 s | `GAME_OVER_TIME` 15 s | Parity; Config comment can drop "HYPOTHESIS" (UQ-005 resolved) | — |
| R7 | Grenade top-up | 2/3/4 at round start | Not checked (no lethal-grenade system found in this review) | Only relevant if grenades are added | Low |
| R8 | Special rounds | Optional dog rounds every 4-5 rounds (map opt-in) | None; we have variants (D-044) and a final boss at R25 (D-040) | Consider an original "pack round" every 4-6 rounds from R5: a short burst of fast weak enemies ending with a guaranteed reward. Gives mid-game climaxes the audit asks for (audit row 4/20). See dog-rounds.md | High |
| R9 | Late game | Unbounded count + 10 %/round health | Same, final boss at R25, endless after | Session length risk is a design question (backlog #6), not a parity gap | Design |

5. **Trade-offs:** exact BO3 numbers make R1-4 slow for Roblox players (6-10 walkers); the owner's "R1 one shot, R2 two shots" goal fits BO3 health exactly (150 / 250, see zombie-health.md). Any change to early pacing should be a Config tunable and recorded as a deliberate divergence in `decisions.md`.
