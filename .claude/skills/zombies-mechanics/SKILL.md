---
name: zombies-mechanics
description: Quick-reference index of BO3 Zombies core mechanic values (rounds, zombie count, spawn delay, health, speed, targeting, melee, points, barricades, last stand) with origin and confidence, pointing to the evidence docs. Use whenever a BO3 value is needed in a design, implementation, test or review.
---

# Zombies Mechanics (knowledge index)

## Description
A single lookup table of the *current best* values for core BO3 mechanics. It only summarises; evidence lives in `research/`. It must be updated whenever a research doc changes a value or confidence level — never independently of the docs.

## When to activate
- A spec, Config value, test or review needs a BO3 number or rule.
- Checking whether a value is safe to rely on (confidence) or must be a flagged tunable.

## Step-by-step workflow
1. Find the mechanic in the table below.
2. Open the linked doc for evidence, caveats and override hooks.
3. For formulas, use the matching function in `tests/reference-model/bo3_formulas.py` as the oracle.
4. If the value is UNKNOWN or HYPOTHESIS, use a named tunable in Config and flag it in the spec.
5. If you learn something new, do **not** edit this table directly — update the research doc first (via `bo3-researcher`), then mirror it here.

## Relevant references
All `[DECOMP]` = ate47/bo3-source @ fe040b1 (registry S01). Policy: decompiled code + independent agreement = STRONGLY SUPPORTED; nothing is VERIFIED yet. Values are **defaults**; maps can override.

