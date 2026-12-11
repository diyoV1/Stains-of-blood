# Progress log

## 2026-12-11: D-140
- Cutscenes have sound: background per set, footsteps, body falls, growls, phone, alarms, and every line is spoken by a
  Roblox text-to-speech voice (radio and demon voices filtered). Checked in Studio: voices load and play.
- Satan's Blood skin (finish chapter 4). Zombies get wounds: torn mouth, open rib cage, dead eye, bare bone, claw marks,
  spikes, blood grime. Checked in Studio (screenshot).
- Story: progress saves at every checkpoint for each player (profile Save1..4); menu shows CONTINUE / START OVER / INVITE;
  dead teammates come back at a checkpoint; late friends get Blood. Checked: resumes at the saved step and round.
- 32 achievements with XP, a card when earned and an ACHIEVEMENTS page (checked). Spectate: 4 views + teammate card
  (unit-tested; not yet seen with 2 players).

## 2026-12-10 and 12-11: D-129 to D-139
- Everything in the 2026-12-10 audit that needed no owner input is built (see `decisions.md` D-129 to D-139).
- D-139: chapters unlock in order; final Chapter 4 "The Last One" on Hollowmere (`TurnedConfig`, `TurnedService`,
  `TurnedController`, `StoryConfig.CHAPTER_4`, 9 cutscenes). 654 unit tests pass.
- Seen in Studio (solo, skipping between steps): locks, quiet steps, both monster fights, claws, powers, the last choice.
- **Not checked**: Chapter 4 played start to finish without skipping, in co-op, on a phone or with a controller.

## 2026-12-06 (later) — Big-feature list, tracker phone (D-104), camo mastery (D-105)
- Owner's big-feature list saved at the top of `next-10-steps.md` (phone, main quest + ending, escape, lore, ping wheel,
  friends + spectate, map bosses, camos). Owner wants to be asked before each next one.
- **Tracker phone** (D-104): M / hold Y / touch "Phone"; radar to the map quest items, altar, blood rite point; battery.
- **Camo mastery** (D-105): 54 base camos per gun from 6 challenge tracks, then Silver → Gold → Ultra (galaxy) → Devil
  (red orbiting atoms with trails); CAMOS menu to pick one.
- **3D camo preview** (D-106) in the CAMOS menu: drag / wheel / right stick, faked atoms + stars in the viewport.
- **STORY mode Chapter 1 "The Hollow Bell"** (D-107) on Hollowmere: the Sexton texts the phone through 10 steps, new
  bell-defence and blood-sigil steps, the Blood Abbot finale, epilogue + 5000 XP.
