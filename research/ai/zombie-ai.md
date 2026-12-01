# Zombie AI behaviour

> Status: DRAFT · Last updated: 2026-12-01 · Agent: bo3-researcher + gsc-analyst
> Overall confidence: targeting/speed/melee range **STRONGLY SUPPORTED**; animation timing & cooldowns **UNKNOWN**

## 1. Subject
How a standard BO3 zombie picks a target, moves, chooses walk/run/sprint, decides to melee, and interacts with barricades.

## 2. Explanation
BO3 zombies are engine **actors** driven by a **behaviour tree** plus an **animation state machine (ASM)**. Script registers condition and action functions (e.g. "should melee?", "tear a board") that the engine's tree calls. Navigation uses the engine's **navmesh** — scripts only set goals.

- **Spawning in:** a zombie first goes to its entrance (window/barricade), tears boards off one at a time (or attacks through), then climbs into the playable area.
- **Target:** each think, it picks the **closest valid player** (straight-line distance) not on its temporary ignore list. A "point of interest" (e.g. a distraction grenade) overrides players. If nothing is valid, it stands still.
- **Speed:** at spawn each zombie rolls a number in `[S, S+35)` where `S = round × 4` (set as the round ends). ≤35 → walk, ≤70 → run, otherwise sprint. So round 1 is all walkers, sprinters appear from round ~2–3 onward and dominate later. In rounds 4–9, once few zombies remain (UQ-027: best reading is <=4 still to spawn, not "one alive"; HYPOTHESIS, source not re-read) speed is forced up to sprint.
- **Melee:** allowed when the enemy is within 64 units and within ±60° of facing.
- **Goal radius:** 30 units when chasing.

## 3. Evidence
| Claim | Origin | Confidence | Source |
|---|---|---|---|
| Behaviour tree + ASM with script-registered conditions/actions | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_behavior.gsc` (`initzmbehaviorsandasm`, `*condition`, `*action`) |
| Target = closest valid player via straight-line `arraygetclosest`, with designated-target and ignore-list handling; maps can override (`closest_player_override`) | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_utility.gsc :: get_closest_valid_player` |
| Point-of-interest overrides target | [DECOMP] | STRONGLY SUPPORTED | S01 `zombiefindflesh` |
| A dvar switches to an engine ("code") enemy-selection path | [DECOMP] | STRONGLY SUPPORTED exists; which is used by retail default UNKNOWN (UQ-010) | S01 `scr_zm_use_code_enemy_selection` |
| Chase goal radius 30 | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Speed: level speed = round × 4 (×2 on easy), roll `randomintrange(S, S+35)`; ≤35 walk, ≤70 run, else sprint | [DECOMP] | STRONGLY SUPPORTED | S01 `zombie_utility.gsc :: set_run_speed`, `_zm.gsc` round loop |
| Last zombie forced to sprint in R4–R9 (and when `speed_change_max > 0`) once ≤4 remain to spawn | [DECOMP] | STRONGLY SUPPORTED | S01 `zombie_speed_up` |
| Melee condition: distance² ≤ 4096 (64 units), |yaw| ≤ 60°, has enemy, not ignoring melee | [DECOMP] | STRONGLY SUPPORTED | S01 `shared/ai/zombie.gsc :: zombieshouldmeleecondition` |
| `meleeattackdist = 64` set at spawn | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_spawner.gsc` |
| Melee damage applied on animation notetrack `zombie_melee` | [DECOMP] | STRONGLY SUPPORTED (mechanism); damage amount UNKNOWN | S01 `zombie.gsc` |
| Barricade behaviours: go to entrance, get attack spot, tear/grab/pull board, attack through boards, taunt, enter playable area, mantle | [DECOMP] | STRONGLY SUPPORTED (exist); timings UNKNOWN (UQ-021) | S01 `_zm_behavior.gsc` |
| Tearing: one zombie per attack spot (slot count from the zbarrier asset); each picks a random intact board; board opens on the `destroy_piece` animation notetrack (no script timer); zombie climbs in only when all boards are open | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_behavior.gsc`, `_zm_blockers.gsc`; see `research/zombies/barricades.md` |
| Attack through window: player alive, not downed, within 109.8 units (2D) + 50 % roll (`zombie_reachin_freq`); hit lands only if the player is also within 51 units of the window's repair point; needs asset reach-through support while boards remain | [DECOMP] | STRONGLY SUPPORTED; damage UNKNOWN (UQ-011) | S01 `zombieshouldattackthroughboardscondition`, `notetrackboardmelee` |
| Attack cooldown, melee damage per hit, animation durations | — | UNKNOWN (animation/asset-driven) | |
| Stuck/out-of-world failsafe respawns | [DECOMP] | STRONGLY SUPPORTED | see spawning doc |

