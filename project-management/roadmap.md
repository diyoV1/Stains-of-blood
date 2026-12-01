# Roadmap — Stains of Blood

> Task 5 deliverable · 2026-12-01 · Living document. Each phase ends with an owner review.

Every major system follows: research → documentation → technical analysis → Roblox architecture → **owner approval** → implementation → testing → documentation update.

## Phase 0 — Environment (owner) · *in progress*
- [ ] Vinegar + Roblox Studio on Linux; confirm Studio playtest incl. *Clients and Servers* works (risk R1)
- [x] Rokit → `rokit install` (Rojo 7.7.1, StyLua 2.6.0, Selene 0.33.0, Lune 0.11.2) — done 2026-12-01, versions match `rokit.toml`
- [ ] `rojo plugin install` — confirm plugin appears in Studio under Vinegar
- [ ] Claude Code installed; repo pushed to GitHub (`stains-of-blood`)
- [ ] Decide: install BO3 Mod Tools on Windows for `share/raw` cross-check? (unlocks VERIFIED)

## Phase 1 — Research (core) · *first pass done*
- [x] Source survey + registry
- [x] Rounds, spawning/zones, AI, health, points (STRONGLY SUPPORTED)
- [ ] Cross-check against Mod Tools `share/raw` (→ VERIFIED) — needs owner
- [ ] Weapons data (UQ-009), last stand/bleed-out (UQ-015), barricades (UQ-012)
- [ ] Doors, power, perks, box, powerups & drop cycle, special enemies — *later, before Phase 5*

## Phase 2 — Reverse engineering · *only if needed*
Triggered only by questions Mod Tools/scripts can't answer (UQ-009/011/015 candidates). Legal scope per `reverse-engineering/README.md`.

## Phase 3 — Architecture
- [ ] Owner approves `architecture/game-systems.md`, `networking.md`, `roblox-mapping.md`
- [ ] Unit conversion decision (UQ-006)
- [ ] **NPC benchmark spike** (risk R2) — design PROPOSED in `architecture/npc-benchmark.md`: 24/48 zombies with pathfinding on a test server; Humanoid vs lightweight rig. Output: alive cap and NPC approach.
- [ ] Rojo project layout + `default.project.json`; lint/format/test pipeline

## Phase 4 — Initial prototype (solo, one small map)
Dependency order — each step tested before the next:
1. `RoundFormulas` + `Config` (unit-tested vs reference model)
2. `NPCService` (spawn/despawn/pool, server health)
3. `ZoneService` (1–2 zones) + `SpawnService` (cap, delay, failsafe)
4. `ZombieAIService` (chase + melee; no barricades yet)
5. `RoundService` (full loop, break timer)
6. `WeaponService` + `DamageService` (one hitscan weapon, server-validated)
7. `EconomyService` (hit/kill/headshot points) + one wall-buy
8. `PlayerStateService` (health, down, game over) + HUD
**Exit criteria:** survive rounds 1–10 solo in Studio; formulas match reference model; QA report PASS.

## Phase 5 — Gameplay systems
Barricades (repair rewards + cap) → doors & debris (zone flags) → power switch → perks (original names) → random-weapon box → upgrade machine → powerups/drops → more weapons, recoil, animations.

## Phase 6 — Multiplayer
Downed/revive/bleed-out, spectate & end-of-round respawn, point penalties, 2–4 player scaling, join/leave mid-game, exploit test pass, lag/hit-validation tuning, performance at 4 players with max zombies.

## Phase 7 — Advanced Zombies mechanics
Special enemies (dog-style rounds), boss enemy, wonder weapon, map quest / Easter egg framework, more maps.

## Content track (parallel) · owner: `level-designer`
Runs alongside the phases above. Original maps only — no layouts, landmarks, names, art or audio from Treyarch maps. Skills: `level-design`, `content-pipeline`.
- **C1 — Map-design research & conventions** (with Phase 1/3): `research/level-design/` principles doc; marker tag/attribute convention agreed with `roblox-architect`; `content/asset-registry.md` started.
- **C2 — Test arena greybox** (before Phase 4 step 3; the Phase 3 benchmark has its own arena, see `architecture/npc-benchmark.md`): 1–2 zones, spawns, one barricade slot, player spawn; Rojo text files under `maps/`; builds with `rojo build`.
- **C3 — First real map: paper plan → greybox** (for Phase 5): zone graph, doors/debris, barricades, power, interactable slots (original names); owner review of paper plan before greybox.
- **C4 — Route & spawn checks** (with Phase 5/6): `qa-engineer` verifies every spawn reaches every opened zone, loops work, no stuck/out-of-bounds spots, at 1 and 4 players.
- **C5 — Lighting pass + asset list complete** (end of Phase 6): readability-first lighting; every asset registered with origin + licence; content audit.
- **C6 — Art pass & more maps** (Phase 7): final art only after greybox approval; new maps repeat C3–C5.

## Dependencies (critical path)
```
Phase 0 ─► Phase 3 (benchmark needs Studio) ─► Phase 4 ─► Phase 5 ─► Phase 6 ─► Phase 7
Phase 1 core ─► Phase 3 design
Weapons research (UQ-009) ─► Phase 4 step 6 (can start with placeholder tunables)
Zones ─► doors/power/box placement
PlayerState ─► revive/multiplayer
C1 marker convention ─► C2 test arena ─► Phase 4 step 3 (benchmark uses its own synthetic arena; re-run on C2 optional)
C3 first map greybox ─► Phase 5 doors/power/box placement ─► C4 route checks
D-005 (NPC size) ─► final corridor/window widths in C3
```

## Technical risks
| ID | Risk | Impact | Mitigation |
|---|---|---|---|
| R1 | Studio on Linux (Vinegar/Wine) breaks or multi-client test unstable | High | Keep Windows machine as fallback for Studio; code is OS-agnostic via Rojo |
| R2 | Roblox can't run 24 pathfinding zombies + 4 players smoothly | High | Benchmark spike in Phase 3; central AI tick; path throttling; lightweight rigs; lower cap + faster spawns |
| R3 | Exploiters faking hits/points/purchases | High | Server authority, validation tables, QA exploit tests every phase |
| R4 | IP/trademark takedown on Roblox | High | Original names/art only; no extracted assets; rule in CLAUDE.md |
| R5 | Research values wrong (decompiled ≠ retail, map overrides) | Medium | Confidence labels; Mod Tools cross-check; all values tunable in Config |
| R6 | Hit registration feels bad under latency | Medium | Client-side prediction for effects, server validation with tolerance; measure before adding lag compensation |
| R7 | Scope creep (doing everything at once) | Medium | One major system at a time; phase exit criteria |
| R8 | Late-round numbers (huge health/counts) don't fit Roblox session lengths | Low | Formula exact, but caps configurable |
