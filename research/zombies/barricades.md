# Barricades (windows / boards)

> Status: DRAFT · Last updated: 2026-12-01 · Author/agent: bo3-researcher
> Overall confidence: STRONGLY SUPPORTED for the script logic (repair reward, cap, repair loop, tear/attack-through decisions); UNKNOWN for asset-driven numbers (animation timings, stock board count, attack-slot count). Nothing is VERIFIED yet (Mod Tools cross-check pending, D-001).

## 1. Subject
BO3 (T7) Zombies window barricades: the boarded "exterior goal" entrances that zombies spawned outside the playable area must tear open before climbing in, and that players repair for points. Covers default behaviour in the shared scripts (`_zm_blockers`, `_zm_behavior`, `_zm_spawner`, `_zm_utility`, `_zm`, `_zm_score`, `_zm_powerup_carpenter`). Maps can override almost every part (hooks listed in §5). Doors and debris (also in `_zm_blockers`) are out of scope here.

## 2. Explanation
- **What a barricade is.** In BO3 each window is a script struct (`exterior_goal`) that targets a **zbarrier** entity. The zbarrier is an engine entity built from a zbarrier *asset* that defines the board pieces, their tear/repair animations, how many zombies can attack at once ("attack slots") and whether zombies may reach through or taunt. The script never hard-codes how many boards there are — it asks the entity. So "boards per barricade" is asset data, not script data.
- **Zombie side.** A zombie spawned at a window walks to it, claims a free attack spot, picks a random intact board and plays grab → (hold) → pull animations. A notetrack in the animation flips the board to "opening". Several zombies can tear at one window at the same time, one per attack spot, each on a different board. While boards remain, a zombie may instead swing through the window at a nearby player (50 % chance per check, if the barricade asset allows reach-through) or taunt (5 %). Only when **every** board is open does the zombie climb in.
- **Player side.** When a window is damaged, a use-trigger appears in front of it. Holding Use repairs one random missing board about every second while the button stays held. Each board pays the barricade's `cost` (10 by default) until the player's per-round repair total reaches the cap `min(50 × round, 500)`. Zombies standing at the window do not stop the repair, but a board that a zombie is currently pulling cannot be put back until it is fully open — and the player is standing inside the zombie's reach-through damage zone.
- **Carpenter power-up.** Restores every barricade (instantly for windows far from players, animated for nearby ones) and gives every player 200 points (× point scalar). It is only allowed to drop once at least 5 windows are fully destroyed.

## 3. Evidence
All `[DECOMP]` = S01 (ate47/bo3-source @ `fe040b1`), files fetched individually on 2026-12-01. Decomp-only claims are capped at STRONGLY SUPPORTED by project policy.