| Mechanic | Rule (paraphrased) | Confidence | Evidence doc |
|---|---|---|---|
| Zombie health | 150 at R1 (R2 250, R3 350, R9 950, R10 1045); +100/round through R9; same for any player count; from R10 `h += int(h × 0.1)` per round; overflow guard keeps previous value | STRONGLY SUPPORTED (R11+ exact values disputed, UQ-001) | research/zombies/zombie-health.md |
| Zombies per round | 24 + per-player term (6 × multiplier; solo 0.5×, else (players−1)×); multiplier = max(1, R/5), × (R × 0.15) from R10; R1–R5 scaled ×0.25/0.3/0.5/0.7/0.9 | STRONGLY SUPPORTED | research/zombies/round-management.md |
| Alive at once | 24 AI (`zombie_ai_limit`), 31 actors total | STRONGLY SUPPORTED (default) | research/zombies/spawning-and-zones.md |
| Spawn delay | 2.0 / 1.5 / 0.89 / 0.67 s for 1–4 players, ×0.95 per round after R1, min 0.1 s, rounds > 60 treated as 60 | STRONGLY SUPPORTED | research/zombies/spawning-and-zones.md |
| Between rounds | 10 s (`zombie_between_round_time`) | STRONGLY SUPPORTED | research/zombies/round-management.md |
| Round end | budget spent AND no live round enemies (polled every 1 s) | STRONGLY SUPPORTED | research/zombies/round-management.md |
| Move speed | R1 roll [1,36) → all walk. Later: base S = (round just completed) × 4; each zombie rolls [S, S+35): ≤35 walk, ≤70 run, else sprint (R10 all run, first sprinters R11, all sprint R19+) | STRONGLY SUPPORTED | research/ai/zombie-ai.md |
| Last-zombie sprint | R4–R9 only: once ≤4 zombies remain to spawn, whenever exactly ONE round enemy is alive that zombie is set to sprint (checked every 0.5 s) — not the whole horde (UQ-027 resolved 2026-12-04) | STRONGLY SUPPORTED | research/ai/zombie-ai.md |
| Repath | goal = target's last valid position; refreshed every random 0.5–1.0 s, or at once when within 240 units of target / 72 units of path goal; unreachable target → ignore list → next player → breadcrumbs | STRONGLY SUPPORTED (zigzag default UQ-035) | research/ai/zombie-ai.md |
| Valid targets | downed (last stand), dead and spectating players are never targeted | STRONGLY SUPPORTED | research/ai/zombie-ai.md |
| Stuck failsafe | every 30 s (+10 s crawlers; skip if board torn < 8 s ago): below world or moved < 24 units → killed and re-queued (0.1 s respawn delay); anti-hug: touching target 5 s while moved < 60 units → target downed unless health perk | STRONGLY SUPPORTED | research/ai/zombie-ai.md, research/zombies/spawning-and-zones.md |
| Spawn location | uniform random among active zone locations (UQ-007 resolved) | STRONGLY SUPPORTED | research/zombies/spawning-and-zones.md |
| Round-start beat | 2.5 s after the round number changes before spawning (8.25 s before round 1); total gap last kill → next spawn ≈ 12.5–13.5 s | STRONGLY SUPPORTED | research/zombies/round-management.md |
| Game-over wait | 15 s (`zombie_intermission_time`, UQ-005 resolved) | STRONGLY SUPPORTED | research/zombies/round-management.md |
| Solo self-revive | 10 s with the revive perk; zombies retreat to 480–960 units away meanwhile | STRONGLY SUPPORTED (UQ-029) | research/ai/zombie-ai.md |
| Dog rounds (map opt-in) | first at start + 4..6 rounds, then every 4–5; budget players×6 (×8 from 3rd); ≤2 alive per standing player; base health 400/900/1300/1600 (×4 dvar, UQ-034); last dog drops max ammo | STRONGLY SUPPORTED (health HYPOTHESIS) | research/zombies/dog-rounds.md |
| Crawlers | explosive/projectile hit nearest a leg joint removes the leg (25 % both); keeps attacking from low stance | STRONGLY SUPPORTED (health change / bullet gibs UQ-037) | research/ai/zombie-ai.md |
| Targeting | closest valid player, straight-line distance; point-of-interest overrides; map hooks can replace | STRONGLY SUPPORTED (retail path UQ-010) | research/ai/zombie-ai.md |
| Melee check | enemy within 64 units and within ±60° of facing | STRONGLY SUPPORTED | research/ai/zombie-ai.md |
| Points | hit 10; kill 50 + head 50 / neck 20 / torso 10 / melee 80 / burn 10; rounded up to next 10 (truncate, then ceiling) **before** × point scalar; ADS bullet hit = 10 (UQ-023); penalties rounded up | STRONGLY SUPPORTED | research/economy/points-economy.md |
| Barricade repair | hold Use; 1 board per 1 s; reward = board cost (default 10) × point scalar, paid while the round total (incl. this board, un-multiplied) < min(50 × R, 500); total reset each round | STRONGLY SUPPORTED (Speed Cola effect disputed, UQ-022) | research/zombies/barricades.md |
| Barricade tearing | random intact board per zombie, one zombie per attack spot; reach-through 109.8 units, 50 %; enter when all boards open; boards per window (6?) and tear time UNKNOWN | STRONGLY SUPPORTED (logic); UNKNOWN (UQ-020, UQ-021) | research/zombies/barricades.md |
| Start points | 500 per player (players 1–4) | STRONGLY SUPPORTED | research/economy/points-economy.md |
| Penalties | downed −5%; when a player bleeds out, each other player −10% | STRONGLY SUPPORTED | research/economy/points-economy.md |
| Revive time | 3 s; halved with the quick-revive perk | STRONGLY SUPPORTED | research/multiplayer/last-stand.md |
| Bleed-out time | engine dvar `player_lastStandBleedoutTime` | UNKNOWN (UQ-015) | research/multiplayer/last-stand.md |
| Player health regen | full refill after 2.4 s without damage; at <= 20 % health wait 5 s, then +10 % of max per 0.05 s; 0.3-0.5 s invulnerability after a large hit (UQ-016 resolved 2026-12-05) | STRONGLY SUPPORTED | research/multiplayer/last-stand.md |
| Downed pistol | best owned pistol (else map last-stand pistol) with max ammo while downed | STRONGLY SUPPORTED | research/multiplayer/last-stand.md |
| Lethal grenade refill | each round, players not downed set to 2 (under 25 % of max), 3 (under 50 %), else 4 | STRONGLY SUPPORTED | research/gap-analysis-2026-12-05.md §3.15 |
| Weapon damage / headshot multipliers | not in the zombies scripts read; HYPOTHESIS: weapon asset data | UNKNOWN (UQ-009) | research/weapons/README.md |
| Zombie melee damage / cadence | range 64 units, ±60° facing; damage applied by engine `melee()` on animation notetrack from the melee weapon asset; amount and cadence unknown; player base health 100 | UNKNOWN amount (UQ-011/UQ-017); range STRONGLY SUPPORTED | research/ai/zombie-ai.md |

## Technical guidelines
- Quote values as: `value — [ORIGIN] CONFIDENCE — <doc>`.
- Match BO3 integer behaviour exactly where the reference model does (`int()` truncation at each step).
- Distances are BO3 units; do not convert until the unit decision (UQ-006 / D-002) is made.
- Do not use WaW/BO1/BO2/BO4 numbers; do not use wiki "hard-coded" early-round tables — BO3 derives them from the formula.
- Treat every value as a default that a map could override; our game may also deliberately diverge — record such choices in `project-management/decisions.md`.

## Expected deliverables
Correctly cited values in specs, Config comments, tests and reviews; a request to `bo3-researcher` whenever a needed value is missing or weak.
