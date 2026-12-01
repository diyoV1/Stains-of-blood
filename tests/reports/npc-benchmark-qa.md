# Test report: NPC benchmark spike (D-009 / feeds D-005)

> Commit: fd6ec47 · Date: 2026-12-01 · Tester: qa-engineer · Environment: static review + Lune 0.11.2 / StyLua 2.6.0 / Rojo 7.7.1 on Windows; **no Studio run yet** · players: n/a

## Scope
An independent review of `benchmarks/npc/**` and `tests/TestHarness.luau` against `architecture/npc-benchmark.md` (APPROVED, D-009). The review covered the test plan outline items 1, 4 and 5, Metrics §6, thresholds T1–T8, the Decision rule, the Remotes §5 table, and `benchmarks/npc/README.md`. Test plan items 2, 3 and 6 need Studio and are listed as owner checks (§ Owner Studio checks).

Not covered: the Selene lint. Selene cannot download the Roblox std on this machine, so I replaced it with a manual lint-style read (§ Static checks). No source under `benchmarks/npc/src` was changed.

## Automated results
| Check | Result |
|---|---|
| `lune run benchmarks/npc/tests/run.luau` (developer suite) | 43 passed, 0 failed |
| `lune run benchmarks/npc/tests/run_qa.luau` (new QA regression tests, `QaFindings.spec.luau`) | **2 failed by design**: they prove QA-03 and QA-04 and should pass once those are fixed |
| `stylua --check benchmarks/npc/tests` (incl. new files) | clean |
| `rojo build benchmarks/npc/npc-bench.project.json` | OK (reported by caller). `globIgnorePaths **/tests/**` keeps the QA files out of the place |
| Isolation (test plan item 5) | fd6ec47 does not touch `default.project.json` or `implementation/`. No `.rbxl/.rbxm` is tracked. `build/npc-bench.rbxl` is ignored by `.gitignore:52` |
| Reference model | not applicable: the bench uses no BO3 formulas |

## Cases
| ID | Steps | Expected (cite) | Actual | Result |
|---|---|---|---|---|
| C1 | BenchStats on known arrays and empty input | avg/p95/min/max/1 %-low, empty → 0 (spec test plan 1) | Covered by `BenchStats.spec`. Nearest-rank p95, `lowPercentMean` and `minWindowRate` are documented in `BenchStats.luau:5-12` | PASS |
| C2 | RepathScheduler: stagger N/interval ±1, budget, FIFO, stale discard | spec test plan 1, §3 | Covered for **exact** tick times. With jittered heartbeat the rate is 6–12 % low (QA-04) | PASS WITH ISSUE |
| C3 | Config attributes and defaults | spec §4 table | `BenchConfig.model.json` matches names and defaults. `BenchTunables.parseConfig` clamps to the §4 ranges (WarmupSeconds/MeasureSeconds upper bound 3600 is an addition) and sanitises RunId for the CSV | PASS |
| C4 | `BENCH_RESULT` contains every results-sheet column | spec §6 results sheet | Has Run, Rig, N, Int, Hz, Pl, HB avg/min1s/1 %low, AI avg/p95/max, Path/s, lat avg/p95, Queue max (+H1/H2), NoPath, Stuck, Respawn, Own viol, mem start/end, PhysStep, srv send data/phys, and per-client `cliN=fpsAvg/fpsMin1s/fpsLow1/recv/physRecv/mem`. The line is comma-separated `key=value` and RunId has `,`/`=`/whitespace replaced (`BenchTunables.luau:132`), so it parses | PASS |
| C5 | Fairness of AI across rigs | spec §1 "AI cost identical", §3 | Same `BenchAI` tick, scheduler, speed constant, spawn pads and jitter, nearest-target and melee-stop for every rig. Collision footprints differ (QA-02) | PASS WITH ISSUE |
| C6 | Network ownership | spec §3 | `SetNetworkOwner(nil)` after parenting (`NpcFactory.luau:250,267-270`). Checked every 5 s for unanchored rigs only (`BenchAI.luau:275-287,431-436`) | PASS (Studio confirm S7) |
| C7 | Respawn keeps count N | spec §3 Population | Despawn followed by a queued respawn, spawned in the same tick (≤ SPAWN_PER_TICK). `alive=` is in the result line | PASS (Studio confirm S7) |
| C8 | PathWorker races | spec §3 | One call in flight per NPC. Request ids are unique and come from a monotonic counter. Results for despawned NPCs are discarded and their Path is destroyed when the call returns (`BenchAI.luau:151-157,246-252`). `inFlightRequest` is set before `task.spawn`, so a synchronous completion is safe. `pcall` guarantees `onDone` runs | PASS |
| C9 | Cleanup / leaks | spec test plan 3 | On despawn: Blocked connection disconnected, driver constraints destroyed, model destroyed, Path destroyed (deferred if in flight). Metric arrays only grow while measuring. Bench-level `destroy()` is never called, which is fine because a session stop tears down the DataModel | PASS (Studio confirm S12) |
| C10 | README vs spec and code | spec Run procedure | Attribute names, defaults, modes, shortcuts, result keys and `src=` all match the code. See QA-08 and QA-09 for small gaps | PASS |

