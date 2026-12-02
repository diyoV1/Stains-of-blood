# System spec: First gun and shooting (Phase 4 step 6)

> Status: **APPROVED** by owner 2026-12-02 (D-015, all recommended defaults: instant client hit marker, measure-only lag comp, no +points popup until EconomyService, arm-welded third-person gun, ADS hold, no firing while sliding, placeholder stats) · Research: `research/weapons/README.md` (weapon stats UNKNOWN, UQ-009), `research/zombies/zombie-health.md`, `research/economy/points-economy.md` · Depends on: NPCService (built), MovementController/CameraFeelController (D-014), HudController (built)
> Art: owner decision 2026-12-01 — **all art built in Studio** (in-house parts/MeshParts/materials, no Creator Store assets). Sounds = empty slots until licensed/original assets are approved (`content-pipeline` skill).

## Summary
One automatic rifle (display name placeholder **"Test Rifle"**, id `test_rifle`, D-004 defers real names). Server-authoritative hitscan: the client sends *intent* (`origin, direction, shotId`), the server checks rate/ammo/origin, raycasts, applies damage via `NPCService.damage`. The client predicts everything cosmetic (flash, tracer, recoil, shell, impact, hit marker) for zero-latency feel. Gun given on spawn until wall-buys/EconomyService exist. **4 remotes.** All gun numbers are placeholders (UQ-009).

