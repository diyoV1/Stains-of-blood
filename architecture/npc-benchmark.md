# System spec: NPC benchmark spike (risk R2, decision D-005)

> Status: **APPROVED** by owner 2026-12-01 (D-009): design, Windows as run machine, thresholds T1–T8 and tie-break accepted · drafted by roblox-architect · Throwaway test, never shipped · Research: `research/ai/zombie-ai.md`, `research/zombies/spawning-and-zones.md` · Roadmap: Phase 3, risk R2 · Feeds decision **D-005** (PENDING)

## Summary
A separate, throwaway Rojo test place in which 24 or 48 server-controlled NPCs chase players around an obstacle arena using `PathfindingService`. It compares **Humanoid zombies** with a **lightweight physics rig** (no Humanoid). It also tries three path recompute intervals and runs with 1 and 4 players. The bench script records its own numbers (server heartbeat, AI tick time, path calls, failures, stuck NPCs), and the owner adds numbers from Studio's built-in tools. The results decide D-005: which rig to use, how many zombies can be alive at once, how often to recompute paths, and how fast the AI should tick.

Nothing here is gameplay code. It does not touch `default.project.json` or `implementation/`.

## BO3 reference
1. **How BO3 does it.** Zombies are engine actors driven by a behaviour tree and animation state machine. Navigation uses the engine navmesh, and scripts only set goals (`setgoal`). `[DECOMP]` STRONGLY SUPPORTED (`research/ai/zombie-ai.md` §2–3). Default alive cap `level.zombie_ai_limit` = **24**, with a total actor cap `zombie_actor_limit` = **31**. `[DECOMP]` STRONGLY SUPPORTED, default value, maps can override (`research/zombies/spawning-and-zones.md` §3). Target = closest valid player by straight-line distance. `[DECOMP]` STRONGLY SUPPORTED (`zombie-ai.md` §3, retail path open as UQ-010). A failsafe kills and re-queues zombies that have not moved 24 units in a 30 s check. `[DECOMP]` STRONGLY SUPPORTED (`spawning-and-zones.md` §3).
2. **What it achieves.** A crowd of up to 24 pursuers that route around level geometry. It produces constant pressure and the "train" gameplay of running loops with zombies behind you.

### Why 24 and 48
- **24** = BO3's default alive cap (above). It is the parity target. If we can't hold 24, we diverge from BO3 pacing and need the R2 fallbacks.
- **48** = 2 × 24. It is **our choice, not a BO3 value** `[HYPOTHESIS]`. It has three uses: (a) it shows whether cost grows linearly or worse with NPC count; (b) it gives headroom over the 31-actor total (24 zombies + specials/corpses); (c) a desktop running Studio may be faster per server than a shared live server `[HYPOTHESIS]` (see Risks / limitations), so passing at 48 in Studio is a safety margin for 24 live.

## Goals / non-goals
**Questions this benchmark answers (each one feeds D-005):**
| # | Question | Measured by |
|---|---|---|
| Q1 | **Alive cap:** can the server hold 24 (and 48) chasing NPCs with 4 players at acceptable heartbeat? | Server heartbeat, AI tick time, network per client |
| Q2 | **Rig:** Humanoid or lightweight rig? | Same runs with each rig: cost difference + feel |
| Q3 | **Path recompute budget:** how many `ComputeAsync` calls per second can we afford, and at which interval does chasing still look right? | Calls/s, call latency, NoPath count, stuck count, feel at 0.5 / 1 / 2 s |
| Q4 | **AI tick rate:** is a 10 Hz central tick enough, and what does 20 Hz cost? | AI tick time at 10 vs 20 Hz, feel |

**Non-goals:** damage, health, rounds, spawning rules, barricades, animations quality, a real map, final art. Players are invulnerable. NPCs never attack, they only stop in melee range.

## How Roblox differs
- There is no engine actor or behaviour tree. `PathfindingService` returns a waypoint list. Following it is our job, and it does no crowd steering. `[ROBLOX]` — https://create.roblox.com/docs/characters/pathfinding
- `Path:ComputeAsync` **yields** — https://create.roblox.com/docs/reference/engine/classes/Path. The MicroProfiler guide says pathfinding work is done on **worker threads** ("RBX Worker"), so main-thread timing with `os.clock` around the call measures **latency, not CPU cost** — https://create.roblox.com/docs/studio/microprofiler. The pathfinding docs give **no published rate limit or throttle** for `ComputeAsync`. Its failure limits are a 3,000-stud direct distance, a 20,000-node budget, and ±65,536 studs vertical. Usable `PathStatus` values are `Success` and `NoPath`. The others are deprecated — https://create.roblox.com/docs/reference/engine/enums/PathStatus
- **Humanoids** run their own controller (floor detection, state machine) on every NPC. That is the cost R2 worries about. The lightweight rig removes it but loses free stair/step handling, `MoveTo`, and the default animation setup.
- **Network ownership:** unanchored parts can be auto-assigned to a nearby client. `SetNetworkOwner(nil)` keeps them on the server, but the docs warn it "may result in jittery physics interactions for clients". Anchored parts are always server-owned and their ownership cannot be changed — https://create.roblox.com/docs/physics/network-ownership. This is why "feel" is a measured metric (see Metrics).
- Studio Play runs server and client(s) on the **same machine**. 4-client tests therefore share one CPU and GPU (see Risks / limitations).

## Design