## Exploit tests (`BenchClientReport`, spec §5)
Paper review of `ClientReportReceiver.luau` + `ReportValidation.luau`. The pure part is unit-tested in `ReportValidation.spec.luau`. The gates inside the receiver (window open, once per UserId, bucket order) depend on Roblox APIs and have no unit test (QA-10), so they need Studio step S11.

| Remote | Malicious input | Expected | Actual (code path) | Unit test | Result |
|---|---|---|---|---|---|
| BenchClientReport | wrong types (number RunId, string fps, table, nil hole) | drop | `validate` → `type` checks, `table.pack(...).n` arg count (`ReportValidation.luau:44-64`) | yes | PASS |
| | NaN, +inf, −inf | drop | `validNumber` (`:31-39`) | yes | PASS |
| | negative or > 100000 | drop | `:38`, inclusive bound 100000 | yes | PASS |
| | wrong, empty or 17-char RunId | drop | `:51-56` | yes | PASS |
| | extra or missing args | drop | count must be 7 | yes | PASS |
| | flood (many sends) | 1 per 5 s bucket, cheap rejection | bucket checked **first**, before `table.pack` (`ClientReportReceiver.luau:44-52`) | bucket only | PASS (paper) |
| | send before MEASURE END | drop | `windowOpen` gate (`:53`) | **no** | PASS (paper), S11 |
| | second valid report, or rejoin and resend | drop | `accepted[UserId]` (`:53,63`) | **no** | PASS (paper), S11 |
| | spoofed player / other player's data | impossible | sender = engine first arg; no player argument is accepted | n/a | PASS |
| | "spoofed" RunId | spec: must equal server RunId | Enforced. The RunId is public (`BenchState.RunId` attribute), so it identifies the run rather than authenticating it. A client can still submit plausible fake numbers for *itself* (bench-only, accepted risk) | n/a | PASS (by design) |
| | error spam | none | No code path throws on bad input. Drops are counted silently, but the count is never printed (QA-08) | — | PASS |

## Performance
No numbers yet; this is a measurement tool. The metric definitions were reviewed against T1–T8:

- **T1** (`hbAvg` = frames / time, `hbMin1s` = lowest complete ≥ 1 s window, `hbLow1` = mean of the lowest 1 % of 1/dt): correct, and measurement-window only.
- **T2** (`aiAvgMs/aiP95Ms/aiMaxMs`, `os.clock` around the whole tick): main-thread only, as the spec intends. The max also includes spawn/respawn/churn work, the 5 s ownership sweep, and the synchronous part of `ComputeAsync` before it yields (QA-07).
- **T3**: `pathLatP95Ms` is latency, not CPU, as the spec says (`PathWorker.luau:4-6`). `queueMax` is sampled after dispatch (QA-06). `pathPerSec` vs `pathExpected` is biased low (QA-04) or high (QA-01).
- **T4**: `noPathPct` is correct. `noPathTickPct` is inflated (QA-01).
- **T5**: stuck counts once per stall when out of melee range, respawns are counted separately, and a respawned NPC gets fresh tracking, so respawns are **not** double-counted as stuck. `stuckPer100NpcMin` uses nominal tick dt, which errs conservative (QA-11).
- **T6/T7**: client `fpsMin` = min-1s window, and recv data/phys are the means of 1 s samples. Raw units are unconfirmed, per the spec.

Warm-up leakage: `setMeasuring(true)` resets every metric (`BenchAI.luau:446-451`) and heartbeat deltas are reset (`Bench.server.luau:278`). The leakage that remains is small (QA-11).