## 4. Sources and URLs
- S01 https://github.com/ate47/bo3-source @ fe040b1

## 5. Relevant code references
- `scripts/zm/_zm_behavior.gsc :: zombiefindflesh, zombieupdategoal, zombieshouldtearcondition, zombieshouldattackthroughboardscondition, zombieshouldenterplayablecondition, zombie*action`
- `scripts/zm/_zm_utility.gsc :: get_closest_valid_player, get_zombie_point_of_interest`
- `scripts/shared/ai/zombie.gsc :: zombieshouldmeleecondition, zombienotetrackmeleefire`
- `scripts/shared/ai/zombie_utility.gsc :: set_zombie_run_cycle, set_run_speed, zombie_speed_up`
- Engine calls used (not script-defined): `setgoal`, `positionquery_source_navigation`, `getclosestpointonnavmesh`, `pushactors`.

Speed mix by round (reference model, roll range `[4R', 4R'+35)` where R' is the round just completed):

| Next round | Roll range | Mix |
|---|---|---|
| 2 | 4–38 | mostly walk, few run |
| 5 | 16–50 | walk/run |
| 10 | 36–70 | all run |
| 11+ | ≥40 | run → sprint; all sprint once range starts above 70 (round ≥ 19) |

## 6. Verified behaviour
None at VERIFIED yet.

## 7. Assumptions
- (Resolved, UQ-026; reference model `move_speed_roll_range_for_round`) Round 1: init sets `zombie_move_speed = 1` when the round is 1, so rolls are in [1, 36) → all walkers. [DECOMP] STRONGLY SUPPORTED.
- 64 units ≈ melee reach; conversion to studs pending UQ-006.

## 8. Unknowns
- UQ-010 retail target-selection path (script vs code).
- UQ-011 melee damage, attack cooldown, animation-driven timings.
- UQ-021 board tear time per board (animation-driven); UQ-020 boards per barricade and attack slots (zbarrier asset data). See `research/zombies/barricades.md`.
- UQ-006 units.

## 9. Roblox implementation considerations
1. **BO3:** engine actor + behaviour tree + ASM + navmesh; script supplies conditions/actions.
2. **Purpose:** readable, threatening, crowd-like pursuit; barricades buy time; speed mix ramps difficulty.
3. **Roblox differences:** no behaviour-tree engine; `PathfindingService` computes waypoint paths but doesn't steer crowds; Humanoids are costly; no notetracks (use `AnimationTrack:GetMarkerReachedSignal` for animation events).
4. **Proposal:** one server `ZombieAIService` ticking all zombies on a fixed budget (e.g. 10 Hz), each zombie a small state machine (`Entering → Breaching → Chasing → Attacking → Dead`). Path recomputed only when target moves far or path blocked; direct steering when line-of-sight. Melee check = BO3 rule (range + facing cone) converted to studs. Speed tier rolled at spawn with the BO3 formula.
5. **Trade-offs:** Exact BO3 crowd feel needs many NPCs; Roblox budget may force a lower alive cap or simplified movement (CFrame-driven/Animator-only rigs without Humanoid physics). Benchmark early (roadmap R2).
