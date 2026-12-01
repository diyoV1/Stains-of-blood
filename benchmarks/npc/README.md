# NPC benchmark spike (throwaway)

Builds a separate test place that compares Humanoid zombies with a lightweight physics rig while they chase players with `PathfindingService`. The results feed decision **D-005**.

- Design, matrix, thresholds and decision rule: [`architecture/npc-benchmark.md`](../../architecture/npc-benchmark.md) (approved as **D-009**). That spec is the source of truth. This page only lists the steps for running the bench on Windows.
- This is not gameplay code. It never touches `default.project.json` or `implementation/`. Place files are gitignored, so do not commit `build/`.

## Layout

```
npc-bench.project.json      Rojo project (its own DataModel)
src/shared/   -> ReplicatedStorage.NpcBenchShared   BenchConfig, BenchState, BenchClientReport, pure modules
src/server/   -> ServerScriptService.NpcBench       Bench.server.luau (entry), AI, rigs, drivers
src/client/   -> StarterPlayerScripts.NpcBenchClient  autopilot, FPS sampling, report
tests/        Lune unit tests (not synced by Rojo)
```

## Run steps (Windows, from the repo root, in Git Bash or PowerShell)

1. **Unit tests (optional, needs Lune):** `lune run benchmarks/npc/tests/run.luau`. Exit code 0 means everything passed.
2. **Build the place:**
   ```
   mkdir build            # only once; Rojo does not create the folder
   rojo build benchmarks/npc/npc-bench.project.json -o build/npc-bench.rbxl
   ```
   Open `build/npc-bench.rbxl` in Studio (File > Open from File). Rebuild after any code change. Rebuilding resets `BenchConfig` to its defaults.
3. **Configure the run:** in Explorer select `ReplicatedStorage > NpcBenchShared > BenchConfig`, then set the attributes for the matrix row in Properties > Attributes: `RunId`, `Rig` (`H6`/`L`/`H15`/`A`), `Count`, `RepathInterval`, `AiTickHz`, `TargetMode` (`players`/`bot`), plus `WarmupSeconds` (30), `MeasureSeconds` (120) and `ChurnPerSecond` (0) if needed. Invalid values are clamped and a warning is printed in Output.
4. **Start the playtest** (spec "Run procedure" §3):
   - 1 player: **Test / Play (F5)**. Do not use "Play Here".
   - 4 players: **Server & Clients** with 4 clients (older UI: "Clients and Servers").
   - 0 players (O1): **Run (F8)** with `TargetMode = bot`.
   - Do **not** press Shift+F5 during a run, because it stops the session.
5. **Don't touch the controls.** The autopilot walks each character around the loop. The server Output shows `WARMUP`, then `MEASURE START` after about 30 s, then `MEASURE END` after about 120 s more. Open the Dev Console (F9), the MicroProfiler (Ctrl+F6, or Ctrl+Alt+F6) and the stats overlays during warm-up. Take the readings at about t = 90 s (spec §5).
6. **Copy the result line.** After `MEASURE END` the clients send their reports and the **server** Output prints a single line that starts with `BENCH_RESULT,`. Copy the whole line.
7. **Feel check:** press **P** in a client window to turn the autopilot off. Run the loop by hand for about 30 s while watching the NPCs, then score the feel from 1 to 5 (spec §6). Then stop the session.

## Where to paste the result

Paste the `BENCH_RESULT` line into the **Notes** column of the results sheet for that run, or keep it next to the sheet. The sheet template is in the spec, §6 "Metrics and results sheet". Then fill the sheet columns from the line's `key=value` fields. Filled sheets go to `tests/reports/` via qa-engineer, so do not commit them yourself. Owner-read values (Dev Console heartbeat, MicroProfiler `Bench.AITick`, Performance Stats receive, feel score) go in their own columns.