## Defects
| ID | Severity | Description | Repro / failure scenario |
|---|---|---|---|
| QA-01 | **major** | **"Path ran out" ticks are counted as no-path ticks, and the forced re-paths they cause are not counted separately.** `BenchAI.luau:337-348`: when `hasPath` is true but `waypointIndex > #waypoints`, the NPC steers straight, calls `requestNow` and increments `noPathTicks`. Spec §3 step 3 / §6 define a no-path tick as "had **no path** and steered straight". The spec's recompute trigger for "waypoints ran out" is a different event. | Autopilot player and NPCs both move at 16 studs/s, so NPCs form a train a few studs behind the player, just outside `MELEE_STOP_STUDS` = 4. Each fresh path ends at the player's position at compute time, roughly 5–15 studs away, and an NPC at 16 studs/s exhausts it in under 1 s. It then gets a "no-path tick" plus a forced `ComputeAsync`. Two effects: (a) `noPathTickPct` can approach or exceed the T4 limit of 5 % even though no path ever failed; (b) `pathPerSec` rises above `pathExpected` for trailing NPCs (up to one call per AI tick each), which the spec says indicates a scheduler fault. Both rigs are affected, but T4 and the T3 sanity check become uninterpretable. **Fix (luau-developer):** count `exhaustedTicks` apart from `noPathTicks`, and add `pathForced` / `pathScheduled` / `pathBlocked` start counters to `BENCH_RESULT`. Ask roblox-architect whether exhausted-path ticks should count toward T4. |
| QA-02 | **major** (needs architect ruling) | **Rig L's collision footprint is twice the Humanoid's width.** `NpcFactory.luau:187-190` makes the L root `2·AgentRadius × AgentHeight × AgentRadius` = 4 × 5 × 2 studs, colliding. For H6, only Torso/Head (2 wide) collide; limbs do not collide (HYPOTHESIS, Studio check S3). L is also about 2× heavier (28 vs about 13 mass units at density 0.7). The spec text ("AgentRadius-sized") allows this, but it conflicts with "same R6-like silhouette" and with comparing like with like (Q2). | At doorway D (6 studs) L NPCs pass single file while H6 NPCs pass 2–3 abreast, so L shows more crowding, stuck events and respawns (T5) and a different feel (T8) for reasons unrelated to rig cost. **Fix:** roblox-architect decides on equal footprints (e.g. an L root of about 2 × 5 × 1, matching the R6 torso) or keeps 4 × 2 and records the bias. |
| QA-03 | minor | **Clients 2 and 3 walk from the SpawnLocation into the central block on their way to their loop start.** `Bench.server.luau:60-65` assigns starts L1/L3/L5/L7, and `BenchClient.client.luau:281-298` uses a plain `Humanoid:MoveTo` with no pathfinding. Proven by `QaFindings.spec.luau` QA-03: "client 2 → L3 hits CentralBlock at (65.8, 21.4); client 3 → L5 hits CentralBlock at (57.9, 21.3)". | In 4-player runs (M5–M10), characters 2 and 3 hit the block's +Z face. They will probably slide along it (Humanoid wall sliding), but their arrival time differs between runs and they may stall at the divider before doorway D. Starting positions then differ between runs and between M5 and M6. **Fix:** give each client a first waypoint (e.g. L1 → walk the loop forward to the start index), or start every client at L1 with a time offset. |
| QA-04 | **major** | **The scheduler re-arms from the tick time instead of the due time, so the real repath interval is longer than configured when the heartbeat jitters.** `RepathScheduler.luau:185`: `nextRepathAt = now + interval`. AI ticks land on heartbeat frames, so each cycle loses up to one AI tick. Lune tests use exact 0.125 s ticks and cannot see this. Proven by `QaFindings.spec.luau` QA-04 (Bench.server's accumulator reproduced, ±10 % frame jitter): 24 NPCs / 1 s → **22.6/s (−5.8 %)**; 24 / 0.5 s → **42.6/s (−11.3 %)**; 48 / 0.5 s → **84.7/s (−11.8 %)**. 2 s and 20 Hz stay within 5 %. | M7 (0.5 s), which decides Q3, actually runs at about 0.56 s. It under-measures path load and cost by about 11 %, and the gap differs from the 1 s runs, which biases Q3 toward the shorter interval. **Fix:** for scheduled (non-forced) starts use `nextRepathAt = math.max(entry.nextRepathAt + interval, now)` (fixed grid), and keep `now + interval` only after forced/blocked starts. The QA-04 test should then pass. |
| QA-05 | minor | **No metric shows that the targets kept moving.** Nothing records the autopilot's distance or lap count. Melee-stopped NPCs, especially rig L, which holds position with `MaxForce` 20000 (`LiteDriver.luau:524-526`), can block the player in doorway D. Their loop passes head-on through NPCs coming from Z1/Z3. HYPOTHESIS until Studio. | If the player gets wedged, the run turns into a static clump: few repaths, many "stuck" NPCs outside melee, fake T5 failures or fake cheap ticks. This is more likely with L than with H6, so it biases Q2. **Fix:** report the target distance travelled during the window in `BENCH_RESULT` (server can sum per-player root displacement), and add Studio check S6. |
| QA-06 | minor | `queueMax` is sampled **after** dispatch (`BenchAI.luau:379` vs `:441`), so it under-reports the longest FIFO length by up to `maxStartsPerTick` (5 at 24/1 s, 12 at 48/0.5 s). | T3 "queue max ≤ N/2" can pass while the pre-dispatch queue exceeded N/2. Sample `queueLength()` before `scheduler:tick`'s dispatch, or record both. |
| QA-07 | minor | `aiMaxMs`/`aiP95Ms` include NPC spawning (model clone + parent + `SetNetworkOwner`), despawn, churn, the 5 s ownership sweep and the synchronous start of `ComputeAsync` (`BenchAI.luau:378-436`). | One respawn of a Humanoid clone during the window can push `aiMaxMs` over T2's 8 ms. This hits H6 harder than L and is spawn cost, not AI cost. Time spawn/churn separately (`spawnMaxMs`), or report `aiMaxMs` both with and without those ticks. |
| QA-08 | minor | The dropped-report count is only printed in `ClientReportReceiver.destroy()`, which is never called. | The owner has no signal during exploit check S11. Add `dropped=` to `BENCH_RESULT`. |
| QA-09 | minor | `pl=` is taken at MEASURE END only (`Bench.server.luau:289`), and warm-up starts when the **first** character appears. | In a 4-client run on a loaded machine, a late client could join after MEASURE START, so the window is not fully 4-player and the line does not show it. Log the player count at MEASURE START (`plStart=`). |
| QA-10 | minor (coverage) | The receiver gates (window, once-per-UserId, bucket-before-validate, PlayerRemoving cleanup) have no unit test. Spec test plan 4 "repeated sends / sending before the window ends" is only partly covered. | Cover with Studio S11, or extract the gate logic into the pure `ReportValidation` module and test it. |
| QA-11 | minor | Small warm-up/edge leakage: (a) path results from calls started in warm-up are counted in latency and success but not in `pathCalls`, so `pathDone` can exceed `pathCalls`; (b) `stuckCounted` set during warm-up suppresses that stall's stuck event in the window, but its respawn still counts; (c) `npcSeconds` uses nominal `tickDt`, while ticks are dropped on hitches (`Bench.server.luau:262-264`), so `stuckPer100NpcMin` errs high. | Negligible at 0 respawns. Note it when reading the sheet. |
| QA-12 | minor | Robustness: an error inside `ai.tick` (e.g. `SetNetworkOwner` throwing in `spawnOne` after `table.remove` at `BenchAI.luau:412`) aborts that Heartbeat call before the phase machine runs. The NPC is lost from the queue and a recurring error stalls the bench with only Output errors. | Owner: treat any red error in Output as an invalid run (S1). |

### Spec deviations listed by the developer
- **`CreateHumanoidModelFromDescriptionAsync` instead of `CreateHumanoidModelFromDescription`**: acceptable. It is wrapped in `pcall`, falls back to the manual R6 rig, and the result line reports `src=`. A missing member falls into the same `pcall`. The owner must confirm `src=description` (S2), because a `manual` H6 is not the engine rig.
- **`MAX_PATHS_IN_FLIGHT = 16`**: this is the spec §6 value, not a deviation. Acceptable. At 48/0.5 s the cap limits throughput if latency exceeds about 167 ms; T3 will show that.
- **Warm-up starts on the first character**: acceptable, provided QA-09 is addressed or S5 is checked.
- **Extra modules** (`BenchTunables`, `ReportValidation`, `DriverTypes`, `AnchoredDriver`, `ArenaLayout.spec`): acceptable. They improve testability and follow "pure logic kept free of Roblox APIs".
- **Undocumented deviation found by QA**: exhausted-path ticks counted as no-path ticks (QA-01).

### Static checks (manual Selene substitute)
No undeclared globals. No harmful shadowing. Unused exports exist but are harmless: `BenchAI.destroy`, `BotTarget.destroy`, `ClientReportReceiver.destroy` (see QA-08), `Arena.folder`. `BenchAI.luau:202-211` captures `state` before it is assigned; this is guarded with `if state and …` and is correct. `RunService.RenderStepped` (`BenchClient.client.luau:355`) may be flagged as superseded by `PreRender` depending on the std version; it is harmless for this bench. No deprecated `...Ms` Stats properties are used. Selene must still be run once the std download works.

## Owner Studio checks (first run, M1 then M2; then one 4-client run)
- **S1** Output shows `[NpcBench] config RunId=… Rig=…` matching the attributes you set, and **no red errors**. `BENCH_RESULT` has `run=` equal to your RunId.
- **S2** For H6: `src=description` in the result line. If it says `manual`, stop and report it.
- **S3** For L: NPCs stand upright on the floor (no sinking, no flying, no spinning) and move about as fast as your character. For H6: look at an NPC's Torso and Left Arm in the server Explorer during play and note `CanCollide` (QA-02 footprint).
- **S4** `alive=` equals `Count`. `respawn=` is about 0. `ownViol=0` and `ownChecks` is greater than 0 (unanchored rigs).
- **S5** (4 clients) Each client's Output shows `starting at loop point 1 / 3 / 5 / 7`. Watch clients 2 and 3 reach the loop before `MEASURE START` (QA-03). Every client is in the game before `MEASURE START`.
- **S6** During the window, check from time to time that your character keeps circling and is not wedged by NPCs in doorway D (QA-05). Note the times it was wedged.
- **S7** `aiTicks` ≈ `hz × meas` (1200 at 10 Hz / 120 s). Write down `pathPerSec` vs `pathExpected` (until QA-04/QA-01 are fixed, expect it about 6 % low at 1 s, or high if many trains form).
- **S8** Time `MEASURE START` → `MEASURE END` with a stopwatch: it should be about 120 s. This confirms that `os.clock` is wall-clock time in Studio.
- **S9** `clients=` equals the number of players, with one `cliN=` field each.
- **S10** Leak check (test plan 3): one extra run with `MeasureSeconds = 300`. `memEndMb − memStartMb` should be small and flat. `Workspace.BenchNpcs` child count stays equal to `Count`.
- **S11** Exploit check (test plan 4), in a Play session during **warm-up**, from the **client** command bar (if the command bar runs on the server in your Studio version, use a temporary LocalScript instead, and do not commit it): `local r = game.ReplicatedStorage.NpcBenchShared.BenchClientReport` and then send, about 6 s apart: `r:FireServer(0/0,1,1,1,1,1,1)`, `r:FireServer("M1",1e9,1,1,1,1,1)`, `r:FireServer("WRONG",60,60,60,1,1,1)`, `r:FireServer({},1,1,1,1,1,1)`, and a valid-looking `r:FireServer("<your RunId>",60,60,60,1,1,1)` (early, must be dropped). Then do one 20-send loop. Expected: no server errors, and at the end `clients=1` with **your real FPS** (not 60/60/60). Stop sending at least 6 s before `MEASURE END` so the real report is not rate-limited.
- **S12** Selene: once the std download works, run `selene benchmarks/npc/src` and record the result.

## Verdict
PASS WITH ISSUES

The code is well structured, the remote is correctly hardened, there are no blockers, and the isolation is clean. However, QA-01 and QA-04 bias the metrics that the D-005 decision reads (T3/T4 and Q3), and QA-02 biases Q2. **Recommendation:** fix QA-01 and QA-04, get the architect's ruling on QA-02, and then start the mandatory matrix. A full PASS also needs the Studio checks S1–S11 recorded.

```
Verdict: PASS WITH ISSUES
Defects: QA-01 major  exhausted-path ticks counted as no-path ticks; forced repaths not separated (T4/T3 misleading)
         QA-02 major  rig L collision footprint 4 studs wide vs ~2 for H6 (Q2 fairness; architect ruling)
         QA-04 major  scheduler re-arms from tick time: real path rate 6-12 % below N/interval (M7 biased)
         QA-03 minor  clients 2/3 walk into CentralBlock on the way to their loop start (proven)
         QA-05 minor  no metric showing the targets kept moving (possible doorway trap)
         QA-06 minor  queueMax sampled after dispatch
         QA-07 minor  AI tick max includes spawn/respawn/ownership sweep
         QA-08 minor  dropped-report count never printed
         QA-09 minor  player count only recorded at MEASURE END
         QA-10 minor  receiver gates not unit-tested
         QA-11 minor  small warm-up/edge leakage in path/stuck counts
         QA-12 minor  an error in ai.tick stalls the phase machine
Owner playtest needed: yes (steps in § Owner Studio checks, S1-S12)
```