### 3.1 Boards per barricade
| Claim | Origin | Confidence | Source |
|---|---|---|---|
| Script reads the board count from the zbarrier entity (`getnumzbarrierpieces`); no board count is hard-coded for zbarrier windows | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_blockers.gsc :: blocker_init`, `_zm_utility.gsc :: all_chunks_intact / all_chunks_destroyed` |
| Count is therefore defined per zbarrier asset; maps can use different assets (so it can vary by map/window) | [DECOMP] + [HYPOTHESIS] | STRONGLY SUPPORTED (that it is asset-driven); per-map values UNKNOWN | S01, S26 |
| zbarrier asset layout has a fixed array of **6** board slots plus a `numBoardsInBarrier` field; the documented example uses 6 boards | [COMMUNITY] | HYPOTHESIS (single RE source, format partly guessed by its authors) | S26 |
| Standard BO3 windows have 6 boards | [COMMUNITY] | HYPOTHESIS — consistent with S26 and with the long-standing "6 planks" rule from earlier games (BO1 guide snippet, not BO3) — needs Mod Tools asset or in-game count (UQ-020) | S26, S27 (snippet) |
| Legacy non-zbarrier windows (separate script-model "chunks": boards, bars, grates, vents, glass) are still supported; their count = number of entities placed in Radiant | [DECOMP] | STRONGLY SUPPORTED (support exists); whether any stock BO3 map uses them UNKNOWN | S01 `blocker_init`, `remove_chunk` |
| In non-classic/non-standard game types (other than grief) zbarriers are deleted | [DECOMP] | STRONGLY SUPPORTED | S01 `should_delete_zbarriers` |

### 3.2 Zombie tear behaviour
| Claim | Origin | Confidence | Source |
|---|---|---|---|
| Retail zombies use the behaviour tree: registered conditions `zombieShouldTear`, `zombieShouldAttackThroughBoards`, `zombieShouldTaunt`, `zombieShouldEnterPlayable`, services `getChunkService`, `updateChunkService`, `updateAttackSpotService`, actions `grab/hold/pullBoardAction`, `zombieAttackThroughBoardsAction`, `zombieMantleAction` | [DECOMP] | STRONGLY SUPPORTED (registration); tree *ordering* is in the BT asset, not script — UNKNOWN | S01 `_zm_behavior.gsc :: initzmbehaviorsandasm` |
| Older scripted path `zm_spawner::tear_into_building` (with 1 s orient wait, grab/hold/pull anims) exists but no caller of its entry `zombie_goto_entrance` was found in the files read | [DECOMP] + [HYPOTHESIS] | HYPOTHESIS that it is dead code in BO3 | S01 `_zm_spawner.gsc` |
| A zombie tears while any board is not open/opening; it enters (mantles) only when **all** pieces are open/opening and it is at its tear spot | [DECOMP] | STRONGLY SUPPORTED | S01 `zombieshouldtearcondition`, `zombieshouldenterplayablecondition`, `_zm_utility :: all_chunks_destroyed` |
| Board choice: uniformly random among pieces in state "closed"; the chosen piece is set to "targetted_by_zombie" so others skip it; reverted to "closed" if that zombie dies before pulling it | [DECOMP] | STRONGLY SUPPORTED | S01 `getchunkservice`, `_zm_utility :: get_closest_non_destroyed_chunk` (random despite the name, for zbarriers), `_zm_spawner :: check_zbarrier_piece_for_zombie_death` |
| The board flips to "opening" on the `destroy_piece` animation notetrack (not on a script timer) | [DECOMP] | STRONGLY SUPPORTED | S01 `notetrackboardtear` |
| **Time per board = length of grab/hold/pull animations** (plus BT scheduling). No script timer or per-round speed-up for tearing was found | [DECOMP] | STRONGLY SUPPORTED (mechanism); duration in seconds UNKNOWN (UQ-021) | S01 |
| Upgraded ("pro") boards have `chunk_health` lives > 0; the scripted path plays extra "hold" loops per life; the BT service just zeroes the counter | [DECOMP] | STRONGLY SUPPORTED (code); how the BT consumes lives UNKNOWN | S01 `updatechunkservice`, `replace_chunk`, S26 (`numRepsToPullProBoard`) |
| Multiple zombies per window: one per **attack spot**; spot count = asset `numAttackSlots` (min 1), laid out centre + alternately right/left at multiples of the asset's horizontal offset; a zombie takes a random free spot, others wait | [DECOMP] | STRONGLY SUPPORTED (mechanism); default slot count/offset UNKNOWN (UQ-020) | S01 `blocker_attack_spots`, `_zm_spawner :: get_attack_spot(_index)`, `updateattackspotservice` |
| Attack-through check: zombie not legless; if the barrier asset does **not** support reach-through attacks, only allowed once no closed boards remain; needs a living, non-downed, visible (no zombie-blood, not ignoreme) player within **109.8** units 2D; then passes a 50 % roll (dvar `zombie_reachin_freq`, default 50) | [DECOMP] | STRONGLY SUPPORTED | S01 `zombieshouldattackthroughboardscondition`; range default `level.attack_player_thru_boards_range = 109.8` in `_zm_spawner.gsc` init |
| Attack-through damage on notetrack `zombie_window_melee`: first listed player within 109.8 units of the zombie (2D and height) **and** within 51 units (2601 = 51²) of the barricade's repair-trigger point (2D and height) takes the zombie's melee-weapon damage | [DECOMP] | STRONGLY SUPPORTED; damage amount UNKNOWN (UQ-011/UQ-017) | S01 `notetrackboardmelee` |
| Taunt: 5 % chance (dvar `zombie_taunt_freq`, default 5) if the barrier asset supports taunts | [DECOMP] | STRONGLY SUPPORTED | S01 `zombieshouldtauntcondition` |
| Zombies whose spawn struct is `find_flesh` (e.g. risers) skip the window entirely | [DECOMP] | STRONGLY SUPPORTED | S01 `shouldskipteardown`, `_zm_spawner :: should_skip_teardown` |
| A window blocks navigation (nav link disconnected or clip enabled) and repairing re-blocks it | [DECOMP] | STRONGLY SUPPORTED | S01 `blocker_init`, `blocker_trigger_think` |

### 3.3 Player repair
| Claim | Origin | Confidence | Source |
|---|---|---|---|
| Each window polls every 0.5 s; if it is damaged and has a repairable (state "open") board, a repair trigger is registered; removed when fully repaired | [DECOMP] | STRONGLY SUPPORTED | S01 `blocker_think`, `trigger_delete_on_repair` |
| Trigger: per-player radius trigger, default radius **94.21**, height **94.21** units, overridable by `radius`/`height` on the window's trigger-location struct; placed at that struct's ground position +4 up, shifted 11 units opposite its forward direction | [DECOMP] | STRONGLY SUPPORTED | S01 `blocker_trigger_think` |
| Must **hold** Use: continues only while the hold flag is set (Use down for > 250 ms, polled every 0.05 s) | [DECOMP] | STRONGLY SUPPORTED | S01 `player_fails_blocker_repair_trigger_preamble` (hold_required = 0 → `util::use_button_held`), `util_shared.gsc :: button_held_think` |
| Repair blocked if: player not valid (dead, downed/last stand, spectator, intermission, zombie), inside a revive trigger, or drinking (perk bottle etc.); solo player in intermission; `level.no_board_repair` set | [DECOMP] | STRONGLY SUPPORTED | S01 preamble, `blockerstub_update_prompt`, `_zm_utility :: is_player_valid` |
| **No zombie-proximity check**: nearby zombies do not block repair. A board being pulled is not "open" so it cannot be chosen until fully open | [DECOMP] | STRONGLY SUPPORTED | S01 preamble, `_zm_utility :: get_random_destroyed_chunk` |
| Board picked at random among "open" pieces; board animation is started in a separate thread | [DECOMP] | STRONGLY SUPPORTED | S01 `blocker_trigger_think`, `replace_chunk` |
| **Cadence: 1 s wait after each board** (unless the window struct has `script_delay` or `script_delay_min/max`, which replace it) — reward is paid after that wait, only if the player is still valid | [DECOMP] | STRONGLY SUPPORTED | S01 `do_post_chunk_repair_delay`, `util_shared.gsc :: script_delay` |
| Speed Cola (`specialty_fastreload`): only passes animation-rate scalar 0.31 to the board's "closing" animation; the 1 s loop wait ignores the perk argument | [DECOMP] | STRONGLY SUPPORTED (code as decompiled) — **contradicts** community claim that BO3 Speed Cola greatly speeds rebuilding (UQ-022) | S01 `replace_chunk`, `do_post_chunk_repair_delay`; S28 |

### 3.4 Repair reward
| Claim | Origin | Confidence | Source |
|---|---|---|---|
| Per-board `cost` defaults to **10**; overridden per window by the `zombie_cost` key on the `exterior_goal` struct (Radiant KVP) | [DECOMP] | STRONGLY SUPPORTED; 10 points/board corroborated by a BO3 guide snippet (page not readable) | S01 `blocker_trigger_think`; S29 (snippet) |
| Reward flow per board: add `cost` to the player's `rebuild_barrier_reward`; **then** pay only if the new total is **strictly below** the round cap | [DECOMP] | STRONGLY SUPPORTED | S01 `handle_post_board_repair_rewards` |
| ⇒ Effective base max per round = cap − cost when cost divides the cap: R1 → 4 paid boards (40), R2 → 9 (90), R10+ → 49 (490) | [HYPOTHESIS] (arithmetic on the above) | STRONGLY SUPPORTED (follows directly from code) | derived |
| Cap = `min(50 × round, 500)`, stored in `zombie_vars["rebuild_barrier_cap_per_round"]`, recomputed at each round start | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm.gsc :: round_think` |
| Accumulator reset to 0 for every connected player at each round start (same loop) | [DECOMP] | STRONGLY SUPPORTED | S01 `round_think` → `zm_blockers::rebuild_barrier_reward_reset` |
| Paid via `player_add_points("rebuild_board", cost)`: points = cost → `level.player_score_override` (if any) → × point scalar (double points) after rounding (UQ-013 closed: ceiling to 10, before scalar) | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_score.gsc :: player_add_points` |
| Cap is counted in **un-multiplied** cost units, so double points doubles both the per-board payout (20) and the per-round maximum (e.g. 980 at R10+ if all paid boards fall under double points) | [DECOMP] + [HYPOTHESIS] (arithmetic) | STRONGLY SUPPORTED | S01 |
| No points while `level.intermission`; reward skipped if the player became invalid during the 1 s wait (board stays repaired, accumulator not increased) | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Other per-board side effects: stats `boards`, voice line every 10th board, window-completed challenge stat | [DECOMP] | STRONGLY SUPPORTED | S01 `handle_post_board_repair_rewards`, `increment_window_repaired` |

### 3.5 Other mechanics
| Claim | Origin | Confidence | Source |
|---|---|---|---|
| Carpenter uses the "new" routine: windows ≥ 750 units from at least one player are restored instantly; windows ≤ 750 units from at least one player are restored board-by-board (one per network frame, ≤ 20 per window), then waits for the closing animation | [DECOMP] | STRONGLY SUPPORTED (note: in co-op a window can be on both lists) | S01 `_zm_powerup_carpenter.gsc :: start_carpenter_new`, `get_near_boards`, `get_far_boards`, `repair_far_boards` |
| Carpenter pays every player 200 via event `carpenter_powerup` (× point scalar); it does not touch the repair cap | [DECOMP] | STRONGLY SUPPORTED | S01 `start_carpenter_new`, `_zm_score :: player_add_points` |
| Carpenter may only drop when ≥ 5 windows are fully destroyed | [DECOMP] | STRONGLY SUPPORTED | S01 `func_should_drop_carpenter` |
| Upgraded boards (extra "lives") come from persistent upgrades (`pers_upgrade_boards`: from R10, 74 boards required) or `level.pers_carpenter_boards_active`; both are gated by level flags not set in the files read | [DECOMP] | STRONGLY SUPPORTED (code exists); whether any BO3 map enables them UNKNOWN — HYPOTHESIS: off in stock BO3 | S01 `_zm_pers_upgrades.gsc :: setup_pers_upgrade_boards`, `_zm_powerups.gsc :: is_carpenter_boards_upgraded` |
| Glass windows: a player damaging the glass pane breaks it (legacy chunk type) | [DECOMP] | STRONGLY SUPPORTED (exists) | S01 `destructible_glass_barricade` |

## 4. Sources and URLs
- S01 ate47/bo3-source @ `fe040b1` — https://github.com/ate47/bo3-source — files fetched individually via raw.githubusercontent.com into `ext/bo3-source/` (git-ignored): `scripts/zm/_zm_blockers.gsc` (read in full for windows; door/debris parts skimmed), `_zm_behavior.gsc`, `_zm_spawner.gsc`, `_zm_utility.gsc`, `_zm.gsc`, `_zm_score.gsc`, `_zm_powerup_carpenter.gsc`, `_zm_powerups.gsc`, `_zm_pers_upgrades.gsc`, `scripts/shared/util_shared.gsc`.
- S26 COD Engine Research wiki, "ZBarrier Asset" — https://codresearch.dev/index.php/ZBarrier_Asset — ACCESSED 2026-12-01.
- S27 Call of Duty Fandom wiki, "Barrier" — https://callofduty.fandom.com/wiki/Barrier — INACCESSIBLE (HTTP 402). Only search snippets seen (BO1 "6 planks per barrier"; BO2 "10 points"), not used as BO3 evidence.
- S28 Call of Duty Fandom wiki, Speed Cola — PARTIAL (search snippet: perk "greatly increase[s] the rate at which barriers are rebuilt"; BO2 variant does not). Page not read.
- S29 GameSkinny BO3 zombies guide — https://www.gameskinny.com/tips/black-ops-3-official-zombies-mode-guide/ — INACCESSIBLE (HTTP 403); search snippet: "10 extra points per board".
- SegmentNext BO3 mechanics page (https://segmentnext.com/call-of-duty-black-ops-3/mechanics) — accessed, contains nothing barricade-specific beyond "repairing barriers" earning points. Not registered as evidence.
- S02 Mod Tools `share/raw` — NOT YET CHECKED (would hold the scripts and possibly zbarrier/BT/ASM source assets).

## 5. Relevant code references
Paths are relative to the decompiled dump / Mod Tools `share/raw`.
- `scripts/zm/_zm_blockers.gsc` :: `init_blockers`, `blocker_init`, `should_delete_zbarriers`, `blocker_attack_spots`, `blocker_think`, `blocker_choke`, `blocker_trigger_think`, `player_fails_blocker_repair_trigger_preamble`, `blockerstub_update_prompt`, `has_blocker_affecting_perk`, `do_post_chunk_repair_delay`, `handle_post_board_repair_rewards`, `rebuild_barrier_reward_reset`, `replace_chunk`, `remove_chunk` (legacy chunks), `open_all_zbarriers`, `destructible_glass_barricade`.
- `scripts/zm/_zm_behavior.gsc` :: `initzmbehaviorsandasm` (registrations), `zombieshouldtearcondition`, `zombieshouldattackthroughboardscondition`, `zombieshouldtauntcondition`, `zombieshouldenterplayablecondition`, `getchunkservice`, `updatechunkservice`, `updateattackspotservice`, `findnodesservice`, `zombiegrab/hold/pullboardaction`, `zombiemantleaction`, `notetrackboardtear`, `notetrackboardmelee`.
- `scripts/zm/_zm_spawner.gsc` :: init (`attack_player_thru_boards_range` default), `should_skip_teardown`, `zombie_findnodes` (500-unit barrier search, `level.max_barrier_search_dist_override`), legacy `zombie_goto_entrance` / `tear_into_building` / `should_attack_player_thru_boards` / `window_notetracks`, `get_attack_spot`, `get_attack_spot_index`, `check_zbarrier_piece_for_zombie_death`.
- `scripts/zm/_zm_utility.gsc` :: `all_chunks_intact`, `all_chunks_destroyed`, `no_valid_repairable_boards`, `get_closest_non_destroyed_chunk`, `get_random_destroyed_chunk`, `get_non_destroyed_chunks`, `is_player_valid`.
- `scripts/zm/_zm.gsc` :: `round_think` (cap + reset).
- `scripts/zm/_zm_score.gsc` :: `player_add_points` (`rebuild_board`, `carpenter_powerup`).
- `scripts/zm/_zm_powerup_carpenter.gsc` :: `start_carpenter_new`, `get_near_boards`, `get_far_boards`, `repair_far_boards`, `func_should_drop_carpenter`.
- `scripts/shared/util_shared.gsc` :: `script_delay`, `use_button_held`, `button_held_think`.

**Map override hooks seen:** `level.zbarrier_override`, `level.no_board_repair`, `level._zm_blocker_trigger_think_return_override`, `level._use_choke_blockers` (set to 1 in `_zm.gsc`), `level.attack_player_thru_boards_range`, `level.max_barrier_search_dist_override`, `level.zbarrier_zombie_tear_notetrack_override`, `level.tear_into_position` / `level.tear_into_wait` (legacy), `level.player_score_override`, `level.use_new_carpenter_func`, `level._additional_carpenter_nodes`; per-window KVPs `zombie_cost`, `script_delay(_min/_max)`, trigger-location `radius`/`height`; dvars `zombie_reachin_freq`, `zombie_taunt_freq`.

**Pseudocode (our words) — repair loop per window:**
```
while window damaged:
  wait for a player to trigger it
  while player valid AND holding Use (>0.25 s) AND not reviving/drinking:
    board = random open board ; start its closing animation (separate thread)
    re-block navigation
    wait window.script_delay if set, else 1 s
    if player no longer valid: stop
    player.repairTotal += cost
    if player.repairTotal < cap(round): award(player, cost)   # × point scalar
    if window fully repaired or nothing repairable: stop
