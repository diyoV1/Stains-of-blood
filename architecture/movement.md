# System spec: Player movement

> Status: **APPROVED** by owner 2026-12-01 (D-014): slide-jump chaining above sprint allowed (stamina-limited); sprint = hold on keyboard; zombie speed ratios adopted as AI targets · Research: none for player movement (see §1) · zombie speed tiers: `research/ai/zombie-ai.md`
> Adding the modules below to `architecture/game-systems.md` needs owner approval (CLAUDE.md rule 8). Not edited there yet.

## Summary
Fast, smooth first-person movement tuned for speedrunning: walk, stamina-limited sprint, crouch, slide (momentum, downhill boost, slide-jump), mantle, jump with coyote time + buffering. Client-side controller for zero input lag; pure shared config + math (Lune-testable); server `MovementGuard` that corrects impossible movement and **never kicks**. **0 remotes.**

## 1. BO3 reference (5-point translation)
| # | Point | Content |
|---|---|---|
| 1 | BO3 implementation | **Player** movement values (speeds, stamina, slide, mantle) are **not researched** in this repo — UNKNOWN. This design is original, not a BO3 port. Only the zombie speed **tiers** are sourced: roll in `[S, S+35)`, `S = round × 4`; ≤35 walk, ≤70 run, else sprint; last zombie forced to sprint in R4–R9 — `research/ai/zombie-ai.md` [DECOMP] STRONGLY SUPPORTED. Zombie speeds in units/s are not in research (animation-driven, UNKNOWN). |
| 2 | Purpose | Player must out-manoeuvre a horde (circle/"train" it), not out-run it forever. Sprinters must stay a threat. |
| 3 | Roblox differences | Character is physics-simulated on the owning client ([Humanoid docs](https://create.roblox.com/docs/reference/engine/classes/Humanoid): `WalkSpeed` "is a client-replicated property which can be modified locally"; `ChangeState` from a LocalScript requires client network ownership of `Player.Character`). Server cannot trust positions ([Network ownership](https://create.roblox.com/docs/physics/network-ownership)). Humanoid has no slide/mantle/stamina. Units = studs; `Config.UNITS_TO_STUDS` is `nil` (D-002). |
| 4 | Proposal | Keep the Humanoid; client `MovementController` drives `WalkSpeed`, move vector, jump and short scripted moves (slide, mantle) each frame from a pure state machine. Server `MovementGuard` samples positions at 10 Hz and pulls back violators. |
| 5 | Trade-offs | Client authority means an exploiter can move within the guard's tolerance (≈25 % over cap + lag slack). Accepted: PvE game, no competitive harm beyond leaderboards (future: run validation). |

**Unit conversion.** If BO3 speeds are ever sourced: `speed_studs_per_s = speed_units_per_s × Config.UNITS_TO_STUDS` — factor **pending** (D-002 / UQ-006). Until then all player↔zombie comparisons in §8 are **ratios**.

## 2. Goals / non-goals
| Goals | Non-goals (v1) |
|---|---|
| Instant input response; CoD-like weight (fast accel, short decel) | Wall-run, double jump, dolphin dive |
| Skill ceiling for speedruns (slide-jump chains, mantle routes) | Server-authoritative / rollback movement |
| Every number in one pure `MovementConfig` | Noclip detection through walls (v2, §6) |
| Lag never punished | Downed/crawl movement (owned by PlayerStateService later; hook only) |

## 3. Modules
| Module | Side | Responsibility | Public API |
|---|---|---|---|
| `MovementConfig` | shared, pure | All tunables (§10) + default bindings; frozen | table |
| `MovementStateMachine` | shared, pure | `step(state, inputs, sensors, dt) -> state'` per §4 | `new()`, `step()`, `canTransition()` |
| `MovementMath` | shared, pure | Accel/decel, slide decay + slope term, stamina, coyote/buffer timers, jump velocity, guard tolerance | pure functions, e.g. `approach(v, target, accel, dt)`, `slideSpeed(v, slopeSin, dt)`, `stamina(s, draining, dt, mods)`, `allowedDisplacement(dt, maxSpeed, pingS)` |
| `MovementController` | client | Bind input (ContextActionService), read sensors (ground ray, ledge rays), run state machine, apply to Humanoid / root velocity | `start()`, `getState()`, `isSprinting()`, `getFeel() -> FeelState`, signal `StateChanged` |
| `CameraFeelController` | client | FOV kick, bob, slide tilt, landing dip (render step, after default camera) | `start()` |
| `MovementGuard` | server | 10 Hz position sanity per player; pull back; log; teleport whitelist | `start()`, `grantTeleport(player, cframe)` |

Sounds go through existing `AudioController`; viewmodel sway through `WeaponController` consuming `getFeel()` (interface only):
```lua
export type FeelState = { state: string, speed01: number, bobPhase: number, tiltDeg: number, landingImpulse: number, lookDelta: Vector2 }
```
Data ownership: movement state is client-local. Server writes Player attributes `MoveSpeedMult` (default 1) and `MoveStaminaMult` (default 1) — **perk hook**; client reads, guard uses for tolerance. Other clients see slides/animations via replicated character physics + Animator; footsteps for others are played locally by each client from observed velocity (no remote).

## 4. State machine
States: `Idle`, `Walk`, `Sprint`, `Crouch`, `Slide`, `Air`, `Mantle`, `Locked` (downed/cutscene).

| From | To | Condition |
|---|---|---|
| Idle/Walk | Sprint | sprint held/toggled · moving forward (move·look > 0.5) · stamina ≥ `SPRINT_MIN_START` · grounded |
| Sprint | Walk | sprint released · stamina = 0 · forward input lost · fire/ADS (WeaponController hook) |
| Idle/Walk | Crouch | crouch pressed |
| Crouch | Walk/Idle | crouch pressed again or jump · headroom ray clear |
| Sprint | Slide | crouch pressed · horizontal speed ≥ `SLIDE_MIN_ENTRY_SPEED` · slide cooldown done · stamina ≥ `SLIDE_STAMINA_COST` |
| Slide | Crouch | speed ≤ `SLIDE_EXIT_SPEED` or `SLIDE_MAX_TIME` elapsed |
| Slide | Sprint | sprint pressed + forward held after `SLIDE_MIN_TIME` (cancel) |
| Slide | Air (slide-jump) | jump (incl. buffered) · keeps horizontal velocity, capped `SLIDE_JUMP_SPEED_CAP` |
| any grounded | Air | jump (buffered ≤ `JUMP_BUFFER`) or walked off ledge |
| Air | Air (coyote jump) | jump within `COYOTE_TIME` after leaving ground without jumping |
| Air/Walk/Sprint | Mantle | jump pressed (or held in Air) · ledge rays find top `MANTLE_MIN..MAX_HEIGHT` above feet within `MANTLE_REACH` · clearance on top |
| Mantle | Walk/Sprint | `MANTLE_TIME` elapsed; keeps sprint if sprint held |
| Air | previous ground state | landed; buffered jump fires immediately; buffered crouch at sprint speed → Slide |
| any | Locked | Player `LifeState` ≠ Alive (PlayerStateService) |

Implementation sketch (illustrative): Humanoid `UseJumpPower = false`; per-frame `Humanoid.WalkSpeed = MovementMath.approach(...)`, `Humanoid:Move(dir)` each frame (default control scripts overwrite `Move()`, so it is re-applied in `BindToRenderStep`, per Humanoid docs); move vector from PlayerModule `ControlModule:GetMoveVector()` (reuses keyboard, gamepad and mobile thumbstick). Slide/slide-jump/coyote set root `AssemblyLinearVelocity` directly. Mantle = scripted 0.3 s CFrame lerp with Humanoid in `Physics` state. All Humanoid-behaviour assumptions here are [ROBLOX] HYPOTHESIS until prototype step M-1 (§13).

## 5. Feel
| Effect | Rule | Tunables |
|---|---|---|
| Accel/decel | Exponential approach to target speed; ground accel high, decel higher (stops crisp); air accel low, never adds speed above entry speed | `GROUND_ACCEL`, `GROUND_DECEL`, `AIR_ACCEL` |
| Sprint FOV kick | FOV lerps base → base + kick with time constant; slide adds extra | `FOV_BASE` 70 (Roblox default, range 1–120, [Camera](https://create.roblox.com/docs/reference/engine/classes/Camera)), `FOV_SPRINT_KICK`, `FOV_SLIDE_KICK`, `FOV_LERP_TAU` |
| Camera bob | Vertical + lateral sine, phase advances with horizontal distance (so bob matches steps); amplitude × speed01; off in Slide/Air | `BOB_AMP_Y`, `BOB_AMP_X`, `BOB_STRIDE` |
| Slide tilt | Roll toward strafe side (default left), ease in/out | `SLIDE_TILT_DEG`, `TILT_TAU` |
| Landing dip | Camera offset down ∝ impact speed, spring back | `LAND_DIP_PER_SPEED`, `LAND_DIP_MAX`, `LAND_RECOVER_TIME` |
| Sounds | Slots only; IDs registered via `content-pipeline` skill (asset registry), original or licensed | `SOUND_FOOTSTEP_{WALK,SPRINT,CROUCH}`, `SOUND_SLIDE_START`, `SOUND_SLIDE_LOOP`, `SOUND_LAND`, `SOUND_MANTLE`, `SOUND_BREATH_LOW_STAMINA` (all `nil` placeholder) |
| Viewmodel sway | `getFeel()` only; WeaponController implements | — |

Camera feel uses `RunService:BindToRenderStep` at `RenderPriority.Camera + 1` (after the default camera; Camera docs recommend BindToRenderStep for per-frame camera work). All effects respect a future "reduce motion" setting (multiplier `FEEL_SCALE`).

## 6. MovementGuard (server)
| Check | Rule (per 0.1 s sample, using real `dt`) | On violation |
|---|---|---|
| Horizontal speed | `dist_xz ≤ maxSpeed × mult × GUARD_SPEED_TOLERANCE × dt + GUARD_LAG_SLACK` where `maxSpeed = SLIDE_SPEED_CAP` | excess added to leaky bucket |
| Vertical rise | rise since last grounded sample ≤ `JUMP_HEIGHT + MANTLE_MAX_HEIGHT + GUARD_VERTICAL_SLACK` | excess added to bucket |
| Fly | > `GUARD_FLY_HEIGHT` above ground (server down-ray) and not descending for > `GUARD_FLY_TIME` | flag → pull back |
| Teleport | single-sample jump > `GUARD_TELEPORT_DIST` and not whitelisted | immediate pull back |
| Bucket | drains `GUARD_BUCKET_DRAIN` studs/s; > `GUARD_BUCKET_MAX` → pull back | — |

- **Pull back** = server pivots character to last trusted position (zero velocity), resets bucket. Log `[MovementGuard] player, check, magnitude, ping`. Never kick, never damage, no ban. [ROBLOX] HYPOTHESIS that a server pivot on a client-owned assembly sticks reliably — verify in M-3.
- Trusted position = last sample that passed all checks while grounded.
- `grantTeleport(player, cframe)` must be called by any server system that moves players (respawn, map teleporters); guard skips one window.
- Ping from `Player:GetNetworkPing()` widens slack (`allowedDisplacement` includes `ping × maxSpeed`), capped `GUARD_MAX_PING_S`.
- Not detected in v1: noclip through thin walls (needs a server ray per sample; add if QA shows abuse).

## 7. Input bindings (ContextActionService)
CAS `BindAction(name, fn, createTouchButton, ...)` makes touch buttons automatically; `SetPosition/SetTitle/SetImage` customise them; handler returns `Sink`/`Pass` ([ContextActionService](https://create.roblox.com/docs/reference/engine/classes/ContextActionService)). Movement uses `BindActionAtPriority` above default so Shift is not eaten by mouse-lock (also set `StarterPlayer.EnableMouseLockOption = false`; first-person camera).

| Action | Keyboard + mouse | Controller | Mobile | Mode default |
|---|---|---|---|---|
| Move | WASD | Left stick | default thumbstick | — |
| Sprint | LeftShift | L3 (Thumbstick1 click) | CAS button "Sprint" | KBM hold · pad toggle · mobile toggle; option "auto-sprint" |
| Crouch / Slide | C, LeftControl | B | CAS button "Crouch" | tap (toggle crouch; tap while sprinting = slide) |
| Jump / Mantle | Space | A | default jump button | press; mantle auto when ledge valid |

Bindings live in `MovementConfig.BINDINGS`; rebinding UI later goes through `InputController`.

## 8. Balance vs zombies
Zombie speeds in studs are not designed yet (ZombieAIService spec); this section sets **target ratios** for that spec. Tier rules from `research/ai/zombie-ai.md` [DECOMP] STRONGLY SUPPORTED; ratios are [ROBLOX] HYPOTHESIS.

| Zombie tier (research) | Appears | Target speed (ratio → studs/s at defaults) | Player relation |
|---|---|---|---|
| walk | all of R1; mixed until ~R10 | 0.45 × WALK → ~7 | walk escapes easily |
| run | ~R2–R18 | 0.95 × WALK → ~15 | walking barely holds distance; any mistake lets them close |
| sprint | from ~R2–3, all once roll range > 70 (~R19); last zombie R4–R9 | 0.92 × SPRINT → ~22 | sprint gains only 2 studs/s, and only while stamina lasts |

Why sprinters stay a threat (defaults):
- Full sprint 4 s gains `(24 − 22) × 4 = 8` studs. Then ≥ 1 s regen delay + ~2 s refill at walk speed loses `(22 − 16) × 3 = 18` studs. **Net −10 studs per sprint cycle** → you cannot out-run, you must route (train/circle), as intended.
- Slide average ≈ `(32 + 12)/2 = 22` studs/s ≈ sprinter speed; costs 0.5 s stamina + 0.6 s cooldown → a dodge tool, not an escape.
- Slide-jump chains (speedrun tech) can hold ~26–30 studs/s, but each slide costs stamina, so a chain lasts ≤ ~3 slides from full. Skill extends a lead; it never makes it permanent.
- Perk hook: `MoveStaminaMult` scales `STAMINA_MAX` only (not speed), so a future perk lengthens the gain window without breaking the cycle math; re-check this table when the perk is designed.

## 9. Default speeds summary — all [ROBLOX] HYPOTHESIS tuning values
| Quantity | Default | Unit | Note |
|---|---|---|---|
| Walk | 16 | studs/s | = Roblox `CharacterWalkSpeed` default |
| Sprint | 24 | studs/s | 1.5 × walk |
| Crouch | 8 | studs/s | |
| Slide min entry speed | 20 | studs/s | must be sprinting |
| Slide start | 32 | studs/s | `max(entry, SPRINT) + 8` boost |
| Slide end (exit to crouch) | 12 | studs/s | |
| Slide friction | 25 | studs/s² | ≈ 0.8 s flat slide |
| Slide downhill boost | 40 × sin(slope) | studs/s² | uphill brakes with same term |
| Slide speed cap (any slope) | 40 | studs/s | also guard's max speed |
| Slide-jump speed cap | 32 | studs/s | horizontal speed kept on slide-jump |
| Ground accel / decel | 120 / 160 | studs/s² | 0 → sprint in 0.2 s; stop in 0.15 s |
| Air control accel | 20 | studs/s² | cannot exceed takeoff speed |
| Jump height | 5 | studs | Roblox default is 7.2; `v0 = √(2·g·h)` = 44.3 studs/s at g = 196.2 |
| Gravity | 196.2 | studs/s² | Roblox `Workspace.Gravity` default (unchanged) |
| Mantle height range | 2 – 4.5 | studs above feet | waist-high on R6 (rig PROVISIONAL, D-005) |
| Mantle time / exit speed | 0.3 / 14 | s / studs/s | |
| Coyote time / jump buffer | 0.12 / 0.15 | s | |

## 10. Other tunables (all [ROBLOX] HYPOTHESIS)
| Tunable | Value | Unit |
|---|---|---|
| `STAMINA_MAX` | 4.0 | s of sprint |
| `STAMINA_REGEN_DELAY` / `STAMINA_REGEN_RATE` | 1.0 / 2.0 | s / (s per s) |
| `SPRINT_MIN_START` | 0.5 | s of stamina |
| `SLIDE_STAMINA_COST` / `SLIDE_COOLDOWN` | 0.5 / 0.6 | s / s |
| `SLIDE_MIN_TIME` / `SLIDE_MAX_TIME` | 0.25 / 1.2 | s |
| `MANTLE_REACH` | 2.5 | studs |
| `FOV_BASE` / `FOV_SPRINT_KICK` / `FOV_SLIDE_KICK` / `FOV_LERP_TAU` | 70 / +8 / +12 / 0.12 | deg / deg / deg / s |
| `BOB_AMP_Y` / `BOB_AMP_X` / `BOB_STRIDE` | 0.08 / 0.04 / 5 | studs / studs / studs per cycle |
| `SLIDE_TILT_DEG` / `TILT_TAU` | 6 / 0.1 | deg / s |
| `LAND_DIP_PER_SPEED` / `LAND_DIP_MAX` / `LAND_RECOVER_TIME` | 0.01 / 0.5 / 0.2 | studs per stud/s / studs / s |
| `GUARD_SAMPLE_HZ` | 10 | Hz |
| `GUARD_SPEED_TOLERANCE` | 1.25 | × |
| `GUARD_LAG_SLACK` / `GUARD_VERTICAL_SLACK` | 4 / 3 | studs |
| `GUARD_MAX_PING_S` | 0.5 | s |
| `GUARD_TELEPORT_DIST` | 30 | studs per sample |
| `GUARD_BUCKET_MAX` / `GUARD_BUCKET_DRAIN` | 20 / 10 | studs / studs/s |
| `GUARD_FLY_HEIGHT` / `GUARD_FLY_TIME` | 12 / 2.5 | studs / s |
| Zombie ratios (§8) `ZOMBIE_{WALK,RUN,SPRINT}_SPEED_RATIO` | 0.45 / 0.95 / 0.92 | × player walk/walk/sprint |

## 11. Performance budget
| Item | Budget |
|---|---|
| Client controller + camera feel | < 0.3 ms/frame; 1 ground ray/frame; 3 ledge rays only on jump press near geometry; 1 headroom ray when standing up |
| Server guard | 10 Hz × ≤ 4 players; 1 down-ray per sample only when airborne; < 0.05 ms/tick |
| Network | 0 remotes; 2 server-written attributes per player |

## 12. Alternatives considered
| Alternative | Why not |
|---|---|
| Server-authoritative movement (client sends inputs, server simulates) | Adds round-trip latency to every step; kills "instant" feel; large build. Roblox's newer Character Controller Library with server authority/rollback is **beta and opt-in** ([Character controllers](https://create.roblox.com/docs/physics/character-controllers)) — revisit when stable. |
| Fully custom physics controller (no Humanoid, own collision/step-up) | Most control, but re-implements stairs, slopes, swimming, animation hooks; weeks of work for a solo dev. |
| Plain Humanoid with only WalkSpeed changes | No slide momentum, coyote time or mantle; feels stock-Roblox, not CoD. |
| Kick/ban on guard violations | Punishes lag spikes; PvE game gains little. Pull back is enough. |

## 13. Risks and build order
Build order (after approval): **M-1** pure modules + Lune tests, then a Studio spike checking that the Humanoid accepts scripted slide/coyote velocity → **M-2** full `MovementController` + `CameraFeelController` → **M-3** `MovementGuard` (verify server pivot on a client-owned character sticks) → QA.
- Humanoid may fight scripted velocity (slide, coyote jump) — M-1 spike first; fallback: `LinearVelocity` constraint during slide.
- Mantle heights depend on rig (R6 PROVISIONAL, D-005).
- Guard tolerance too tight on bad connections → false pullbacks; all thresholds are tunables, logged with ping.

## 14. Test plan outline
**Lune unit tests** (`MovementMath`, `MovementStateMachine`): every row in §4 (allowed + forbidden transitions); accel reaches sprint in 0.2 s ± 1 frame; flat slide distance and duration; slope term sign; stamina drain/regen/delay and `MoveStaminaMult`; coyote/buffer windows at edge times; `allowedDisplacement` with ping 0/0.25/0.5 s; §8 cycle math as a regression test.

**What the owner should feel when pressing Play** (Studio solo, test arena):
- [ ] WASD starts and stops instantly, no ice-skating; stops feel crisp.
- [ ] Shift sprint is clearly faster, FOV widens slightly, bob gets stronger; stamina runs out in ~4 s with a breath cue slot.
- [ ] C while sprinting = slide: speed burst, camera drops and tilts, slows to crouch; downhill slides go further.
- [ ] Space during a slide keeps the speed (slide-jump); chaining needs timing and burns stamina.
- [ ] Running off a ledge and pressing jump just late still jumps (coyote); pressing jump just before landing jumps on landing (buffer).
- [ ] Jumping at a waist-high crate climbs it smoothly; head-high walls do not.
- [ ] Landing from height dips the camera; no motion sickness at default FEEL_SCALE.
- [ ] Controller and phone (CAS buttons) can do every move.
- [ ] A sprinting zombie catches you if you only run in a straight line.
- [ ] Never pulled back during normal play, including at 300 ms simulated lag.

**QA attacks** (`gameplay-testing` skill, exploit section): set `WalkSpeed` 100 locally → pulled back within ~0.5 s, logged; set root CFrame 100 studs away → immediate pullback; fly (BodyVelocity/anchor in air) → pullback after `GUARD_FLY_TIME`; repeated small over-speed (1.4×) → bucket triggers; server respawn/teleport with `grantTeleport` → no false pullback; Studio incoming replication lag 300 ms + packet loss → zero pullbacks in 5 min normal play; noclip → documented as undetected (v1).

## 15. Open questions / decisions for owner
1. Approve design + new modules (`MovementConfig`, `MovementStateMachine`, `MovementMath` shared; `MovementController`, `CameraFeelController` client; `MovementGuard` server) and adding them to `game-systems.md` — D-014.
2. Is above-sprint slide-jump chaining (speedrun tech) intended? (Default: yes, stamina-capped.)
3. Sprint default on KBM: hold (proposed) or toggle.
4. Accept zombie speed ratios in §8 as targets for the ZombieAIService spec.
5. Optional: ask `bo3-researcher` for a player-movement research doc if BO3 parity (not just feel) is wanted.

## Revisions

- 2026-12-02 (D-018, owner request): slide eligibility by speed / 0.25 s sprint grace instead of the sprint state; slide cancel on crouch; tactical sprint; Hold/Toggle/Auto sprint setting (default Toggle, replaces keyboard hold-only and `AUTO_SPRINT`); overspeed decel for momentum; stamina +60 % and faster regen; spring FOV. New values live in `implementation/shared/MovementConfig.luau`. §8 balance now nets about −3.5 studs per plain sprint cycle (was −10); a tactical sprint burst makes it positive.