## 1. BO3 reference (5-point translation)
| # | Point | Content |
|---|---|---|
| 1 | BO3 implementation | Per-weapon damage, headshot/limb multipliers, fire rate, mag/reserve are **not** in the zombies GSC; HYPOTHESIS they live in weapon asset data (APE/GDT) — `research/weapons/README.md` UNKNOWN (UQ-009). Zombie health per round: 150, +100 to R9, ×1.1 (truncated) from R10 — `zombie-health.md` [DECOMP] STRONGLY SUPPORTED. Script hit locations `head, helmet, neck, torso_upper, torso_lower` (+ others) — same doc, STRONGLY SUPPORTED. Points: hit 10, kill 50 + head/helmet 50, neck 20, torso 10 — `points-economy.md` [DECOMP] STRONGLY SUPPORTED. |
| 2 | Purpose | Damage per shot vs. exponential zombie health makes a starting gun fall off by ~R10 and forces upgrades; hit points reward engagement; headshots reward aim. |
| 3 | Roblox differences | No engine weapon system; client owns its character and camera, so aim and origin are client claims ([Network ownership](https://create.roblox.com/docs/physics/network-ownership)). Zombies are server-owned and seen by clients ~ping late → hitscan disagreement without lag compensation. `UnreliableRemoteEvent`: no ordering, no delivery guarantee, payload ≤ 1000 bytes, excess over throttle dropped ([Remote events](https://create.roblox.com/docs/scripting/events/remote)). `Player:GetNetworkPing()` = round-trip seconds, network-layer only; **does not reflect Studio's emulated replication lag** ([Player](https://create.roblox.com/docs/reference/engine/classes/Player), [DevForum bug thread](https://devforum.roblox.com/t/playergetnetworkping-does-not-account-for-studios-incoming-replication-lag-setting/3278226)). |
| 4 | Proposal | Pure `WeaponConfig` + `WeaponMath`; server `WeaponService` (state, rate, ammo) → `DamageService` (hit validation, damage, events); client `WeaponController` (viewmodel, prediction). Stats are our own design aimed at a BO3-like TTK curve (§9). |
| 5 | Trade-offs | Client-chosen aim means aimbot/no-spread is undetectable (accepted, PvE). No lag compensation in v1 → some visibly-hit shots miss on server at high ping; measured via a claim field, rewind added if needed (§5, owner decision 2). |

Rejected alternatives in §12.

## 2. Modules
| Module | Side | Responsibility | Public API |
|---|---|---|---|
| `WeaponConfig` | shared, pure | Weapon definitions (§8) + bindings; frozen | `WeaponConfig.get(id) -> WeaponDef` |
| `WeaponMath` | shared, pure | Fire bucket, falloff, damage, hit-location mapping, spread sample, recoil step/recovery, reload result, arg validation | `fireBucket(b, now, def)`, `damageAt(def, dist, location)`, `locationOf(partName)`, `spreadDeg(def, ctx)`, `sampleCone(dir, deg, rng)`, `recoilStep(state, def, ads)`, `recoilRecover(state, def, dt)`, `reloadResult(mag, reserve, magMax)`, `validateFireArgs(o, d, id, lastId) -> (ok, reason)` |
| `WeaponAnim` | shared, pure | Keyframe timelines (equip, reload, reload-empty, sprint pose) sampled to a CFrame offset; easing | `sample(timeline, t) -> CFrame` |
| `WeaponService` | server | Per-player weapon state, `FireWeapon`/`Reload` handlers, rate + ammo, give/take, attributes, third-person model | `give(player, id)`, `take(player)`, `getState(player)`, signal `Fired` |
| `DamageService` | server | Validate origin + LOS, raycast, hit location, damage, `NPCService.damage`, `HitConfirm`, `WeaponFx` relay, emit damage event | `resolveShot(player, def, origin, dir, shotId, claim) -> ShotResult`, signal `ZombieDamaged` |
| `WeaponController` | client | Input, viewmodel, ADS, spread, recoil, local FX, reload anim, ammo prediction, HUD hooks, others' FX | `start()`, `isAiming()`, `getAdsAlpha()`, `getSpreadDeg()` |

**Dependency order:** `NPCService` → `DamageService` → `WeaponService`. DamageService **does not** call EconomyService; it emits `ZombieDamaged` and EconomyService subscribes later. This inverts two arrows in `game-systems.md` (DamageService → EconomyService, DamageService → WeaponService) to avoid a cycle and to let the gun ship first — owner decision 6 (that file is APPROVED, not edited).

### Damage event (consumed later by EconomyService)
```lua
export type DamageInfo = {
	attacker: Player, zombieId: number, weaponId: string, shotId: number,
	amount: number,           -- damage applied (after multipliers)
	hitLocation: string,      -- "head" | "torso_upper" | "other"  (BO3 script names, zombie-health.md)
	damageType: string,       -- "bullet" (later "melee", "explosive", ...)
	killed: boolean, position: Vector3, distance: number,
}
```
EconomyService rule (future, `points-economy.md`): non-killing hit → `damage` 10; killing hit → kill 50 + location bonus (head 50, torso 10, other 0). Not implemented in this step.

### R6 part → hit location (R6 PROVISIONAL, D-005)
| Part hit | `hitLocation` | Multiplier tunable |
|---|---|---|
| `Head` | head | `HEADSHOT_MULT` |
| `Torso`, `HumanoidRootPart` | torso_upper | 1.0 |
| arms, legs | other | `LIMB_MULT` |
| Accessory handle | resolve to its attached part; template has none today | — |
BO3 `neck`/`helmet`/`torso_lower` have no R6 part — unused.

## 3. Shot flow
| Step | Client (`WeaponController`) | Server |
|---|---|---|
| 1 | Fire held, gates pass (§6), local fire timer ready, predicted mag > 0 | — |
| 2 | `dir = sampleCone(camera.LookVector, spreadDeg)`; local raycast for FX; predicted mag −1; flash, tracer, shell, recoil, sound slot | — |
| 3 | `FireWeapon:FireServer(origin, dir, shotId, claimZombieId?)` | `WeaponService`: types → state → bucket → ammo (§4) |
| 4 | — | `DamageService`: origin + LOS → ray → zombie? → damage → `NPCService.damage(id, dmg, player)` (ragdoll pushes away from player root) |
| 5 | — | `HitConfirm:FireClient(shooter, shotId, kind)`; `WeaponFx` (unreliable) to other clients; `ZombieDamaged` fired |
| 6 | Predicted hit marker already shown on local ray hit (decision 3); on confirm `kill`/`headkill` → kill feedback | Attributes `AmmoMag`... updated (authoritative; client reconciles) |

`origin` = camera position (first person); server compares it with the server-side Head. Ray length `MAX_RANGE`. RaycastParams exclude: all player characters, the `ZombieCorpses` collision group, viewmodels (client-only anyway). `CanQuery = false` parts are ignored by the engine.

## 4. Remotes + validation
| Remote | Dir | Args | Validation (in order; first failure rejects, logs reason) | Rate limit | Action |
|---|---|---|---|---|---|
| `FireWeapon` | C→S reliable | `origin: Vector3, direction: Vector3, shotId: number, claim: number?` | 1 types exact (`typeof`), all components finite (no NaN/inf) · 2 `abs(dir.Magnitude − 1) ≤ 0.01` · 3 `shotId` integer, `last < shotId ≤ last + SHOT_ID_MAX_GAP` · 4 `claim` nil or positive integer (log-only) · 5 character alive (Humanoid Health > 0) and `LifeState` nil/"Alive" · 6 has weapon · 7 not reloading (`now ≥ reloadEndsAt − RELOAD_EARLY_TOLERANCE`) · 8 mag > 0 · 9 fire bucket has a token · 10 `(origin − serverHead).Magnitude ≤ ORIGIN_MAX_OFFSET + min(ping, PING_CAP) × ORIGIN_SPEED_SLACK` · 11 LOS ray serverHead → origin unobstructed (world only) | token bucket: refill `RPM/60` per s, capacity `FIRE_BURST_TOLERANCE` | consume 1 ammo (steps 1–9 passed, even if 10–11 fail — prevents free retries), raycast, damage |
| `Reload` | C→S reliable | — | args count 0 · alive · has weapon · not reloading · mag < magMax · reserve > 0 | 1 / 0.2 s | `reloadEndsAt = now + (mag == 0 ? RELOAD_EMPTY_TIME : RELOAD_TIME)`; at end apply `reloadResult` |
| `HitConfirm` | S→C reliable (shooter) | `shotId: number, kind: "hit"\|"head"\|"kill"\|"headkill"` | — | ≤ accepted shots | HUD hit/kill feedback |
| `WeaponFx` | S→C **unreliable** (others) | `shooter: Player, origin: Vector3, hitPos: Vector3, surface: number` (0 world, 1 zombie, 2 none) | client ignores own, unknown or far (> `FX_MAX_DIST`) | ≤ accepted shots; payload ≈ 40 B (< 1000 B limit) | others' flash + tracer + impact |

Rejections never kick or damage (same policy as MovementGuard). Per-player reject counters, one `warn` per 5 s with reason histogram. Server truth reaches the client through attributes; the client resets predicted ammo to `AmmoMag` whenever the attribute changes and no shot is in flight.

**Not enforced on server (accepted):** spread / aim direction, ADS, sprint/slide/mantle gating (movement state is client-local, D-014). PvE; worst case is an exploiter shooting accurately while sprinting.

## 5. Lag compensation (v1 = measure only)
| Item | v1 | v2 (if decision 2 says so) |
|---|---|---|
| Server ray | live zombie positions | rewind: ring buffer of each zombie root CFrame at 20 Hz × 1 s; test ray vs rewound head sphere/body box at `now − clamp(ping/2 + INTERP_DELAY, 0, LAGCOMP_MAX)` |
| `claim` arg | client's local hit zombie id; server logs "client hit / server miss" rate | used as the candidate to rewind (cheap: 1 zombie per shot) |
| Trigger | if miss rate > `LAGCOMP_TRIGGER_RATE` (5 %) at ~100 ms real ping | — |
Studio lag emulation does not change `GetNetworkPing()` (§1) — test v2 on a live server or with a manual ping override tunable.

## 6. Client feel
| Feature | Rule | Tunables (§8) |
|---|---|---|
| Fire gates | No fire/ADS when `MovementController.getState()` ∈ {Sprint, Slide, Mantle, Locked}, menu open, reloading, equipping. Fire/ADS pressed in Sprint → calls movement's sprint-stop hook (movement §4 "fire/ADS (WeaponController hook)"), then waits `SPRINT_OUT_TIME`. Slide/Mantle: input ignored until state ends (owner rule; decision 9). Air: allowed, extra spread. | `SPRINT_OUT_TIME` |
| Auto fire | Local timer at `60/RPM`; first shot on press is immediate if timer ready. Empty mag + fire → dry-fire slot, auto `Reload` if reserve > 0 | `RPM` |
| Spread | Cone half-angle = base(hip/ADS by `adsAlpha`) + bloom + move + air, × crouch; bloom +per shot, decays; sample uniform in cone | `SPREAD_*` |
| Recoil | Per shot: aim kick (pitch, yaw) from `RECOIL_PATTERN[i]` (cycles last 4) + jitter, × ADS mult; *aim recoil* persists (moves real aim), *visual punch* is a transient viewmodel/camera spring. After `RECOIL_RECOVERY_DELAY`, returns `RECOIL_RECOVERY_FRACTION` of accumulated pitch with time const `RECOIL_RECOVERY_TAU`; player pull-down counts toward recovery (no double-correction) | `RECOIL_*` |
| ADS | Hold RMB (decision 5). `adsAlpha` 0→1 over `ADS_TIME`; viewmodel lerps hip → `AimPoint` attachment on screen centre; FOV → `ADS_FOV`; mouse sensitivity × `tan(ADS_FOV/2)/tan(base/2)` | `ADS_TIME`, `ADS_FOV` |
| FOV ownership | **One writer:** CameraFeelController. Add `CameraFeelController.setZoom(fov: number?, alpha)`; sprint/slide kick suppressed while zoomed (decision 7 — small API add to an APPROVED module) | — |
| Viewmodel | Client clone of the in-house gun + 2 simple arm parts, parented to `Camera`; all parts `CanCollide/CanQuery/CanTouch = false`, `CastShadow = false`. Updated in `BindToRenderStep` at `RenderPriority.Camera + 2` (after CameraFeel at +1). `CFrame = camera × lerp(hip, ads) × sway × bob × sprintPose × reloadPose × punch` | `VM_*` |
| Sway / bob | From `MovementController.getFeel()`: `lookDelta` → spring-damped sway (clamped); `bobPhase`/`speed01` → figure-8 bob (scaled ×`VM_BOB_ADS_MULT` in ADS); `tiltDeg` → roll; `landingImpulse` → dip; `state == Sprint` → sprint pose | `VM_SWAY_*`, `VM_BOB_*` |
| Reload anim | Procedural `WeaponAnim` timeline (no animation assets): tilt gun, mag part detaches and drops, new mag rises, rack/settle. Empty reload adds a bolt pull. Duration = server reload time | timelines in `WeaponConfig` |
| Muzzle | `Muzzle` attachment: neon flash part (1–2 frames, random roll), `PointLight` pulse, `ParticleEmitter:Emit(n)` smoke (built-in texture) | `FX_*` |
| Tracer | Pooled thin neon part or `Beam`, every `TRACER_EVERY` shots, travels muzzle → hit in ≤ 0.05 s. Local only for shooter; `WeaponFx` for others | `TRACER_EVERY` |
| Shells | Pooled small parts from `Ejection` attachment, velocity + spin, live 1.5 s, cap 20 | `SHELL_MAX` |
| Impacts | World: spark/dust `ParticleEmitter` at hit point (colour from material); zombie: dark-red particle burst. Optional pooled dark hole parts (cap 40) | `IMPACT_HOLE_MAX` |
| Hit feedback | Hit → `HudController.showHitMarker(isHead)`; kill → hit marker + kill sound slot. `showPoints` only once EconomyService sends real points (decision 4) | — |
| Others' view | Server welds a third-person copy of the gun to `Right Arm` and raises the arm via `Right Shoulder.C0` (HYPOTHESIS: survives the Animate script — spike W-0) | — |
| Sounds | Slots, all `nil`: `SOUND_FIRE`, `SOUND_FIRE_TAIL`, `SOUND_DRY`, `SOUND_MAG_OUT`, `SOUND_MAG_IN`, `SOUND_BOLT`, `SOUND_ADS_IN`, `SOUND_ADS_OUT`, `SOUND_HIT`, `SOUND_HEADSHOT`, `SOUND_KILL`, `SOUND_SHELL` | registry via `content-pipeline` |

Bindings (ContextActionService, like movement §7): Fire = MouseButton1 / ButtonR2 / CAS "Fire" · ADS = MouseButton2 / ButtonL2 / CAS "Aim" (toggle on touch) · Reload = R / ButtonX / CAS "Reload".

**Gun model:** in-house Studio build (parts + MeshParts + materials) saved as a text model (`.rbxmx`) under `ReplicatedStorage.Assets.Weapons.TestRifle`, registered in the asset registry. Required children: `Handle` (PrimaryPart), `Magazine` (separable part), attachments `Muzzle`, `Ejection`, `AimPoint`, `GripR`, `GripL`. Code fallback: primitive-part rifle built in code if the model is missing (same pattern as NPCService's manual rig).

## 7. Replicated state
| Attribute | On | Writer | Reader |
|---|---|---|---|
| `WeaponId` | Player | WeaponService | WeaponController |
| `WeaponName` | Player | WeaponService (display name) | HUD GunPanel |
| `AmmoMag`, `AmmoMagMax`, `AmmoReserve` | Player | WeaponService | HUD, WeaponController (reconcile) |
| `Reloading` (bool) | Player | WeaponService | WeaponController (cancel stale reload anim) |
| `Health` (existing) | zombie Model | NPCService | — |

**Gun on spawn (temporary):** `Players.PlayerAdded → CharacterAdded → WeaponService.give(player, "test_rifle")` with full mag + reserve; death clears state. Replaced by `InteractionService` wall-buys calling `give()` later.

## 8. Tunables (all placeholders; BO3 values UNKNOWN — UQ-009 unless marked [ROBLOX])
| Tunable | Value | Unit | Origin |
|---|---|---|---|
| `RPM` | 600 | rounds/min | UNKNOWN → placeholder |
| `MAG_SIZE` / `RESERVE_MAX` | 30 / 120 | rounds | UNKNOWN → placeholder |
| `RELOAD_TIME` / `RELOAD_EMPTY_TIME` | 2.0 / 2.5 | s | UNKNOWN → placeholder |
| `DAMAGE` | 30 | per hit | UNKNOWN → placeholder |
| `HEADSHOT_MULT` | 2.0 | × | UNKNOWN → placeholder |
| `LIMB_MULT` | 1.0 | × | UNKNOWN → placeholder |
| `FALLOFF_START` / `FALLOFF_END` / `FALLOFF_MIN_MULT` | 40 / 120 / 0.6 | studs / studs / × | UNKNOWN → placeholder; linear between |
| `MAX_RANGE` | 500 | studs | [ROBLOX] |
| `SPREAD_HIP` / `SPREAD_ADS` | 2.5 / 0.3 | deg | [ROBLOX] |
| `SPREAD_BLOOM_PER_SHOT` / `SPREAD_BLOOM_MAX` / `SPREAD_BLOOM_DECAY` | 0.4 / 3 / 8 | deg / deg / deg·s⁻¹ | [ROBLOX] |
| `SPREAD_MOVE` / `SPREAD_AIR` / `SPREAD_CROUCH_MULT` | 1.5 / 4 / 0.7 | deg / deg / × | [ROBLOX] |
| `RECOIL_PATTERN` | 10 × (pitch 0.6–1.0, yaw −0.3–0.3) | deg | [ROBLOX] |
| `RECOIL_JITTER` / `RECOIL_ADS_MULT` | 0.15 / 0.7 | deg / × | [ROBLOX] |
| `RECOIL_RECOVERY_DELAY` / `_FRACTION` / `_TAU` | 0.08 / 0.7 / 0.15 | s / × / s | [ROBLOX] |
| `ADS_TIME` / `ADS_FOV` | 0.2 / 55 | s / deg | [ROBLOX] |
| `SPRINT_OUT_TIME` / `EQUIP_TIME` | 0.2 / 0.4 | s | [ROBLOX] |
| `VM_HIP_OFFSET` | (0.9, −0.9, −1.6) | studs | [ROBLOX] |
| `VM_SWAY_GAIN` / `VM_SWAY_MAX` / `VM_SWAY_FREQ` / `VM_SWAY_DAMP` | 0.02 / 4 / 10 / 0.7 | deg per px / deg / Hz / ζ | [ROBLOX] |
| `VM_BOB_SCALE` / `VM_BOB_ADS_MULT` | 1.0 / 0.2 | × | [ROBLOX] |
| `TRACER_EVERY` / `SHELL_MAX` / `IMPACT_HOLE_MAX` / `FX_MAX_DIST` | 1 / 20 / 40 / 300 | shots / count / count / studs | [ROBLOX] |
| `FIRE_BURST_TOLERANCE` | 3 | shots | [ROBLOX] (absorbs packet bunching) |
| `SHOT_ID_MAX_GAP` | 8 | ids | [ROBLOX] |
| `RELOAD_EARLY_TOLERANCE` | 0.05 | s | [ROBLOX] |
| `ORIGIN_MAX_OFFSET` / `ORIGIN_SPEED_SLACK` / `PING_CAP` | 4 / 40 / 0.5 | studs / studs·s⁻¹ (= slide cap) / s | [ROBLOX] |
| `LAGCOMP_TRIGGER_RATE` / `LAGCOMP_MAX` / `INTERP_DELAY` | 0.05 / 0.25 / 0.1 | × / s / s | [ROBLOX] HYPOTHESIS |

## 9. TTK check (tuning aid, placeholders vs research health)
Health: `zombie-health.md` [DECOMP] STRONGLY SUPPORTED. Shots = `ceil(health / damage)`, no falloff; 600 RPM = 0.1 s/shot.
| Round | Health | Body shots (30) | Head shots (60) | Body TTK | Mags for 1 zombie (body) |
|---|---|---|---|---|---|
| 1 | 150 | 5 | 3 | 0.4 s | 0.17 |
| 5 | 550 | 19 | 10 | 1.8 s | 0.63 |
| 10 | 1045 | 35 | 18 | 3.4 s | 1.17 |
| 20 | 2701 | 91 | 46 | 9.0 s | 3.03 |
Intent: strong R1–5, struggling by R10 (needs an upgrade) — matches the BO3 purpose in §1 point 2; exact BO3 parity impossible until UQ-009.

## 10. Performance budget
| Item | Budget |
|---|---|
| Server per accepted shot | 1 shot ray + 1 LOS ray; ≤ 4 players × 10 shots/s = 80 rays/s; < 0.05 ms/shot |
| Network | `FireWeapon` ≈ 40 B × 10/s per firing player; `WeaponFx` ≈ 40 B × 10/s × 3 receivers; `HitConfirm` ≤ 10/s |
| Client | Viewmodel ≤ 40 parts; render step < 0.4 ms; 1 local ray per shot; pools: tracers 16, shells 20, holes 40, 4 reusable impact emitters; no per-shot `Instance.new` after warm-up |
| Memory | Pools created on equip, destroyed on `take` |

## 11. Order change (gun before RoundService)
**No dependency issue.** DamageService/WeaponService need only NPCService (built) and NPCService.Died for kills. RoundService needs neither (it counts kills from `NPCService.Died`). EconomyService is decoupled by the `ZombieDamaged` event. Test targets: zombies spawned by the existing test path at a fixed round via `NPCService.spawn(cframe, round)`; TTK at other rounds via `RoundFormulas.zombieHealth` (Lune). Only caveat: the `game-systems.md` prototype order line and two dependency arrows need updating (decision 6).

## 12. Alternatives considered
| Alternative | Why not |
|---|---|
| Client-authoritative hits (client sends "I hit zombie X for N") | Trivial damage/points exploit; breaks CLAUDE.md "intent, not results" |
| Projectile (simulated bullets) instead of hitscan | More server cost and network; modern-rifle feel works with hitscan at these ranges |
| Full server rewind in v1 | Extra complexity before we know the miss rate; v1 measures via `claim` (§5) |
| Roblox `Tool` for the gun | Brings Backpack hotbar/unequip semantics the client controls; we hide it anyway in first person |
| Animation assets for reload | Needs uploaded animations (owner rule: in-house, no store assets); procedural CFrame timelines are testable and asset-free |
| Tracers relayed by the shooting client (C→S unreliable) | Server already relays after validation; client-sent FX could be spammed |
| Server-side spread (seeded RNG) | Aim direction is client-owned anyway, so it adds no real security |

## 13. Build order
**W-0 spike** (Studio): viewmodel in Camera at Camera+2; aim recoil carried by default camera; `setZoom` FOV hook; third-person arm pose survives Animate. **W-1** `WeaponConfig`/`WeaponMath`/`WeaponAnim` + Lune tests. **W-2** `DamageService` + `WeaponService` + remotes (debug fire from camera). **W-3** `WeaponController` full feel + HUD hooks. **W-4** `WeaponFx` for others + third-person model + miss-rate logging. **W-5** QA.

## 14. Test plan outline
**Lune:** fire bucket never exceeds RPM over 10 s with bunched timestamps; burst tolerance exact; falloff endpoints; `damageAt` per location; `locationOf` for every R6 part; `reloadResult` (partial reserve, empty reserve, full mag); `validateFireArgs` rejects NaN/inf/non-unit/replayed/gapped ids; spread composition; recoil recovery fraction; `WeaponAnim.sample` at 0, end, past end; §9 table as regression.

**QA exploit list** (attack every row of §4):
1. FireWeapon at 2×, 10×, 100× RPM → accepted ≤ RPM/60·t + 3.
2. NaN / inf / huge components in origin or direction; wrong types (string, table, nil, Instance); extra args.
3. Non-unit direction (length 1000) to extend range or skew ray.
4. Replayed, decreasing, or +1000 `shotId`.
5. Origin 30 studs away, inside a zombie, behind a wall (LOS), at another player.
6. Fire with mag 0; fire during reload; fire while dead; fire before spawn give.
7. Reload spam; reload with full mag; reload with 0 reserve; reload-cancel-by-death then fire.
8. Client sets own `AmmoMag`/`WeaponId` attributes → server ignores (no replication).
9. Fake `claim` ids → only logged.
10. Shoot corpse / other player / own character → no damage, no friendly fire.
11. False positives: 300 ms emulated lag + jitter, 5 min sustained fire → 0 rate rejections (note: `GetNetworkPing` ignores Studio lag; origin slack must still hold).
12. Accepted risks documented: aimbot, no-spread, firing while sprinting via modified client.

**What the owner should feel** (Studio solo, test arena):
- [ ] Click = instant shot: flash, tracer, kick, shell, sound slot — no delay at any ping.
- [ ] Holding fire: steady auto rhythm; gun climbs in a learnable pattern; pulling down controls it; releasing settles back most of the way.
- [ ] Right-click: gun snaps to the sight in ~0.2 s, view zooms, spread nearly gone, mouse slows to match.
- [ ] Walking bobs the gun with your steps; flicking the mouse makes it lag and settle; landing dips it; sprinting lowers it.
- [ ] Pressing fire while sprinting stops the sprint and fires after a short beat; no firing during slide or mantle.
- [ ] Reload: magazine visibly drops, new one goes in, bolt on empty; HUD ammo matches exactly afterwards.
- [ ] Hits show a hit marker; headshots a distinct one; kills a distinct sound slot; zombie ragdolls away from you.
- [ ] R1 zombie dies in ~5 body shots / 3 headshots; feels powerful early.
- [ ] A teammate (2-client test) sees your gun, your flashes and tracers.

## 15. Decisions for owner (D-015)
1. Approve design + modules (`WeaponConfig`, `WeaponMath`, `WeaponAnim` shared; `WeaponService`, `DamageService` server; `WeaponController` client).
2. Lag compensation: v1 measure-only with `claim` (proposed) vs build rewind now.
3. Hit marker: predicted on local hit (proposed, instant) vs server-confirmed only (always correct, ~ping late).
4. Points popup before EconomyService: none (proposed) vs placeholder BO3 values.
5. ADS on KBM: hold (proposed) vs toggle.
6. Update `game-systems.md`: DamageService depends on NPCService only and emits `ZombieDamaged`; WeaponService → DamageService; prototype order gun before RoundService.
7. Small API add to APPROVED `CameraFeelController`: `setZoom()` so FOV has one writer.
8. Third-person gun: welded model + shoulder pose (proposed) vs Roblox `Tool`.
9. Confirm "no firing while sliding" (many modern shooters allow it; trivial to flip).
10. Accept placeholder stats (§8, §9) for the first playtest.

## Revisions

- 2026-12-02 (D-019, owner request): two-slot loadout (rifle + pistol), `SwitchWeapon` remote, interruptible spring switching (`implementation/shared/WeaponSwitch.luau`), holding feel and kick values in `implementation/shared/WeaponFeelConfig.luau`. Player attributes added: `WeaponSlot`, `Slot1Id`, `Slot2Id`; third-person model renamed `Gun_TP` and built per weapon. Server fire validation gains step 6b "switching".