```
Round start: `cap = min(50 × round, 500)`; every player's `repairTotal = 0`.

## 6. Verified behaviour
None at VERIFIED yet. Upgrade path: (a) compare the functions in §5 against the Mod Tools `share/raw/scripts` copies (D-001); (b) in-game observations listed in §8.

## 7. Assumptions
- Standard classic mode, stock shared scripts, no map hooks set, no persistent upgrades active.
- The behaviour-tree path (`_zm_behavior`) is the live one in BO3; the scripted `tear_into_building` path is legacy (HYPOTHESIS — no caller found in the files read; not a full-repo search).
- `round_up_score(10, 10)` leaves 10 unchanged (UQ-013 closed: truncate then ceiling to 10).
- Board count 6 for stock windows is assumed only as a design default until UQ-020 is answered.
- Distances are BO3 units; not converted (UQ-006).

## 8. Unknowns
- **UQ-020** zbarrier asset defaults for stock windows: board count (6?), `numAttackSlots`, `attackSpotHorzOffset`, reach-through/taunt support flags, upgraded-board lives. Next: Mod Tools zbarrier assets (APE / `share/raw`) or in-game counting.
- **UQ-021** Zombie tear time per board (grab/hold/pull animation durations and BT ordering). Next: Mod Tools animation/BT assets, or in-game stopwatch (method: solo, R1 walker, single zombie, film a 6-board window, count frames between board pops).
- **UQ-022** Speed Cola and repair speed: code shows a fixed 1 s per board; community says much faster. Next: Mod Tools script copy of `do_post_chunk_repair_delay`; in-game stopwatch with/without the perk.
- UQ-011 / UQ-017 damage of a reach-through hit (zombie melee weapon damage).
- Minor (not logged): what happens to a hot-joining player's repair accumulator before the next round start (it is only initialised by the round-start reset).

## 9. Roblox implementation considerations
1. **How BO3 does it.** Engine zbarrier entity with per-piece states (closed / targetted_by_zombie / opening / open / closing), animation-notetrack-driven tearing, behaviour-tree conditions for tear / reach-through / taunt / enter, a nav link that is cut while any board stands, and a polling repair trigger with a 1 s per-board loop and a capped per-round reward.
2. **What it achieves.** Windows buy time early, give a skill-free point trickle (capped so it can't be farmed: max 490 base/round from R10), create a risk/reward choice (repairing puts you in reach-through range: 51 units from the trigger point), and spread zombie entry over time (limited attack spots, random board choice).
3. **How Roblox differs.** No zbarrier entity, no notetrack-driven behaviour trees, no nav-link cutting in `PathfindingService` (use `PathfindingModifier`/collision or keep window zombies on a scripted approach), `ProximityPrompt` has native `HoldDuration` but fires once per hold, and Humanoid animation events come from `AnimationTrack:GetMarkerReachedSignal`.
4. **Proposed implementation (for `roblox-architect`).**
   - `BarricadeService` (server) owns all windows. Pure-logic module `BarricadeState` (no Roblox APIs): array of board states, attack-spot claims, `pickBoardToTear()`, `pickBoardToRepair()`, `isFullyOpen()`, `isFullyClosed()` — unit-testable against this doc.
   - Repair: server-side loop per (player, window) started by a `ProximityPrompt` hold (short HoldDuration ≈ 0.25 s), continuing while the server sees the prompt held/player in range (`PromptButtonHoldEnded`/distance checks), one board per `RepairInterval` (Config, default 1.0 s). Validate distance from the trigger point every tick (server-side, BO3 radius 94.21 units → studs pending UQ-006). Reject while downed/reviving/drinking.
   - Reward: `EconomyService.award(player, "rebuild_board", cost)`; per-player `repairTotal` reset at round start; pay only if `repairTotal < min(50 × round, 500)` after adding (keep the strict `<` to match BO3, or document a deliberate divergence in `decisions.md`).
   - Zombies: `ZombieAIService` state `Breaching`: claim an attack spot (`AttackSlots` per window, Config), pick random closed board, play tear animation, flip the board on an animation marker; reach-through check (radius 109.8 units, 50 % roll, damage only if the target is within 51 units of the trigger point); enter only when all boards open.
   - Carpenter equivalent (original name): restore all windows, 200 points × scalar to each player, drop gate "≥ 5 windows fully open".
5. **Limitations / trade-offs.** Tear time per board and board count are UNKNOWN → expose `BoardsPerWindow` (default 6, HYPOTHESIS), `TearTimePerBoard` (tunable, flagged) and `AttackSlotsPerWindow` as Config tunables. The perk-speed question (UQ-022) is a design choice for our own perk anyway. A ProximityPrompt hold is client-initiated: the server must own the loop and the timing (never trust a client "repaired" message) and rate-limit to one board per interval.