Key fields, mapped to sheet columns: `hbAvg`/`hbMin1s`/`hbLow1` (HB), `aiAvgMs`/`aiP95Ms`/`aiMaxMs` (AI ms), `pathPerSec` (Path/s; compare with `pathExpected`), `pathLatAvgMs`/`pathLatP95Ms`, `queueMax` (and `queueMaxH1`/`queueMaxH2` for "does not grow"), `noPath`/`noPathPct`, `noPathTickPct`, `stuck`/`stuckPer100NpcMin`, `respawn`, `ownViol`, `memStartMb`/`memEndMb`, `physStep`, `srvDataSendKbps`/`srvPhysSendKbps`, `cliN=fpsAvg/fpsMin1s/fpsLow1/recvKbps/physRecvKbps/memMb`. `src=` shows how the Humanoid rig was built (`description` = engine-built, `manual` = in-code fallback). If it says `manual`, note that in the sheet.

Changes after the QA review (`tests/reports/npc-benchmark-qa.md`). Existing fields keep their order; new fields are **appended at the end of the line, after the `cliN=` fields**:

- `noPathTickPct` now counts only ticks where an NPC had **no path yet** (T4). Ticks where a path simply ran out while the target was out of range are `exhaustedTicks`/`exhaustedTickPct` (QA-01). `noPathTicks` and `npcTicks` (the denominator) are printed too.
- `pathCalls` = `pathScheduled` + `pathForced` (path ran out) + `pathBlocked` (`Path.Blocked` ahead). For the T3 sanity check compare **`pathSchedPerSec`** with `pathExpected`. `pathPerSec` also includes the forced and blocked calls, so it can be higher (QA-01).
- Scheduled recomputes now stay on a fixed grid of due times, so heartbeat jitter no longer makes the real interval longer. Forced and blocked recomputes restart the NPC's interval from the moment they start (QA-04).
- `queueMax`/`queueMaxH1`/`queueMaxH2` are sampled **before** each tick's path starts, which is the true peak. `queueAfterMax` is the largest queue left over after the starts, and `queueEnd` is the queue left at the last tick (QA-06).
- `aiAvgMs`/`aiP95Ms`/`aiMaxMs` (T2) cover only the AI decision part: steering plus path starts. Respawn, spawning, churn and the ownership sweep are reported as `hkAvgMs`/`hkP95Ms`/`hkMaxMs` (QA-07). In the MicroProfiler they appear as `Bench.AITick` and `Bench.Housekeeping`.
- `tickErr` = errors caught inside the AI tick since the session started, and `tickErrMeas` = the ones inside the window. **Any value above 0 makes the run invalid**: check Output for the `error in AI tick` warning (QA-12). The bench keeps running and still prints its result.
- `dropped` = `BenchClientReport` sends that were dropped (rate-limited, early, duplicate or invalid). It should be 0 in a normal run. In exploit check S11 it should rise (QA-08).

## First-run checks (before the matrix)

These are things the code cannot confirm off-Studio. Do them on the first M1 (H6) and M2 (L) runs and note the results:

1. **H6 collision footprint (QA-02, UNCONFIRMED).** During play, select an NPC in the **server** Explorer (`Workspace.BenchNpcs`). Note `CanCollide` on `Torso`, `Head`, `Left Arm` and `Left Leg`. The L rig's collision box is **2 wide x 5 tall x 1 deep**. It copies the R6 Torso footprint and assumes only Torso and Head collide. If the arms or legs show `CanCollide = true` while the game runs, report it: the L box would then have to be wider.
2. **L rig settles (QA-02).** L NPCs stand upright on the floor (no sinking, tipping, spinning or hovering) and move about as fast as your character. The box is narrower than before (it was 4 x 5 x 2), so watch for tipping.
3. **Client approach (QA-03, 4-client runs).** Each client's Output shows `starting at loop point 1 / 3 / 5 / 7 (approach L1 / L1>L2>L3 / L1>L2>L3>L4>L5 / L1>L8>L7)`. Clients 2 and 3 should walk around the central block and not into it. All four should reach their loop before `MEASURE START`.
4. **No tick errors.** `tickErr=0` in the result line.