- Checks: Lune 548/549 (the 1 = `DEBUG_MOVEMENT_HUD`, owner's choice), StyLua clean, Selene 0/0, all-maps build OK.
- **Not checked in Studio**: the Roblox Studio MCP timed out this session. Owner test list: press M in a zombie game
  (phone up, gun down, arrow to the glowing quest items, then to the altar), hold Y on a controller, battery empty
  notice; open CAMOS in the menu; give yourself camo progress to see Silver / Gold / Ultra / Devil on a gun.

## 2026-12-06 — Catch-up entry (12-05 and 12-06 were not logged); health check
- **Built since 12-04** (details in `decisions.md`): zombie posture, looks, blood and UI pass (D-060, D-061); Hexball machine,
  loadout, mode select (D-062); map **Hollowmere** (D-063); flashlight, loot, inventory, kevlar (D-064); **map select**, all
  maps in one place (D-065); keybinds, knife, hotbar (D-066, D-067); BO3 gap steps: health regen, perks, box move chance,
  Hound Night, Wailing Doll, Shock Gate trap, Coffin Lid shield, Forge rites, Wrath meter, co-op scoreboard, saved stats +
  leaderboard + badges, onboarding hints, crawlers, knife lunge, grenade cooking, phone + gamepad pass (D-068..D-084);
  stuck-zombie fix on all maps (D-085); aim assist (D-086); 3 perks (D-087); repair animation, shots through windows
  (D-088); perk orbs (D-089); **PvP deathmatch + The Pit** (D-090); Grave Charge mines (D-091); **blood rite final
  boss** (D-092); Foreman mini-boss (D-093); difficulty modes (D-094); Spitter (D-095); wonder weapon quest per map
  (D-096); Watching Skulls secret (D-097); XP and ranks (D-098); daily challenges (D-099); camos (D-100); end-of-game
  scoreboard (D-101); PvP hit fixes (D-102); **Gun Game + Versus menu** (D-103).
- **Owner confusion fixed:** map select and PvP only exist in `builds/all-maps.rbxlx`; the owner had the single-map
  test-arena build open. CLAUDE.md status line updated with the build commands.
- **Health check (next-steps #9):** Lune 532/533 pass (the 1 failure is `DEBUG_MOVEMENT_HUD = true`, owner's choice);
  StyLua clean; Selene 0 errors / 0 warnings; reference model exit 0; `validate_map` passes Zone-7, Hollowmere, Test
  Arena. **Fixed:** `maps/tools/route_check.py` crashed on every map since D-085 (attachments now saved as `CFrame`);
  now reads both, all 3 zombie maps 0 hard failures. The Pit fails `validate_map` (no PlayerSpawn 3/4) — not a game bug:
  PvP spawns from `DMSpawns` and the zombie marker services do not start in Deathmatch; the validator is zombie-only.
- **Exploit pass, code only (next-steps #17):** MineService plant (no args; count, life, cooldown, wall + ground raycast
  server-side; oldest mine removed over the cap), MapSelect.Choose (type/length/rate, unknown map ignored, difficulty and
  rules whitelisted, first pick wins), PvP hit path (server raycast; dead shooter rejected by WeaponService; self-hit
  excluded; spawn shield), Gun Game (server gives each tier's gun; switch only to owned slots), Daily/XP/Camo (no
  remotes). **No holes found.** Not done: live remote spam test in Studio (needs the MCP / a 2-client session).
- **Still true:** no human full run, no sounds, not published, performance not re-measured since the 12-01 benchmark.


## 2026-12-04 — Game-design-researcher agent; Warzone-style weapon switch (D-051)
- New subagent `.claude/agents/game-design-researcher.md`: researches design fundamentals, writes `research/game-design/`, `project-management/game-audit.md` (scored) and `design-backlog.md` (impact vs effort). CLAUDE.md agent table updated.
- Weapon switch feel (D-051, owner request): faster drop (7 Hz), swap at 50 %, the new gun rises from the other side with a counter-roll, a small overshoot "landing" and a catch kick. Tests: 2 new WeaponSwitch specs pass (404/405; the 1 failure is the owner's `DEBUG_MOVEMENT_HUD = true`). Not yet felt in Studio.

## 2026-12-02 — First gun built (D-015, W-0..W-4)
- Test Rifle (placeholder stats, UQ-009), built from Parts in code (D-016). Server: `WeaponService` (11-step shot validation, server raycast), `DamageService` (`ZombieDamaged` event), `ThirdPersonGun`. Client: `Weapon/` (viewmodel, recoil adapter, effects), `CameraFeelController.setZoom`. Pure `WeaponConfig`/`WeaponMath`/`WeaponAnim` with tests (TTK table vs RoundFormulas).
- Checks: 270/271 unit tests (the 1 failure is the owner's local `DEBUG_MOVEMENT_HUD = true`), StyLua, Selene, both Rojo builds. Not run in Studio; owner W-0 checks pending (camera recoil, arm pose, ADS zoom/sensitivity, viewmodel alignment, ray collision group). QA (W-5) after owner pass.

## 2026-12-01 — First full playtest feedback; fall fix; game-feel skill
- Owner Studio test: map ok, rig = description, round 1 started; **player fell out of the map** each life. Cause: no SpawnLocation → character loads at origin outside the floor, and server PivotTo doesn't stick on client-owned characters. Fix: invisible SpawnLocation in the Boiling House; MovementGuard teleport check ignores downward free-fall. (commit ee3b009)
- Owner wants: massive map upgrade with a dark gothic ("Dark Souls"-like mood, original) theme, more animation, a realistic gun — planning next.
- New skill `.claude/skills/game-feel/` (not preloaded): research workflow, principles → tunable features, playtest checklist, ethics rule (no manipulation, pay-to-win or gambling). Validated.

## 2026-12-01 — Movement (D-014), HUD, zombie animations + ragdoll
- Movement: shared `MovementConfig`/`MovementMath`/`MovementStateMachine`, client `Movement/` (controller, camera feel, `CharacterAdapter`), server `MovementGuard`; first-person camera; starts after menu closes (`MenuOpen` attribute). Deviations from spec to review: linear accel; guard bucket uses tight bound (lag slack only for teleport check); slide cooldown from slide start; stamina-chain math (§8) needs re-check; sprint flapping at 0 stamina; crouch camera-only.
- HUD (approved layout): minimap from map markers, burning round number, crosshair/hit marker, +points popups, health bar + Blood, gun/ammo panel (shows "—" until WeaponService), damage vignette. Hooks `showHitMarker`/`showPoints` for the weapon step.
- Zombies: Roblox stock R6 idle/walk/run/attack animations (IDs recalled, UNVERIFIED), ragdoll deaths (ragdolled models destroyed, not pooled), corpse collision group.
- Checks re-run: 221/221 unit tests, StyLua, Selene, both Rojo builds. Nothing run in Studio yet; owner test pending.

## 2026-12-01 — Movement design approved (D-014); UQ-026 closed
- `architecture/movement.md` APPROVED: walk 16 / sprint 24 (4 s stamina) / crouch 8 / slide 32→12 (cap 40), jump 5 studs, mantle 2–4.5, coyote 0.12 s, buffer 0.15 s; server MovementGuard pulls back, never kicks. Owner choices: slide-jump chaining allowed, sprint = hold, zombie speed ratios adopted (≈7/15/22 studs/s).
- UQ-026 closed (round-1 roll [1,36)); UQ-027 partial (sprint when ≤4 left to spawn, R4–9, HYPOTHESIS — dump not on this PC).
- Phase 4 step 4 code done: `ZombieAIService` (10 Hz central tick, staggered repaths, direct steering when in line of sight, window entry via AttackSpot→RepairPoint, melee placeholder 25 dmg / 0.5 s windup / 1.5 s cooldown (UQ-011/017 UNKNOWN), stuck repath 3 s / despawn 12 s, last-zombie sprint per UQ-027 HYPOTHESIS), pure `ZombieAILogic` + `RepathScheduler`. Zombie speeds 7.2/15.2/22.08 from D-014 ratios. Checks re-run: 122/122 tests, StyLua, Selene, both builds. Not yet run in Studio.

## 2026-12-01 — Test arena greybox (C2) + Phase 4 step 3 (markers, zones, spawns)
- Greybox `maps/test-arena/` built: 55 parts, 18 markers matching the plan; standalone and combined `game+test-arena.project.json` builds. Marker clarifications added to `architecture/map-markers.md`.
- Step 3: `MapMarkers` (+ pure `MarkerSchema`), `ZoneService` (+ pure `ZoneGraph`), `SpawnService` (+ pure `SpawnScheduler`), interim `PlayerPlacement`; Config test values (D-013) and debug flags `DEBUG_AUTOSTART_ROUND`, `DEBUG_SHOW_MARKERS` (default false).
- Checks re-run independently: 95/95 unit tests, StyLua, Selene, both Rojo builds clean. Not yet run in Studio (collision groups, zone occupancy, spawn placement).
- Known gaps: `PlayerPlacement` is temporary until PlayerStateService; 30 s stuck/below-world failsafe sweep not built; spawn choice uniform random (UQ-007).

## 2026-12-01 — Main menu built; test arena plan approved; D-011/012/013
- Main menu (client-only) committed: 3D fire backdrop, burning title, igniting PLAY/SETTINGS, no Quit; placeholder sounds/textures/font. Not yet viewed in Studio.
- Test arena paper plan APPROVED; architect wrote `architecture/map-markers.md`. Owner approved marker rules (D-011, broken map stops server), new BarricadeService (D-012), test prices door 750 / wall-buy 500 / 3 attack spots (D-013).
- Next: level-designer builds the greybox; then Phase 4 step 3 (MapMarkers + ZoneService + SpawnService).

## 2026-12-01 — Phase 4 step 2 code done: NPCService (needs Studio check)
- New: `implementation/server/NPCService.luau` (R6 Humanoid zombies, pooled, server-owned physics, authoritative health in pure `shared/ZombieHealth.luau`, `Died`/`Despawned` signals, alive cap from Config), `shared/Signal.luau`, `server/Main.server.luau` bootstrap; debug flag `DEBUG_SPAWN_ZOMBIES_ON_START` (default false) spawns 3 zombies for a visual check.
- Checks (re-run independently): unit tests 50/50, StyLua, Selene, `rojo build default.project.json` all clean.
- Not verified until Studio: description-built rig vs fallback, Humanoid death disabled, pooled models returning cleanly, fall-out-of-world handling. No death animation, no AI yet.
- Owner Studio check 2026-12-01: debug zombies appear as expected (step 2 visually confirmed; pooling/death paths still untested in Studio).
- Main menu wireframe APPROVED by owner 2026-12-01; **no Quit button** (Roblox games can't close themselves). Build started.

## 2026-12-01 — Cheaper subagents; ui-ux-design skill
- All 7 agents: `skills:` preload removed (Skill tool added to each `tools:` list so skills still load on demand); "Read CLAUDE.md first" replaced by a "Knowledge sources" section (read only what the task needs). Models: `sonnet` for luau-developer, qa-engineer, gsc-analyst; `inherit` for bo3-researcher, roblox-architect, re-specialist, level-designer.
- CLAUDE.md: "Prefer the main session for small tasks; use subagents only for large, self-contained jobs." Skill count 11.
- New skill `.claude/skills/ui-ux-design/` (not preloaded anywhere): workflow, tech rules, client-only UI architecture, UX rules, original fire-and-blood art direction.
- `claude plugin validate .claude/agents` and `.claude/skills`: both passed.

## 2026-12-01 — Phase 4 step 1 done: RoundFormulas + Config
- `implementation/shared/Config.luau` (frozen, every value cited with origin + confidence; `UNITS_TO_STUDS = nil` until D-002 factor known; alive cap 24 PROVISIONAL) and `implementation/shared/RoundFormulas.luau` (pure: health, count, spawn delay, speed roll/class).
- Tests `tests/unit/` (D-007 harness): 29 passed, 0 failed; expected values generated from `tests/reference-model/bo3_formulas.py` (rounds 1–200 × 1–4 players, exact match). StyLua, Selene, `rojo build default.project.json` clean (re-run independently).
- UQ choices: UQ-001 per-step truncation; UQ-002 script form; UQ-003 keep previous health above int32 (stops growing R162).
- New: UQ-026 (round-1 speed roll mismatch), UQ-027 (last-zombie sprint trigger).
- Not done: strict type check (no luau-analyze installed); no Studio smoke test (no services yet). Next: Phase 4 step 2 `NPCService`.

## 2026-12-01 — Benchmark M1 run; D-005 provisional; Phase 4 go-ahead (D-010)
- Owner ran M1 (Humanoid R6, 24 NPCs, solo): server passed T1–T5, tickErr 0; client FPS 35.8 avg / 14.8 min (T6 FAIL, cause unknown). Results in `tests/reports/npc-benchmark-results.md`.
- Forced repaths (path ran out) outnumber scheduled ones ~2:1 — architect review needed before Stage 3.
- D-005 PROVISIONAL: Humanoid R6, cap 24. Remaining benchmark runs deferred (before Phase 6).
- D-010: owner go-ahead for Phase 4 step 1 (`RoundFormulas` + `Config`).

## 2026-12-01 — NPC benchmark: QA fixes (QA-01/02/03/04/06/07/08/12)
- luau-developer fixed the owner-approved findings from `tests/reports/npc-benchmark-qa.md`. Exhausted-path ticks are now separate from no-path ticks, and path starts are split into scheduled/forced/blocked. Scheduled recomputes stay on a fixed due-time grid. The L root is now 2 x 5 x 1, matching the R6 torso footprint (limb collision UNCONFIRMED). Clients follow an approach route to their loop start. The queue is sampled before dispatch. Housekeeping time is reported apart from the AI tick. Errors in the AI tick are caught and counted. Dropped reports are printed. New `BENCH_RESULT` fields are appended at the end of the line (README lists them).
- QA-05/09/10/11 are kept as notes (owner decision). The QA proving tests now pass and are part of `run.luau`.
- Results: `run.luau` 57 passed / 0 failed · `run_qa.luau` 2 / 0 · `stylua --check` OK · `selene` 0 errors / 0 warnings · `rojo build` OK (re-run independently before commit).
- Next: qa-engineer re-check → owner first-run checks (README) → mandatory matrix.

## 2026-12-01 — NPC benchmark built (D-009); toolchain on Windows
**Done**
- luau-developer built `benchmarks/npc/` (own Rojo project, 3 rig drivers, central AI tick, path scheduler, stats, client autopilot, README with Windows run steps) and `tests/TestHarness.luau` (D-007). `default.project.json` / `implementation/` untouched.
- Toolchain on the Windows PC (owner approved install): `rokit install` failed to download (TLS error from rokit's HTTP client; curl works — likely antivirus HTTPS scanning, UNCONFIRMED). Same pinned releases fetched with curl from the official GitHub release pages into `~/.rokit/tool-storage/`; versions match `rokit.toml` (Rojo 7.7.1, StyLua 2.6.0, Selene 0.33.0, Lune 0.11.2).
- Results: `lune run benchmarks/npc/tests/run.luau` → 43 passed, 0 failed · `stylua --check` → exit 0 · `rojo build` → OK.

**Not done**
- ~~`selene` not run~~ — fixed after owner paused antivirus HTTPS scanning: `selene update-roblox-std` OK; `selene benchmarks/npc/src` 0 errors / 0 warnings. 5 false-positive `unused_variable` warnings in test files (harness used only in `typeof()` annotations) silenced with `-- selene: allow(unused_variable)`.
- No Studio run yet; Studio-only checks listed in the hand-off (lite rig settling, anchored rig welds, R6 fallback cost, `CreateHumanoidModelFromDescriptionAsync` offline).

**Next**
- qa-engineer review → owner runs the ~12 mandatory runs on Windows.

## 2026-12-01 — D-009: NPC benchmark design approved
- Owner approved `architecture/npc-benchmark.md`; mandatory runs on **Windows**; thresholds T1–T8 and tie-break accepted. Recorded as D-009 (APPROVED). D-005 stays PENDING until results are in.
- Next: luau-developer builds `benchmarks/npc/` per the spec's Hand-off section; qa-engineer checks it; owner runs the ~12 mandatory runs.

## 2026-12-01 — NPC benchmark designed (R2 / D-005)
**Done**
- roblox-architect wrote `architecture/npc-benchmark.md` (PROPOSED): throwaway Rojo-built arena under `benchmarks/npc/`, Humanoid R6 vs lightweight physics rig (LinearVelocity + AlignOrientation, no Humanoid) at 24/48 NPCs, central 10 Hz AI tick, staggered PathfindingService recomputes; ~12 mandatory runs in 3 stages; results sheet, thresholds T1–T8 (HYPOTHESIS) and decision rule for D-005.
- D-005 row updated to reference the spec; still PENDING. No code written.
- Roadmap: benchmark uses its own synthetic arena, so it no longer waits on C2.

**Owner decisions needed**
- Approve the benchmark design (then luau-developer builds it); pick machine (Linux/Vinegar if UQ-019 multi-client works, else Windows); accept thresholds T1–T8; accept tie-break (Humanoid R6 unless lightweight is ≥30% cheaper).
- Several Studio shortcuts/panel names and Rojo project syntax are unconfirmed — listed in the spec; check on first run.

## 2026-12-01 — Level-designer agent + content skills; Content track
**Done**
- New agent `.claude/agents/level-designer.md` (owns map-design research in `research/level-design/`, paper plans, Rojo greybox maps under `maps/<map-id>/`, marker placement, lighting, asset lists). Original maps only. Hands gameplay rules to `roblox-architect`, spawn/route checks to `qa-engineer`.
- New skills `.claude/skills/level-design/` and `.claude/skills/content-pipeline/`, same section structure as existing skills.
- Roadmap: Content track C1–C6 added with dependencies.
- `claude plugin validate .claude/agents` and `.claude/skills`: both passed.

**Open**
- Marker tag/attribute convention in `level-design` is PROPOSED — needs `roblox-architect` review and owner approval.
- ~~`CLAUDE.md` agent table / ownership list~~ — updated with owner OK (commit b142ccf).

## 2026-12-01 — Decision review D-002/003/004/007
**Decisions (owner)**
- D-002, D-003, D-004 reviewed option-by-option and reconfirmed; status now APPROVED (2026-12-01). D-004: display names other than **Blood** still deferred to Phase 5.
- D-007 APPROVED: own minimal in-repo test harness run with `lune run` (no external test library). `luau-development` skill updated.

**Next**
- Build the test harness alongside the first pure module (`RoundFormulas`) once the owner gives the implementation go-ahead (CLAUDE.md rule 8).

## 2026-12-01 — Owner decisions D-002/003/004; UQ-013 closed; barricade research
**Decisions (owner)**
- D-002: BO3 units → studs via character-height ratio (`Config.UNITS_TO_STUDS`); factor value still HYPOTHESIS (UQ-006).
- D-003: service architecture in `architecture/game-systems.md` APPROVED. First gameplay implementation still needs owner go-ahead.
- D-004: naming rule approved; currency = **Blood**; other names by Phase 5.

**Research**
- UQ-013 CLOSED (gsc-analyst, [DECOMP] STRONGLY SUPPORTED): round-up-to-10 = truncate then ceiling, applied before the point scalar; penalties rounded up. Reference model updated, all cross-checks pass (24 documented discrepancies unchanged).
- UQ-012 partially answered (bo3-researcher): new `research/zombies/barricades.md`. Repair reward 10/board, cap min(50R,500) with add-then-check (max 490/round from R10), 1 board/s repair. Remaining parts split to UQ-020 (boards per window), UQ-021 (tear time), UQ-022 (Speed Cola contradiction).
- New questions UQ-023 (ADS points event reachability), UQ-024 (point-split condition), UQ-025 (GSC `%` on fractions).
- Evidence: individual files from S01 fetched into `ext/` (gitignored); nothing VERIFIED — Mod Tools cross-check (D-001) still pending.

**Next**
- Owner: D-001 (Mod Tools), R6/R15 reference rig, in-game checks for UQ-020–023; push to GitHub.
- roblox-architect: barricade design with unknowns as Config tunables.

## 2026-12-01 — Phase 0: toolchain installed
**Done**
- `rokit install` run on the owner's Linux machine (rokit 1.2.0). Installed versions match `rokit.toml`: Rojo 7.7.1, StyLua 2.6.0, Selene 0.33.0, Lune 0.11.2.
- Smoke test: `rojo build default.project.json` succeeds; `stylua --check implementation` passes; `selene implementation` 0 errors / 0 warnings (placeholders only).
- Pre-commit hook active (`core.hooksPath = .githooks`).

**Remaining in Phase 0 (owner)**
- `rojo plugin install` and confirm the plugin loads in Studio under Vinegar.
- Studio playtest incl. *Clients and Servers* (R1 / UQ-019).
- Push repo to GitHub; decide on BO3 Mod Tools install.

## 2026-12-01 — Claude Code infrastructure restored and completed
**Why:** on the owner's machine the hidden `.claude/` folder and `.gitignore` were missing after copying. Rebuilt from `CLAUDE.md` and the project docs as source of truth.

**Done**
- 6 agents rewritten in `.claude/agents/` with explicit sections: responsibilities, expertise, boundaries, evidence standards, output format, collaboration; each preloads its skills via the `skills` field.
- 8 skills rewritten in `.claude/skills/` with sections: description, when to activate, step-by-step workflow, references, technical guidelines, deliverables. Frontmatter limited to `name` + `description` (portable).
- `zombies-mechanics` table: wording clarified only (move-speed base, weapon data marked HYPOTHESIS, melee damage row added as UNKNOWN). No research value or confidence changed.
- New config: `default.project.json`, `.luaurc`, `stylua.toml`, `selene.toml`, `.gitattributes`, `.claude/settings.json`, `.githooks/pre-commit`; `implementation/{server,client,shared}/` placeholders. `.gitignore` hardened (ext/, BO3 files incl. .gsc/.csc, secrets/keys/tokens, place files).
- `CLAUDE.md`: added config file list and one-owner-per-artefact table (no rule changes).
- Decisions D-007 (test runner, PENDING) and D-008 (config, PROPOSED) added.

**Quality control (all passed)**
- 6/6 agents and 8/8 skills present; YAML frontmatter parses; names unique, lowercase-hyphen, match directories, no reserved names; descriptions 215–301 chars.
- Every agent's preloaded skills exist; tools lists valid.
- Ownership de-duplicated (see CLAUDE.md table); reference model owned by gsc-analyst only.
- `git check-ignore` confirmed for ext/, .env, keys, settings.local.json, place files, share/raw; config files tracked.
- Pre-commit hook tested on a throwaway clone: blocked a GitHub token and a `.env`; allowed a clean commit.
- Reference model still exits 0. No finding labelled VERIFIED.

**Owner action:** after unzipping run `ls -la` (hidden files) and `git config core.hooksPath .githooks`.

## 2026-12-01 — Project initialised
**Done**
- Task 1: environment inspected. Cloud workspace has git, Python, Node; Roblox toolchain not installed (owner approval needed). Linked computer is Windows; owner tests on a separate Linux PC. Studio on Linux is possible via Vinegar (unofficial).
- Task 2: BO3 resource survey → `research/sources/source-registry.md` (25+ sources, tiered, with access status).
- Task 3: repo structure, `CLAUDE.md`, 6 agents, 8 skills, templates, `.gitignore`, pinned `rokit.toml`.
- Task 4: initial research report + 5 research docs + early last-stand notes; reference model with cross-checks (`tests/reference-model/bo3_formulas.py`, passing with 24 documented discrepancies).
- Task 5: roadmap with dependencies and risks; 19 unresolved questions logged.

**Not done / limitations**
- Nothing is VERIFIED yet: the official Mod Tools script copy hasn't been checked (needs owner's install).
- Modme wiki pages only read via search snippets.
- No gameplay code (by design).
- Repo delivered as a zip; not yet pushed to GitHub.

**Next**
- Owner: Phase 0 setup; review architecture drafts; answer decisions D-001…D-004.
