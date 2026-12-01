# NPC benchmark results (D-009 → D-005)

Machine: owner's Windows PC (details not recorded) · Studio playtest · 2026-12-01

## M1 — Humanoid R6, 24 NPCs, repath 1.0 s, 10 Hz, 1 player
Raw line:
```
BENCH_RESULT,run=M1,rig=H6,src=description,n=24,int=1.00,hz=10,mode=players,pl=1,warm=30,meas=120,churn=0.00,alive=24,hbAvg=59.99,hbMin1s=58.92,hbLow1=51.10,aiAvgMs=0.382,aiP95Ms=0.561,aiMaxMs=1.047,aiTicks=1200,pathPerSec=35.37,pathExpected=24.00,pathLatAvgMs=53.60,pathLatP95Ms=66.02,queueMax=10,queueMaxH1=9,queueMaxH2=10,queueEnd=0,startsPerTick=5,pathCalls=4244,pathDone=4240,noPath=0,noPathPct=0.00,errors=0,stale=0,blocked=0,noPathTickPct=0.00,stuck=0,stuckPer100NpcMin=0.00,respawn=0,respawnStuck=0,respawnFell=0,churns=0,ownViol=0,ownChecks=552,memStartMb=2369.9,memEndMb=2426.7,physStep=0.00103,hbTime=0.00009,srvDataSendKbps=8.61,srvPhysSendKbps=0.00,clients=1,cli1=35.8/14.8/14.5/0.00/0.00/2426.9,pathScheduled=1492,pathForced=2752,pathBlocked=0,pathSchedPerSec=12.43,exhaustedTicks=3166,exhaustedTickPct=11.02,noPathTicks=0,npcTicks=28722,queueAfterMax=5,hkAvgMs=0.002,hkP95Ms=0.003,hkMaxMs=0.058,tickErr=0,tickErrMeas=0,dropped=0
```

| Threshold | Value | Result |
|---|---|---|
| T1 heartbeat avg/min-1s | 59.99 / 58.92 | PASS |
| T2 AI tick p95/max | 0.561 / 1.047 ms | PASS |
| T3 queue max ≤ 12, not growing; latency p95 ≤ 500 ms | 10 (H1 9, H2 10, end 0); 66 ms | PASS |
| T4 NoPath / no-path ticks | 0 % / 0 % | PASS |
| T5 stuck / respawn / ownViol | 0 / 0 / 0 | PASS |
| T6 client FPS avg/min (solo) | 35.8 / 14.8 | **FAIL** — cause unknown (PC/Studio vs NPC rendering); baseline run with Count=1 not yet done |
| T7 client receive | 0.00 (not measurable solo in Studio) | n/a — needs 4-client run |
| T8 feel | not scored | — |

Observations
- Forced repaths dominate: `pathForced`=2752 vs `pathScheduled`=1492; `exhaustedTickPct`=11 %. Paths run out while chasing a moving player, and forced starts push the schedule back (`pathSchedPerSec` 12.4 vs expected 24). Cheap here, but confounds the repath-interval comparison (Stage 3). Needs architect review before Stage 3.
- Memory values are Studio-process totals; relative only.

## Not yet run
M2 (lite rig), baseline Count=1, all 4-player runs, Stage 3. D-005 recorded PROVISIONAL on M1 alone (owner, 2026-12-01).
