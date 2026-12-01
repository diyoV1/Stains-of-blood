# Initial Research Report — BO3 Zombies core systems

> Task 4 deliverable · 2026-12-01 · Project: Stains of Blood
> Scope: round management · spawning & zones · zombie AI · zombie health · points & economy

## How this research was done
1. Surveyed the BO3 modding ecosystem (registry: `sources/source-registry.md`).
2. The most useful primary source turned out to be **ate47/bo3-source**, a public decompiled dump of BO3's stock GSC scripts `[DECOMP]`. We made a shallow clone outside the repo (not committed) and read the zombies core files directly.
3. Cross-checked formulas against **independent community data** (Zombacus tables, published health charts) with a runnable reference model: `tests/reference-model/bo3_formulas.py`.
4. Applied the project policy: decompiled code + independent agreement = **STRONGLY SUPPORTED**. Nothing is marked VERIFIED yet; that needs the official Mod Tools `share/raw/scripts` copy or in-game observation.

**Important distinction:** everything below describes *default* behaviour of the shared zombies scripts. Each official map can override many pieces through hooks (`level.*_func`). Community wikis are cited only for cross-checks, never as Treyarch's implementation.

## Summary table

| Subject | Key findings | Confidence | Biggest unknowns | Roblox equivalent |
|---|---|---|---|---|
| **1. Round management** (`zombies/round-management.md`) | Round = zombie budget. Budget: 24 + player term (6 × multiplier; solo 0.5×), multiplier = max(1, R/5), ×R×0.15 from R10; R1–5 scaled 25/30/50/70/90%. Round ends when budget is 0 and none alive. 10 s break. Spawn delay recomputed each round. | STRONGLY SUPPORTED | Map overrides; float edge cases (UQ-002) | Server `RoundService` state machine + pure `RoundFormulas` module |
| **2. Spawning & zones** (`zombies/spawning-and-zones.md`) | ≤24 alive at once. Spawn delay 2/1.5/0.89/0.67 s (1–4p), ×0.95 per round, min 0.1. Zones: enabled by flags (doors), active = occupied + adjacent; recomputed every 1 s; only active-zone spawn points used. Failsafe respawns stuck zombies. | STRONGLY SUPPORTED | Spawn point selection inside a zone (UQ-007); special enemies (UQ-008) | `ZoneService` with tagged zone parts + adjacency graph; `SpawnService` loop |
| **3. Zombie AI** (`ai/zombie-ai.md`) | Behaviour tree + animation state machine + navmesh (engine). Target = closest valid player (straight line), points-of-interest override. Speed roll from `round × 4`: walk/run/sprint thresholds 35/70. Melee when ≤64 units and ±60°. Barricade tear/attack-through behaviours. | STRONGLY SUPPORTED (logic); UNKNOWN (timings) | Melee damage & cooldown (UQ-011); board timings (UQ-012); code vs script targeting (UQ-010) | Central `ZombieAIService` at fixed tick, per-zombie state machine, `PathfindingService` with throttled recompute |
| **4. Zombie health** (`zombies/zombie-health.md`) | 150, +100/round to R9 (950); from R10 `h += int(h × 0.1)`; overflow keeps previous value. | STRONGLY SUPPORTED | Community tables are slightly higher from R11 (UQ-001); headshot/weapon multipliers live in asset data (UQ-009) | `RoundFormulas.zombieHealth`; server-side health per NPC; `DamageService` with config multipliers |
| **5. Points & economy** (`economy/points-economy.md`) | Start 500. Hit 10. Kill 50 + head 50 / neck 20 / torso 10 / melee 80. ×scalar, rounded up to 10. Barricade reward capped at min(50R, 500)/round. Down −5%; bleed-out costs teammates 10%. Points individual. | STRONGLY SUPPORTED | Board cost (UQ-012); rounding helper (UQ-013); prices (map data) | Server `EconomyService` (`award`, `trySpend`), replicated via attributes |

## Contradictions found (documented, not resolved)
- **UQ-001** Health from R11: our truncating model (from code) is a few points below published community charts (R20: 2701 vs 2710; R100: 5 525 295 vs 5 552 108). Charts are BO1-era and appear to round instead of truncate.
- **UQ-002** Zombie count: community closed form `24 + 0.18·r²·k` is 1 lower at exact-integer rounds (e.g. R30 solo 104 vs 105) because of floating-point error in the simplified form; the script's form gives 105 in both 32- and 64-bit floats.
- **UQ-003** "Health resets near round 200" (wiki) vs BO3 code which keeps the previous value on overflow.
- **Rejected source:** a claim of a 70-zombie cap from R30 (S24) is contradicted by code and two independent calculators.

## Bonus findings (outside the five subjects)
Revive takes 3 s (halved with the quick-revive perk); bleed-out time comes from an engine dvar whose value we don't know yet; player base health 100. See `multiplayer/last-stand.md`.

## What would raise confidence fastest
1. Owner checks `Call of Duty Black Ops III/share/raw/scripts/zm/_zm.gsc` (+ `_zm_score.gsc`, `shared/ai/zombie_utility.gsc`) on the Windows machine to see if the same functions/values exist → upgrade most findings to VERIFIED. (Requires Mod Tools installed; owner decision.)
2. Simple in-game observations for UQ-001 (count hits on a known-damage weapon at R11+), UQ-015 (time a bleed-out).

## Recommended next research (Phase 1 continuation)
Weapons data (UQ-009), barricades/doors/power, perks, mystery box, powerups/drop cycle, special enemies.
