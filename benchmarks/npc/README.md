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