### 1. Rigs under test
| ID | Rig | Definition | Movement driver |
|---|---|---|---|
| **H6** (mandatory) | Humanoid **R6** | Default R6 rig built at runtime. Primary route: `Players:CreateHumanoidModelFromDescription(HumanoidDescription.new(), Enum.HumanoidRigType.R6)` (API not re-checked in docs this session, see Unconfirmed). Fallback: build 6 parts + Motor6Ds + `Humanoid` in code. Unused Humanoid states disabled (Climbing, Swimming, Seated, Ragdoll, FallingDown, GettingUp, Flying, StrafingNoPhysics), `BreakJointsOnDeath = false`, no name/health display. | `Humanoid:MoveTo(nextWaypoint)` re-issued each AI tick; `WalkSpeed` = bench speed |
| **L** (mandatory, primary lightweight) | **Lightweight physics rig** | Model with one **unanchored** root part (collision box; **owner ruling 2026-12-01 on QA-02: horizontal footprint matches the Humanoid rig's colliding width/depth**, so only performance differs, not crowding), plus massless, non-colliding cosmetic parts welded to it (same R6-like silhouette for fair rendering cost). **No Humanoid.** Server network owner. Low-friction `CustomPhysicalProperties` on the root. | `LinearVelocity` in **plane** mode (horizontal; gravity handles Y) sets the planar velocity toward the next waypoint. `AlignOrientation` (single-attachment goal orientation) keeps it upright and facing its heading. |
| H15 (optional) | Humanoid **R15** | As H6 with the R15 rig type | as H6 |
| A (optional) | Anchored CFrame rig | Anchored model moved each AI tick with `workspace:BulkMoveTo` (exists on WorldRoot; no performance notes in docs — https://create.roblox.com/docs/reference/engine/classes/WorldRoot) | Server sets CFrame; no physics |

**Why L is the primary lightweight rig:** It keeps physics: wall collision, gravity, NPC-to-NPC pushing (BO3 has `pushactors`, `zombie-ai.md` §5) and, most importantly, the engine's **physics replication**. We expect that to give clients smooth, interpolated motion with no extra client code `[HYPOTHESIS — this is exactly what the "feel" metric checks]`. It removes the Humanoid controller, which is the suspected cost. Mover constraints are documented as solved by the physics engine — https://create.roblox.com/docs/physics/mover-constraints.

**Why the anchored rig A is only optional:** Anchored CFrame updates replicate as property changes at AI tick rate (10 Hz). Without client-side interpolation, which is extra code, they will probably look steppy. It also needs its own collision avoidance `[HYPOTHESIS]`. Run it only if L fails on server cost.

**Rig-agnostic driver interface** (illustrative only; luau-developer owns the real code). The AI calls only these, so AI cost is identical across rigs:
```lua
-- Driver = { setGoal: (self, pos: Vector3, speed: number) -> (), stop: (self) -> (), getPosition: (self) -> Vector3 }
```

### 2. Test place layout (throwaway arena)
Separate Rojo project. It **does not touch** `default.project.json`, `implementation/` or `maps/`. Place files (`.rbxl/.rbxlx/.rbxm/.rbxmx`) are gitignored, so everything is **text**:

```
benchmarks/npc/
  npc-bench.project.json     Rojo project (its own DataModel tree)
  README.md                  how to run (points to this spec); ignored by Rojo
  src/server/…  src/client/…  src/shared/…   (see Hand-off)
  tests/…                    Lune unit tests for the pure modules
```

`npc-bench.project.json`, illustrative shape. The developer must check the Rojo 7.7.1 property/attribute syntax.
```json
{
  "name": "npc-bench",
  "globIgnorePaths": ["**/*.md", "**/tests/**"],
  "tree": {
    "$className": "DataModel",
    "ServerScriptService": { "NpcBench": { "$path": "src/server" } },
    "ReplicatedStorage": { "NpcBenchShared": { "$path": "src/shared" } },
    "StarterPlayer": { "StarterPlayerScripts": { "NpcBenchClient": { "$path": "src/client" } } },
    "Workspace": { "Floor": { "$className": "Part", "...": "anchored 240x1x240 floor" },
                   "SpawnLocation": { "$className": "SpawnLocation", "...": "player spawn, room B" } }
  }
}
```
The **floor and player SpawnLocation** are static Rojo instances, so players always spawn in the same place. **Obstacles** are a pure data table (`ArenaLayout.luau`: list of `{name, size, position}` boxes) built by the server before any NPC spawns. That keeps the layout diff-friendly and deterministic. Trade-off: obstacles are only visible during a playtest. Alternative: a Rojo `.model.json`.

Arena (top view, about 200 × 200 studs inside, walls 12 studs high, all anchored, all sizes are bench tunables):
```
 +-------------------------------------------------------------+
 | Z1                          ||                          Z2  |
 |        ROOM A               ||          ROOM B             |
 |                             D  <- narrow doorway (6 studs)  |
 |    +----+                   ||        +-----------+        |
 |    | U  |  <- U-shaped      ||        |  CENTRAL  |  loop  |
 |    | trap| dead-end pocket  ||        |   BLOCK   | around |
 |    +-  -+                   ||        +-----------+  it    |
 |                             ||                     P (player spawn)
 |  o    o    o   (pillars)    ||                             |
 |=============== wide gap (16 studs) ===  ||                  |
 | Z3                                                      Z4 |
 +-------------------------------------------------------------+
```
- **Divider wall** splits room A from room B. It has a **narrow doorway D** (6 studs wide, which must exceed 2 × AgentRadius + margin) and, at its lower end, a **wide gap**. So there are two routes, and the pathfinder has to choose one.
- **Central block** in room B (about 40 × 40) gives a **loop**. Players run around it and zombies have to re-route.
- **U-trap** in room A: a concave pocket that a greedy straight-line chaser would get stuck in. It tests that we really follow paths.
- **Pillars**: small round obstacles that add path complexity and crowd friction.
- **NPC spawn pads Z1–Z4** (tagged `BenchSpawn`): two in room A, two at the far corners. Most NPCs must pass through D or the gap.
- **Autopilot loop points** (tagged `BenchLoopPoint`, attribute `Order`): a closed loop around the central block and through doorway D. The player autopilot and the bot target follow it.
- Flat floor only (no steps), because rig L has no step-up logic. An optional ramp (slope, no step) is listed as an optional layout flag.
- This arena is **independent of the content-track C2 greybox**, which does not exist yet and so does not block the benchmark (roadmap dependency relaxed for this spike). Once C2 exists, re-running the winning config on it is optional run O7.

### 3. AI under test (identical for all rigs)
- **One central loop** (per D-003): `RunService.Heartbeat` accumulates time and runs the AI tick at `AI_TICK_HZ` (default 10 Hz). No per-NPC threads or `while` loops.
- **Each tick, per NPC:**
  1. **Retarget:** pick the nearest player character (or the bot target) by straight-line distance. This mirrors BO3 `get_closest_valid_player` (`[DECOMP]` STRONGLY SUPPORTED, `zombie-ai.md`). No ignore list or points of interest.
  2. **Melee stop:** if the target is within `MELEE_STOP_STUDS`, call `driver:stop()` and turn to face the target. No damage.
  3. **Waypoint following:** if within `WAYPOINT_REACHED_STUDS` of the current waypoint, advance. `driver:setGoal(waypoint, BENCH_SPEED)`. If there is no path yet, steer straight at the target. This is a placeholder that is counted as a "no-path tick".
  4. **Stuck tracking:** see Metrics ("Stuck events").
- **Path recompute (throttled + staggered):**
  - `PathfindingService:CreatePath(agentParams)` is called **once per NPC** and the Path object is reused. `AgentCanJump = false`, `AgentRadius`/`AgentHeight` are bench tunables, and `WaypointSpacing` is the default (4).
  - Each NPC has `nextRepathAt`. The initial value is **staggered**: `start + (i / N) * REPATH_INTERVAL`. So the N recomputes are spread evenly instead of all landing on one tick.
  - A recompute is due when `now >= nextRepathAt`, or when `Path.Blocked` fires for a waypoint **ahead** of the current one (the pattern in the Creator pathfinding guide), or when the waypoint list runs out while the target is not in range.
  - **Budget:** at most `MAX_PATH_STARTS_PER_TICK` new calls per tick and `MAX_PATHS_IN_FLIGHT` concurrent calls. Calls that are due but over budget wait in a FIFO queue, and the **queue length is a metric**.
  - Each call runs in `task.spawn`, wrapped in `pcall`. Results carry a request id, and stale results are discarded. `Status == NoPath` or a pcall error is counted and the NPC keeps its old path.
- **Network ownership:** after the NPC is parented to Workspace, call `SetNetworkOwner(nil)` on the root (all unanchored rigs). Every 5 s the bench checks `GetNetworkOwner() == nil` and counts violations, which should be 0.
- **Population:** all N NPCs spawn at test start, round-robin over Z1–Z4. Rate: `SPAWN_PER_TICK` per tick, so a 48-NPC spawn does not land in one frame. An NPC that falls below Y = `KILL_Y` or stays stuck longer than `STUCK_DESPAWN_SECONDS` is destroyed and **immediately respawned**, so the count stays N. Respawns are counted. This is the Roblox analogue of BO3's failsafe, with shorter bench timings.
- **Optional churn:** `CHURN_PER_SECOND` (default 0) destroys and respawns random NPCs. It imitates kills, to measure spawn cost (Humanoid clone vs rig build).
- **Targets:**
  - `TARGET_MODE = "players"` (default): the bench client **autopilot** walks the local character around the loop points at a steady speed. Each client starts at a different loop point. This makes runs repeatable without a human driving, and players stay client-owned like real players. Press a bench key (e.g. `P`) to toggle the autopilot off for the manual feel check.
  - `TARGET_MODE = "bot"`: a server-moved anchored target part follows the loop. Used in **Run** mode (no player).
- **Profiler labels:** wrap the AI tick in `debug.profilebegin("Bench.AITick")` / `debug.profileend()`, with sub-labels `Bench.Retarget`, `Bench.Drive`, `Bench.PathStart`. Custom labels are documented to show in the MicroProfiler — https://create.roblox.com/docs/studio/microprofiler

### 4. Run configuration
A `Configuration` instance `ReplicatedStorage.NpcBenchShared.BenchConfig`. Its attributes are editable in Studio's Properties panel **before pressing Play**, so no rebuild is needed between runs:

| Attribute | Default | Allowed |
|---|---|---|
| `RunId` | `"M1"` | free text ≤ 16 chars, copied into the result line |
| `Rig` | `"H6"` | `H6`, `L`, `H15`, `A` |
| `Count` | 24 | 1–64 |
| `RepathInterval` | 1.0 | 0.25–5 s |
| `AiTickHz` | 10 | 5–30 |
| `TargetMode` | `"players"` | `players`, `bot` |
| `WarmupSeconds` | 30 | ≥ 10 |
| `MeasureSeconds` | 120 | ≥ 60 |
| `ChurnPerSecond` | 0 | 0–5 |

### 5. Remotes
One remote, **bench-only, never shipped** (that is why it is not in `architecture/networking.md`). It saves the owner reading four client Output windows.

| Remote | Dir | Args (types) | Validation | Rate limit | Server action |
|---|---|---|---|---|---|
| `BenchClientReport` | C→S | `runId: string`, `fpsAvg: number`, `fpsMin: number`, `fpsLow1: number`, `recvKbps: number`, `physRecvKbps: number`, `memMb: number` | `typeof` checks; strings ≤ 16 chars and equal to the current server `RunId`; every number finite (reject NaN/inf), 0 ≤ x ≤ 100000; measurement window has ended; sender is a real `Player` (first `OnServerEvent` arg; no player arg accepted) | **1 per player per run** (later ones dropped) + 1 per 5 s token bucket | Store per player; include in the final server summary |

### 6. Tunables (bench only; not game Config)
| Tunable | Bench value | Source / confidence |
|---|---|---|
| `Count` | 24, 48 | 24 = BO3 `zombie_ai_limit` `[DECOMP]` STRONGLY SUPPORTED (spawning-and-zones.md); 48 = `[HYPOTHESIS]` headroom choice |
| `AI_TICK_HZ` | 10 (sweep 20, optional 5) | `[HYPOTHESIS]`, "e.g. 10 Hz" proposal in zombie-ai.md §9 |
| `REPATH_INTERVAL` | 0.5 / 1 / 2 s | `[HYPOTHESIS]`; BO3 repath cadence UNKNOWN (engine-internal) |
| `MAX_PATH_STARTS_PER_TICK` | ceil(N / (interval × tickHz)) + 2 | `[HYPOTHESIS]` (keeps the stagger, absorbs Blocked events) |
| `MAX_PATHS_IN_FLIGHT` | 16 | `[HYPOTHESIS]` |
| `BENCH_SPEED` | 16 studs/s | **UNKNOWN BO3 value** (zombie move speeds in units/s not researched). Placeholder = worst case: zombie as fast as a walking player, so it never falls behind and keeps re-pathing. 16 is the commonly used Roblox default WalkSpeed, not confirmed in the docs this session. |
| `MELEE_STOP_STUDS` | 4 | BO3 64 units `[DECOMP]` STRONGLY SUPPORTED × `UNITS_TO_STUDS` (D-002, factor HYPOTHESIS/unset) → **placeholder, flagged** |
| `WAYPOINT_REACHED_STUDS` | 2 | `[HYPOTHESIS]` (≈ half the default WaypointSpacing of 4) |
| `AgentRadius` / `AgentHeight` | 2 / 5 | Roblox defaults `[ROBLOX]` (pathfinding guide) |
| `DOOR_WIDTH` | 6 studs | `[HYPOTHESIS]`; must be > 2 × AgentRadius |
| `STUCK_DISTANCE` / `STUCK_WINDOW` | 2 studs / 5 s | `[HYPOTHESIS]`; BO3 failsafe is 24 units / 30 s `[DECOMP]` STRONGLY SUPPORTED, shortened here to catch stalls inside a 2-minute window |
| `STUCK_DESPAWN_SECONDS` | 15 | `[HYPOTHESIS]` |
| `KILL_Y` | −50 | `[HYPOTHESIS]` (BO3 uses z < −1000 units; arena-specific) |
| `SPAWN_PER_TICK` | 4 | `[HYPOTHESIS]` |

## Variants matrix
Notation: `Rig-Count-Interval-Players`, AI tick 10 Hz unless stated. Full factorial (2 × 2 × 3 × 2 = 24 runs) is too much for a solo dev, so it is staged.

**Stage 1: scaling, solo (mandatory, 4 runs)**
| Run | Rig | N | Interval | Players | Mode |
|---|---|---|---|---|---|
| M1 | H6 | 24 | 1 s | 1 | Play |
| M2 | L | 24 | 1 s | 1 | Play |
| M3 | H6 | 48 | 1 s | 1 | Play |
| M4 | L | 48 | 1 s | 1 | Play |

**Stage 2: the D-005 decisive runs, 4 players (mandatory, 2 runs, repeat each once and keep the worse result)**
| Run | Rig | N | Interval | Players | Mode |
|---|---|---|---|---|---|
| M5 | H6 | 24 | 1 s | 4 | Server & Clients |
| M6 | L | 24 | 1 s | 4 | Server & Clients |

**Stage 3: sweeps on the winner `W` = the rig picked by the Decision rule from M5/M6 (mandatory, 4 runs)**
| Run | Rig | N | Interval | Players | Mode |
|---|---|---|---|---|---|
| M7 | W | 24 | 0.5 s | 4 | Server & Clients |
| M8 | W | 24 | 2 s | 4 | Server & Clients |
| M9 | W | 24 | 1 s, **AI 20 Hz** | 4 | Server & Clients |
| M10 | W | 48 | 1 s | 4 | Server & Clients (run only if M3/M4 passed for W) |

**Optional**
| Run | Purpose |
|---|---|
| O1 | Run mode (F8), `TargetMode=bot`, W-24-1 s: pure server cost with no client rendering on the same machine |
| O2 | H15 at M5 settings (only if the owner wants R15 visuals and H6 passed) |
| O3 | Rig A at M5 settings (only if L failed on server cost) |
| O4 | W-24-1 s-1p with `ChurnPerSecond = 1` (spawn/despawn cost) |
| O5 | AI 5 Hz on W (only if 10 Hz was tight) |
| O6 | Repeat M5/M6 on the **other OS** (Linux/Vinegar vs Windows) to estimate Wine overhead |
| O7 | Winner on the C2 greybox map, once it exists |
| O8 | Winner on a **published private test place** (live server, see Risks / limitations) |
| O9 | Feel check of W with Studio Network Simulation adding latency (Alt+S per the docs) |
| F1–F4 | Fallback runs, only if nothing passes at 24 (Decision rule, step 5) |

Mandatory total ≈ 12 runs × ~4–5 min (setup + 30 s warm-up + 120 s measurement + note-taking) ≈ **1 hour**.

## Performance budget
The pass/fail thresholds T1–T8 (under Metrics below) **are** the proposed budget for the eventual `ZombieAIService`. At 10 Hz and 24 NPCs with a 1 s interval, the expected path load is about 24 `ComputeAsync` starts/s (N ÷ interval). At 48 NPCs and 0.5 s it is about 96/s. These are the expected numbers the bench should measure; a big difference means the scheduler is wrong.

---

## Run procedure (Studio, step by step)

### 0. Once per machine
1. Record machine info in the results sheet: OS, CPU, RAM, GPU, Studio version (Help/About), Vinegar version on Linux, Studio graphics quality setting, client window size.
2. **Owner decision (D-009): all mandatory runs on Windows.** Use the **same machine for all mandatory runs**. Multi-client under Vinegar is unverified (UQ-019). **First try one Server & Clients session with 2 clients on Linux.** If it fails or is unstable, do **all** mandatory runs on Windows (risk R1 fallback). Linux solo numbers then become optional run O6.
3. Close other heavy apps. Plug in the laptop, if it is one.

### 1. Build the place (Rojo)
From the repo root:
```
rojo build benchmarks/npc/npc-bench.project.json -o build/npc-bench.rbxl
```
`build/` and `*.rbxl` are already gitignored. The Rojo getting-started page documents `rojo build -o <file>.rbxl|.rbxlx` run from the project folder — https://rojo.space/docs/v7/getting-started/new-game/. The positional project-path argument is assumed from Rojo 7 usage; check with `rojo build --help`. If it is not accepted, `cd benchmarks/npc` and run `rojo build npc-bench.project.json -o ../../build/npc-bench.rbxl`.

Open `build/npc-bench.rbxl` in Studio (File > Open from File).

*Alternative while the developer iterates:* `rojo serve benchmarks/npc/npc-bench.project.json`, open any empty place in Studio, then use Rojo plugin > **Connect** (example port 34872 per the Rojo page). The plugin under Vinegar is an open Phase 0 item. For measurement runs prefer the built file, so there is no live-sync traffic during the run.

### 2. Configure the run
In Explorer select `ReplicatedStorage > NpcBenchShared > BenchConfig`. In Properties > Attributes, set `RunId`, `Rig`, `Count`, `RepathInterval`, `AiTickHz`, `TargetMode` for the row of the matrix.

### 3. Start the playtest
Per the current Testing modes page (https://create.roblox.com/docs/studio/testing-modes). Studio's newer UI shows these modes in a **dropdown next to the Play button**. Older layouts show them on the **Test** tab as Play / Play Here / Run and "Clients and Servers". Use whichever your Studio version shows.
| Run type | Studio mode | Shortcut (per docs) | Notes |
|---|---|---|---|
| 1 player | **Test** (older UI: "Play") | F5 | Avatar spawns at the SpawnLocation. Do **not** use "Test Here"/"Play Here": spawn position would vary between runs. |
| 0 players (O1) | **Run** | F8 | No avatar; set `TargetMode = bot` |
| 4 players | **Server & Clients** (older UI: "Clients and Servers"), clients = **4** | F7 (per docs) | Opens 1 server window + 4 client windows. End with **End Session** from any window (older UI: "Cleanup"). The docs say up to 8 clients can be simulated. |
| Stop | | **Shift+F5** | **Warning:** Shift+F5 is *Stop* in Studio, while the Debug Stats docs also list Shift+F5 as a client stats overlay. Do not press it during a Studio run. |

### 4. During the run (timeline)
| Time | What happens | Your action |
|---|---|---|
| 0–~5 s | Arena builds; NPCs spawn in batches | Nothing. Leave the client window focused but do not touch the controls: autopilot is on. |
| 0–30 s **warm-up** | Paths settle; the bench prints `WARMUP` and then `MEASURE START` in Output | Open the tools below now, so opening them doesn't land in the measurement window |
| 30–150 s **measurement** | The bench samples everything | At about t = 90 s take the MicroProfiler capture and the Dev Console readings (below) |
| 150 s | Bench prints `MEASURE END`, the clients send their reports, the server prints one `BENCH_RESULT,...` line | Copy the line into the sheet. For the feel check, toggle autopilot off (bench key) and run the loop by hand for ~30 s, watching NPCs. Then stop. |

### 5. Built-in tools to read (documented names; check your Studio version)
Sources: https://create.roblox.com/docs/performance-optimization/identify, https://create.roblox.com/docs/studio/developer-console, https://create.roblox.com/docs/studio/microprofiler
- **Developer Console: F9** (also `/console` in chat). The Identify-performance guide says it works in Studio testing sessions.
  - **Server Jobs** tab: the **Heartbeat** row, "Steps Per Sec" = server heartbeat. Write down a typical value and the lowest you see.
  - **Memory** tab: toggle **Server** and **Client**; record the total MB. The docs say to use the client, not Studio, for accurate memory readings, so treat Studio memory as relative (rig vs rig), not absolute.
  - **Server Stats** tab: average ping (near 0 locally; only meaningful in O8).
  - Do not use the **Network** tab: in the current console it shows web/HTTP calls, not replication bandwidth.
- **MicroProfiler: Ctrl+F6** per the MicroProfiler page. The Identify-performance page says **Ctrl+Alt+F6**; try Ctrl+F6 first. **Ctrl+P** pauses. Look for the custom `Bench.AITick` label and its width in ms. Check whether **RBX Worker** threads (pathfinding/physics) are busy. Frames over 16.67 ms are a problem per the docs. Use **Dump** to save a capture (it goes to the Roblox logs folder; do not commit it). In a 4-client run, press the shortcut in the **server** window. Whether that shows server frames in Studio is **unconfirmed**. If not, rely on the bench's own timings plus O8 (the live Dev Console has MicroProfiler > Server > "Begin server recording").
- **Performance Stats: Ctrl+Alt+F7**: toolbar with memory, CPU, GPU, network sent/received, ping. Read it in a **client** window for client network receive.
- **Debug Stats: Ctrl+Shift+F1 … F5** (graphics, physics, network, FPS overlays); **Shift+F3** = network debug stats. Studio's Window/View > Performance menu may toggle Stats. See the Shift+F5 warning above. Which key combos work inside a Studio playtest window is **unconfirmed**; whichever works, note the panel name in the sheet.

### 6. Metrics and results sheet
The bench measures most of it, so the owner mainly copies one line.

**Measured by the bench script (`BENCH_RESULT` line):**
| Metric | How | Notes |
|---|---|---|
| Server heartbeat Hz: avg, min-1s, 1 % low | `1/dt` from `RunService.Heartbeat` over the window | Cross-check with Dev Console Server Jobs |
| AI tick ms: avg, p95, max | `os.clock()` around each tick | Main-thread cost of our AI only |
| Path calls/s | started calls ÷ window | Should ≈ N ÷ interval |
| Path latency ms: avg, p95 | `os.clock()` around the yielding `ComputeAsync` | Latency, **not** CPU (worker threads) |
| Path queue max | longest FIFO length | Should stay bounded; growing = budget too small |
| NoPath count, error count | `Status == NoPath`; pcall failures | |
| No-path ticks % | ticks where an NPC had no path and steered straight | |
| Stuck events | NPC out of melee range and moved < 2 studs in 5 s | |
| Respawns | stuck-despawn + fell-below-world | Should be ~0 |
| Ownership violations | root `GetNetworkOwner() ~= nil` | Must be 0 |
| Server memory MB | `Stats:GetTotalMemoryUsageMb()` start vs end | Growth over the window hints at leaks |
| Physics step, heartbeat time | `Stats.PhysicsStepTime`, `Stats.HeartbeatTime` raw | The `...Ms` variants are deprecated; units of the new properties are not stated in the docs. Record raw. |
| Server send | `Stats.DataSendKbps`, `Stats.PhysicsSendKbps` | Units/meaning on the server **unconfirmed**; record raw, compare rigs |
| Per client (via `BenchClientReport`) | FPS avg/min/1 % low from `RenderStepped`; `DataReceiveKbps`, `PhysicsReceiveKbps`; client memory | Client FPS in 4-client runs is distorted (4 clients render on one machine); use M1/M2 for client FPS |

**Read by the owner:** Dev Console heartbeat (typical/lowest), MicroProfiler `Bench.AITick` width and worker-thread load (one capture), Performance Stats network received in one client window, and the **feel score**.

**Feel score (1–5, watched from a client window, never the server view):** 5 = smooth; 4 = rare hitches; 3 = visible jitter/stutter but readable; 2 = rubber-banding/teleporting; 1 = unplayable. Note separately: crowding at doorway D, NPCs stuck in the U-trap, NPCs cutting corners through walls.

**Results sheet (copy per run; filled copies go to `tests/reports/` via qa-engineer):**
```
Machine: OS ___ CPU ___ RAM ___ GPU ___ Studio ver ___ Vinegar ver ___ Date ___
| Run | Rig | N | Int | Hz | Pl | HB avg | HB min1s | HB 1%low | AI avg ms | AI p95 | AI max | Path/s | Path lat avg/p95 | Queue max | NoPath | Stuck | Respawn | Own viol | Srv mem MB (start→end) | PhysStep | Srv send (data/phys) | Cli FPS avg/min | Cli recv (data/phys) | DevCon HB typ/low | MicroProf AITick ms | Feel 1–5 | PASS/FAIL | Notes |
|-----|-----|---|-----|----|----|--------|----------|----------|-----------|--------|--------|--------|------------------|-----------|--------|-------|---------|----------|------------------------|----------|----------------------|-----------------|----------------------|-------------------|---------------------|----------|-----------|-------|
| M1  | H6  |24 | 1   | 10 | 1  |        |          |          |           |        |        |        |                  |           |        |       |         |          |                        |          |                      |                 |                      |                   |                     |          |           |       |
```

**Pass/fail thresholds: accepted by owner (D-009) as the decision criteria; the values themselves remain `[HYPOTHESIS]` tunables:**
| ID | Threshold (pass if…) | Rationale |
|---|---|---|
| T1 | Server heartbeat avg ≥ **55 Hz** and min-1s ≥ **45 Hz** | Roblox servers aim at ~60 Hz (Dev Console heartbeat); leave room for future weapons/damage/round services `[HYPOTHESIS]` |
| T2 | AI tick p95 ≤ **3 ms**, max ≤ **8 ms** at 10 Hz | A 60 Hz frame is 16.67 ms (MicroProfiler guidance); our AI should use under ~20 % of one frame, 6 times a second |
| T3 | Path queue max ≤ **N/2** and does not grow over the window; path latency p95 ≤ **interval / 2** | Paths must come back before the next one is due, or NPCs chase stale targets |
| T4 | NoPath ≤ **2 %** of calls; no-path ticks ≤ **5 %** | Arena is fully connected; failures mean agent params or the doorway are wrong |
| T5 | Stuck events ≤ **1 per 100 NPC-minutes**; respawns ≤ 1; ownership violations = **0** | Chase must be robust before it is cheap |
| T6 | Client FPS (M1/M2, solo) avg ≥ **55**, min ≥ **30** | Smooth play on the owner's machine; not a target for low-end devices |
| T7 | Client receive (data + physics) ≤ **50 KB/s** per client at 24 NPCs | Leave bandwidth for weapons/FX. The figure is a commonly quoted community guideline, not a Roblox-documented limit `[HYPOTHESIS]`. Units shown by Roblox must be checked (kbit vs KB). |
| T8 | Feel ≥ **4** at 1 player, ≥ **3** at 4 players | Rubber-banding is the main risk of server-owned NPCs (network-ownership docs warn of jitter) |
| — | Server memory | Record only; no threshold yet |

A run **passes** if T1–T5, T7 and T8 pass. T6 applies to solo runs only.

## Decision rule (results → D-005)
1. **Rig (Q2):** use M5/M6 (24 NPCs, 4 players).
   - Only one rig passes → that rig.
   - Both pass → **Humanoid R6**, *unless* rig L's AI tick p95 + physics step is ≥ 30 % lower **and** the owner wants the 48/specials headroom. Reason: the Humanoid is less code (MoveTo, steps, animations, D-002 reference rig).
   - Neither passes → fallbacks (step 5).
2. **Alive cap (Q1):** game default **24** (BO3 parity) if the chosen rig passes at 24 with 4 players. If M10 (48, 4 players) also passes, record "headroom ≥ 48" so specials/bosses can sit on top of 24 (BO3's 31-actor total). The cap stays a Config tunable either way.
3. **Recompute interval (Q3):** the **shortest** interval among M7 (0.5 s), M5/M6 (1 s), M8 (2 s) that passes everything with feel ≥ 4. If 2 s is the only passing interval, also adopt the "re-path early when the target moved > X studs" trigger as a follow-up design item.
4. **AI tick (Q4):** 20 Hz if M9 passes with T2 still met and the feel is visibly better. Otherwise 10 Hz.
5. **If neither rig passes at 24** (risk R2 fallbacks, in this order, one change at a time on the better rig):
   - F1 **Cheaper steering between recomputes:** steer straight at the target when a raycast shows a clear line of sight, and skip pathing then. Lengthen the interval.
   - F2 **Shared paths:** NPCs within a few studs of each other chasing the same target reuse one path.
   - F3 **Lower tick rate** (5 Hz) for NPCs far from all players (distance-based LOD).
   - F4 **Lower the cap:** bisect at 16 and 12 (4 players). Keep pacing with faster spawns: a `SPAWN_DELAY_SCALE` tunable on the BO3 spawn delay. Rough pacing equivalence delay × cap/24 is `[HYPOTHESIS]` and must be playtested.
   - Re-test rig A (O3) and, per D-003's note, consider an ECS-style AI tick or Parallel Luau (whether `ComputeAsync` can be called from parallel code is **UNKNOWN**; needs a docs check).
   - Record the resulting cap as a **deliberate divergence from BO3** in `decisions.md`.
6. The owner approves the D-005 outcome. The architect then updates `game-systems.md` (NPCService/ZombieAIService notes), this spec's status, and the corridor/window width note for content track C3.

## Alternatives considered (and why not)
| Alternative | Why not |
|---|---|
| Skip the benchmark; build with Humanoids and optimise later | R2 is rated High. The rig choice shapes NPCService, ZombieAIService, animation and map widths, and changing it later is costly. |
| Anchored CFrame rig (A) as the primary lightweight rig | Probably steppy replication at a 10 Hz tick without extra client interpolation code. Needs its own collision. Kept as optional O3. |
| Benchmark on the C2 greybox / first map | Doesn't exist yet, and a moving target makes runs non-comparable. The synthetic arena is fixed. Re-run there later as O7. |
| Per-NPC loops (`while task.wait()` per zombie) | Against D-003 (central tick); harder to budget and profile. |
| Community pathfinding wrapper modules | New dependency needing evaluation/install approval; hides the costs we want to measure. |
| Full factorial matrix (24+ runs) | Too long for a solo dev; staged matrix answers the same questions in ~12 runs. |
| Benchmark only on a published live server | Needs publishing each iteration; Studio is faster to iterate. Live run kept as O8 for validation. |

## Risks / limitations / trade-offs
- **Studio is not a live server.** Studio server and clients share the owner's desktop CPU. Live Roblox servers run on different hardware with many places per host, and real networks add latency and loss. Absolute numbers will differ (usually Studio is more pessimistic for 4-client runs and possibly more optimistic for server CPU) `[HYPOTHESIS]`. **Recommendation:** repeat the winning config once on a **published private test place** (O8) with 2–4 real clients (owner + alts/friends on separate devices), reading the live Dev Console Server Jobs heartbeat and a server MicroProfiler recording.
- **Vinegar/Wine overhead (Linux)** may lower Studio performance and break multi-client (UQ-019, risk R1). Compare like with like (same OS for all mandatory runs). O6 estimates the overhead.
- **Machine-specific.** Results are only comparable within one machine; always record the machine line.
- **4-client client FPS** is not representative (four renderers on one GPU). Client FPS comes from solo runs.
- **Path latency ≠ path CPU cost.** Worker-thread cost appears only in the MicroProfiler.
- **No animations** in mandatory runs. Animation playback adds client and maybe server cost; to be measured when NPCService is built.
- **Flat arena** favours rig L, which has no step handling. Maps with stairs would need extra work for L.
- **Unit placeholders** (melee 4 studs, speed 16) affect crowding but not the order of costs.

## Test plan outline (for qa-engineer)
1. **Pure modules under Lune** (D-007 harness): `BenchStats` (avg/p95/min/max/1 %-low on known arrays, empty input), `RepathScheduler` (stagger gives N ÷ interval starts per second ± 1; budget cap respected; queue FIFO; stale-result discard).
2. **Bench sanity in Studio:** measured path calls/s ≈ N ÷ interval; NPC count stays N for the whole window; ownership violations 0; arena identical between runs; config attributes actually applied (RunId echoed in the result line).
3. **No leaks:** server memory and Path object count flat across a 5-minute run; connections cleaned on despawn.
4. **Remote attack (`BenchClientReport`):** wrong types, NaN/inf, huge numbers, wrong RunId, repeated sends, sending before the window ends, oversized strings → all dropped with no error spam.
5. **Isolation:** `rojo build default.project.json` output unchanged; no bench file under `implementation/`; no `.rbxl` staged in git.
6. Review the filled results sheet against the Decision rule and confirm PASS/FAIL arithmetic.

## Hand-off
**luau-developer** (after owner approval of this spec), all under `benchmarks/npc/`:
- `npc-bench.project.json`, `README.md` (run steps → link to this spec)
- `src/shared/BenchConfig` (Configuration with attributes; defaults per "Run configuration")
- `src/shared/ArenaLayout.luau` (pure data), `src/shared/BenchStats.luau` (pure), `src/shared/RepathScheduler.luau` (pure)
- `src/server/Bench.server.luau` (entry: build arena → spawn → warm-up → measure → print `BENCH_RESULT`)
- `src/server/ArenaBuilder.luau`, `src/server/NpcFactory.luau` (H6, L, optional H15/A), `src/server/drivers/HumanoidDriver.luau`, `src/server/drivers/LiteDriver.luau` (optional `AnchoredDriver.luau`)
- `src/server/BenchAI.luau` (central tick), `src/server/PathWorker.luau` (throttled ComputeAsync), `src/server/BotTarget.luau`, `src/server/ClientReportReceiver.luau`
- `src/client/BenchClient.client.luau` (FPS sampling, autopilot + toggle key, report)
- `tests/BenchStats.spec.luau`, `tests/RepathScheduler.spec.luau` (Lune)
- Pass `stylua --check` and `selene` on `benchmarks/npc/src`.

**qa-engineer:** test plan above, the `BenchClientReport` validation table, and a review of the filled results sheet.

**Owner:** approve this spec, run the mandatory matrix, fill the sheet, and decide D-005 using the rule above.

## Open questions
- Does Server & Clients work under Vinegar (UQ-019)? Decides the run machine.
- Should the reference rig for D-002 be R6 or R15? H6 is used here as the cheaper Humanoid baseline; O2 covers R15.
- BO3 zombie movement speeds in units/s (not yet researched) → `BENCH_SPEED` placeholder. Request to `bo3-researcher` if the bench shows speed-sensitive results.
- Can `ComputeAsync` run from Parallel Luau (Actors)? Only relevant for fallback F-series.

## Roblox facts not confirmed this session (verify before relying on them)
- MicroProfiler shortcut: docs disagree (Ctrl+F6 on the MicroProfiler page vs Ctrl+Alt+F6 on the Identify-performance page).
- Whether Debug Stats key combos (Ctrl+Shift+F1–F5, Shift+F3) work inside a Studio playtest window; Shift+F5 conflicts with Stop.
- Whether pressing the MicroProfiler key in the Studio **server** window shows server frames.
- Developer Console "Server Jobs"/"Server Stats" tab names come from the Identify-performance page; the Developer Console page itself lists only Log, Memory, Network, Script Profiler.
- Units and server-side meaning of `Stats.DataSendKbps`/`PhysicsSendKbps`/`HeartbeatTime`/`PhysicsStepTime`.
- `Players:CreateHumanoidModelFromDescription`, the Humanoid `MoveTo` timeout behaviour, default `WalkSpeed` 16, the `LinearVelocity` plane-mode and `AlignOrientation` single-attachment property names: not re-read in the docs this session.
- Rojo 7.7.1: positional project path for `rojo build`, the `$attributes` key / CFrame syntax in project files.
- Whether Studio's older "Test" tab labels ("Clients and Servers", "Cleanup") still exist alongside the newer dropdown UI ("Server & Clients", "End Session").

## Sources
- Roblox Creator docs (accessed 2026-12-01): [MicroProfiler](https://create.roblox.com/docs/studio/microprofiler) · [Developer Console](https://create.roblox.com/docs/studio/developer-console) · [Testing modes](https://create.roblox.com/docs/studio/testing-modes) · [Identify performance issues](https://create.roblox.com/docs/performance-optimization/identify) · [Stats](https://create.roblox.com/docs/reference/engine/classes/Stats) · [Pathfinding guide](https://create.roblox.com/docs/characters/pathfinding) · [Path](https://create.roblox.com/docs/reference/engine/classes/Path) · [PathStatus](https://create.roblox.com/docs/reference/engine/enums/PathStatus) · [PathfindingService](https://create.roblox.com/docs/reference/engine/classes/PathfindingService) · [Network ownership](https://create.roblox.com/docs/physics/network-ownership) · [Mover constraints](https://create.roblox.com/docs/physics/mover-constraints) · [WorldRoot](https://create.roblox.com/docs/reference/engine/classes/WorldRoot)
- Rojo (accessed 2026-12-01): [New game guide](https://rojo.space/docs/v7/getting-started/new-game/)
- Project research: `research/zombies/spawning-and-zones.md`, `research/ai/zombie-ai.md` (S01 `[DECOMP]`, STRONGLY SUPPORTED)
