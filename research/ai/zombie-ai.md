# Zombie AI behaviour

> Status: DRAFT · Last updated: 2026-12-04 · Agent: bo3-researcher (+ gsc-analyst earlier reads)
> Overall confidence: targeting / repathing / speed tiers / last-zombie rule / melee range / failsafes **STRONGLY SUPPORTED**; animation timing, cooldowns, melee damage **UNKNOWN**

## 1. Subject
How a standard BO3 (T7) zombie picks a target, repaths, chooses walk/run/sprint, decides to melee, handles barricades, unreachable players, stuck situations, crawlers, the last zombie of a round and the solo self-revive. Default behaviour from the shared zombies scripts; maps can override most of it through `level.*` hooks.

## 2. Explanation
BO3 zombies are engine **actors** driven by a **behaviour tree** (BT) plus an **animation state machine (ASM)**. Scripts register conditions, actions and "services"; the engine's tree calls them. Navigation uses the engine navmesh; scripts only set goals.

- **Spawning in:** a window zombie goes to its barricade, tears boards one at a time (or attacks through), then climbs in. Risers come out of the ground. (Barricade details: `research/zombies/barricades.md`.)
- **Target:** the "find flesh" service picks the **closest valid player** in straight-line distance, skipping players on the zombie's temporary ignore list. **Downed players are not valid targets**, nor spectators. A point of interest (distraction item) overrides players. If nothing is valid, the zombie stands where it is.
- **Repathing:** when it has an enemy, the zombie re-sets its goal to the player's last valid (navmesh) position **every 0.5-1.0 s (random each time)**, and immediately when it is within 240 units of the player or within 72 units of its current path goal. An optional "zigzag" mode (off unless a map turns it on, see UQ-035) inserts a random detour point 240-480 units along the path, within 96 units of it, when the player is more than 240 units away.
- **Unreachable player (co-op):** if the path to its favourite enemy fails, the zombie adds that player to its ignore list and retargets; ignored players are forgiven after about 3 find-flesh passes. If every valid player is ignored it walks along the target's **breadcrumbs** (recent positions) instead.
- **Speed:** at spawn each zombie rolls an integer in `[S, S+35)`: ≤35 walk, ≤70 run, else sprint. `S` = 1 in round 1, otherwise (round just completed) × 4. So round 1 is all walkers, a few runners appear from round 2, round 10 is all runners, the first rolled sprinters appear at round 11, and from round 19 every zombie sprints (table in §5).
- **Last zombie (rounds 4-9 only):** once 4 or fewer zombies remain **to spawn**, the game checks every 0.5 s; whenever exactly **one** round enemy is alive, that one zombie is switched to sprint. Not the whole horde.
- **Melee:** allowed when the enemy is within 64 units and within ±60° of the zombie's facing. Damage is applied by the engine on an animation event (`melee()` with the zombie's melee weapon), so damage and cadence are asset data (UNKNOWN).
- **Anti-hug failsafe:** if a zombie keeps touching its player target for 5 s while having moved less than 60 units, the player takes lethal damage (downed). The health perk blocks this.
- **Stuck failsafe:** every 30 s (crawlers +10 s) each zombie is checked; if it fell below the world or moved less than 24 units since the last check, it is **killed** (not teleported) and, by default, its slot is put back into the round budget so a replacement spawns 0.1 s later. Zombies that tore a board in the last 8 s are skipped.
- **Crawlers:** explosive/projectile damage that lands closest to a leg joint removes that leg (25 % chance both) and the zombie keeps fighting as a crawler (low stance). Map flags can forbid crawlers. Crawlers are not re-queued by the stuck failsafe.
- **Solo self-revive:** when a solo player with the revive perk goes down, a 10 s self-revive starts and every zombie switches to a "move away" behaviour toward points 480-960 units from the player until it ends.

## 3. Evidence
All [DECOMP] = S01 `ate47/bo3-source` @ `fe040b1`, files re-fetched and read 2026-12-04 unless noted. Max STRONGLY SUPPORTED by policy.

| Claim | Origin | Confidence | Source |
|---|---|---|---|
| BT + ASM with script-registered services/conditions/actions (`zombieFindFleshService`, etc.) | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_behavior.gsc :: initzmbehaviorsandasm` |
| Target = closest valid player, straight line, minus ignore list; designated-target override; map hook `closest_player_override` | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_utility.gsc :: get_closest_valid_player`, `zombiefindflesh` |
| Valid player excludes dead, spectator, intermission, **last stand (downed)**, and (optionally) `ignoreme` | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_utility.gsc :: is_player_valid` |
| Point of interest overrides target; no target → goal = own position | [DECOMP] | STRONGLY SUPPORTED | S01 `zombiefindflesh` |
| Script vs engine ("code") target selection switched by dvar `scr_zm_use_code_enemy_selection`, script default argument 0 | [DECOMP] | STRONGLY SUPPORTED that the dvar exists; retail value UNKNOWN (UQ-010) | S01 `zombiefindflesh` |
| Find-flesh call rate is set by the BT asset, not script | [DECOMP] + [HYPOTHESIS] | HYPOTHESIS (UQ-036) | S01 registers it as a BT service |
| Chase goal radius 30 (find flesh); spawn-time goal radius 32 | [DECOMP] | STRONGLY SUPPORTED | S01 `zombiefindflesh`, `_zm_spawner.gsc :: zombie_spawn_init` |
| Repath when `nextgoalupdate` passed (re-armed to now + random 500-1000 ms), or enemy within 240 units, or within 72 units of the path goal; goal = enemy `last_valid_position` | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_behavior.gsc :: zombieupdategoal` |
| Zigzag constants: activation 240, deviation 240-480, ring radius 0-96; only if `level.do_randomized_zigzag_path` is set (not set in the core scripts read) | [DECOMP] | STRONGLY SUPPORTED (constants); default ON/OFF UNKNOWN (UQ-035) | S01 `_zm_behavior.gsc :: init`, `zombieupdategoal` |
| Bad path → favourite enemy added to ignore list; when all valid players ignored → breadcrumb chase (20 % random crumb pick); ignore entries cleared after counter > 3 | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_spawner.gsc :: zombie_pathing`, `zombie_pathing_get_breadcrumb`; `zombiefindflesh` |
| Speed roll `randomintrange(S, S+35)`; ≤35 walk, ≤70 run, else sprint; `S` = round × 4 (×2 on easy) set at round end before the round number increments; `S` = 1 at round 1 | [DECOMP] | STRONGLY SUPPORTED | S01 `zombie_utility.gsc :: set_run_speed`; `_zm.gsc :: init_levelvars`, `round_think` |
| `level.zombie_force_run` can force the next N spawns to "run" (map hook) | [DECOMP] | STRONGLY SUPPORTED | S01 `set_run_speed` |
| Last-zombie speed-up: started each round when round < 10, returns at round ≤ 3; waits (3 s polls) until `zombie_total` ≤ 4; then every 0.5 s, if exactly one round enemy is alive, that zombie gets the sprint run cycle (map hook `level.zombie_speed_up` replaces it) | [DECOMP] | STRONGLY SUPPORTED (re-read 2026-12-04, resolves UQ-027) | S01 `zombie_utility.gsc :: zombie_speed_up`; `_zm.gsc :: round_spawning` |
| Melee condition: distance² ≤ 4096 (64 units), \|yaw\| ≤ 60°, has enemy, no POI override, not marked for death, not `ignoremelee` | [DECOMP] | STRONGLY SUPPORTED | S01 `shared/ai/zombie.gsc :: zombieshouldmeleecondition` |
| Melee hit applied on notetrack via engine `melee()`; damage from the melee weapon asset (`meleeweapon.meleedamage` is used for AI targets) | [DECOMP] | STRONGLY SUPPORTED (mechanism); amount UNKNOWN (UQ-011/UQ-017) | S01 `zombie.gsc :: zombienotetrackmeleefire` |
| Player base health 100 | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm.gsc` `player_base_health` |
| Anti-hug: every 0.5 s; touching enemy → wait 5 s; still touching, target not downed, moved < 60 units (dist² < 3600), no health perk → damage = target health + 1000 | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_spawner.gsc :: zombie_damage_failsafe` |
| Stuck failsafe: every 30 s (`level.failsafe_waittime`), +10 s if crawler; skip if board torn < 8 s ago; below z −1000 or moved < 24 units → killed; budget +1 if `put_timed_out_zombies_back_in_queue` (set to 1 by default) and not a special round (crawlers / nuked / ignoreall not re-queued on the "not moved" branch) | [DECOMP] | STRONGLY SUPPORTED | S01 `zombie_utility.gsc :: round_spawn_failsafe`; `_zm.gsc` init |
| Crawler: explosive/projectile hit with location "none" closest to a hip/knee/ankle tag gibs that leg (+25 % other leg), sets `missinglegs`; crouch stance, collision height 24; `nocrawler` blocks it | [DECOMP] | STRONGLY SUPPORTED | S01 `zombie_utility.gsc :: zombie_gib_on_damage`, `derive_damage_refs` |
| Leg hits from bullets only gib on the killing blow (health ≤ 0) | [DECOMP] | STRONGLY SUPPORTED | S01 `zombie_gib_on_damage` |
| Crawler health is reduced to 10 % | [DECOMP] | HYPOTHESIS — the decompiled line scales a local copy, not the zombie (likely artefact or dead code, UQ-037) | S01 `zombie_gib_on_damage` |
| `zombie_should_gib` damage-type switch returns false for every listed type in the dump (bullet branch missing) | [DECOMP] | HYPOTHESIS: decompiler artefact (UQ-037) | S01 |
| Solo self-revive with revive perk: 10 s (`solo_revive_time`), zombies "move away" to navmesh points 480-960 units from the player while `level.wait_and_revive` is set | [DECOMP] | STRONGLY SUPPORTED (answers UQ-029) | S01 `_zm.gsc :: wait_and_revive`, `player_damage_override`; `_zm_behavior.gsc :: zombieshouldmoveawaycondition` |
| Each zombie: 50 % arms-up/arms-down variant, 25 % `canstumble` | [DECOMP] | STRONGLY SUPPORTED | S01 `zombie_spawn_init` |
| Barricade behaviours (tear, reach through, taunt, enter) | [DECOMP] | STRONGLY SUPPORTED; timings UNKNOWN (UQ-021) | see `research/zombies/barricades.md` |
| Dogs pick the least-hunted valid player | [DECOMP] | STRONGLY SUPPORTED | see `research/zombies/dog-rounds.md` |

## 4. Sources and URLs
- S01 https://github.com/ate47/bo3-source @ `fe040b1` — raw files re-fetched 2026-12-04 into git-ignored `ext/bo3-source/`: `scripts/zm/_zm.gsc`, `_zm_behavior.gsc`, `_zm_spawner.gsc`, `_zm_utility.gsc`, `_zm_ai_dogs.gsc`, `_zm_zonemgr.gsc`, `_zm_blockers.gsc`, `scripts/shared/ai/zombie.gsc`, `zombie_utility.gsc`. Not copied into the repo.
- S02 Mod Tools copy — NOT YET CHECKED (needed for VERIFIED).

## 5. Relevant code references
- `scripts/zm/_zm_behavior.gsc :: init` (zigzag constants), `zombiefindflesh`, `zombieupdategoal`, `zombieshouldmoveawaycondition`, `zombiemoveaway`
- `scripts/zm/_zm_utility.gsc :: get_closest_valid_player`, `is_player_valid`, `get_zombie_point_of_interest`
- `scripts/zm/_zm_spawner.gsc :: zombie_spawn_init`, `zombie_pathing`, `zombie_pathing_get_breadcrumb`, `zombie_damage_failsafe`
- `scripts/shared/ai/zombie.gsc :: zombieshouldmeleecondition`, `zombienotetrackmeleefire`
- `scripts/shared/ai/zombie_utility.gsc :: set_run_speed`, `set_zombie_run_cycle`, `zombie_speed_up`, `round_spawn_failsafe`, `zombie_gib_on_damage`, `derive_damage_refs`, `makezombiecrawler`
- `scripts/zm/_zm.gsc :: wait_and_revive`, `round_spawning` (starts `zombie_speed_up`)

Pseudocode (our words):
```
repath (each find-flesh pass, has enemy):
  if now >= nextGoalUpdate or dist(enemy) <= 240 or dist(pathGoal) < 72:
      setGoal(enemy.lastValidPosition)
      [optional zigzag]
      nextGoalUpdate = now + random(500..999) ms

last zombie (rounds 4..9):
  wait until toSpawn <= 4          # polled every 3 s
  every 0.5 s while alive > 0 or toSpawn > 0:
      if alive == 1 and that zombie is not sprinting: set it to sprint
```

Speed mix (roll range while round R is played):

| Round | Roll range | Mix |
|---|---|---|
| 1 | 1-35 | all walk |
| 2 | 4-38 | ~91 % walk, ~9 % run |
| 3 | 8-42 | ~80 % walk, ~20 % run |
| 5 | 16-50 | ~57 % walk, ~43 % run |
| 10 | 36-70 | all run |
| 11 | 40-74 | ~89 % run, ~11 % sprint |
| 15 | 56-90 | ~43 % run, ~57 % sprint |
| 19+ | ≥ 72 | all sprint |

(Percentages are our arithmetic over the integer range; first sprinters are possible at round 11, not earlier, apart from the last-zombie rule in rounds 4-9.)

## 6. Verified behaviour
None at VERIFIED (no Mod Tools cross-check or in-game observation yet).

## 7. Assumptions
- GSC `randomintrange(a, b)` returns a..b-1 (consistent with every other use in the dump; [COMMUNITY] knowledge, not re-proven here).
- Map overrides are not active (stock template behaviour).
- 64 / 240 / 72 / 24 / 60 units are BO3 world units; conversion is pending UQ-006 / D-002.

## 8. Unknowns
- UQ-010 retail target-selection path (script vs engine).
- UQ-011 / UQ-017 melee damage, windup, cooldown (asset/animation data).
- UQ-021 tear time; UQ-020 attack slots per window.
- UQ-035 is zigzag pathing on in stock maps?
- UQ-036 find-flesh service tick rate (BT asset).
- UQ-037 crawler health reduction and bullet gibbing (decompiler artefacts?).
- UQ-006 units.

## 9. Roblox implementation considerations
1. **BO3:** engine actors + BT services + navmesh; scripts supply target choice, goal refresh, failsafes.
2. **Purpose:** relentless, readable pursuit; walkers early so new players learn; a ramp to all-sprint by R19; one fast last zombie in R4-9 so rounds end crisply; failsafes keep rounds from stalling and stop players from "hugging" zombies to block them.
3. **Roblox differences:** no BT engine; `PathfindingService` is per-agent and costly; Humanoid `MoveTo` instead of navmesh steering; no notetracks (use animation markers or timers).
4. **Comparison with our implementation (read 2026-12-04, no code edited):**

| # | Area | BO3 (evidence above) | Ours | Gap / recommendation | Fun impact |
|---|---|---|---|---|---|
| A1 | Last-zombie sprint | Only when exactly 1 zombie alive and ≤4 left to spawn, R4-9 | `ZombieAIService.runTick` + `ZombieAILogic.shouldForceSprint`: **every living zombie** sprints once ≤4 remain to spawn (sticky) | Change to "alive == 1" check (keep ≤4 gate). Today the end of R4-9 turns up to 24 walkers into sprinters at once: a difficulty spike BO3 does not have. Config comment calls it HYPOTHESIS; now STRONGLY SUPPORTED | High |
| A2 | Round-start pacing | 2.5 s before spawning starts (8.25 s first round) after the round number changes; see round-management.md | `RoundService.runGame` calls `SpawnService.startRound` immediately | Add a pre-spawn beat (round banner + stinger) | Medium-high |
| A3 | Crawlers | Explosive leg hits create crawlers; failsafe treats them specially | None (no crawler state) | Add crawler state for explosives (grenades/launchers): slower, low hitbox. Classic "keep a crawler" tactic for buying between rounds | Medium |
| A4 | Anti-hug failsafe | Touching target 5 s without moving → player downed (unless health perk) | None | Optional; only matters if players can body-block zombies in corners. Low priority, but closes an exploit | Low-medium |
| A5 | Stuck handling | Check every 30 s, < 24 units → kill + re-queue 0.1 s; skip 8 s after board tear | 3 s repath, 12 s despawn + credit (`Config.ZOMBIE_STUCK_*`) | Ours is more aggressive, which suits Roblox pathing. Keep, but add the "tore a board recently" skip and never despawn a zombie that is in view/near players (silent vanishing reads as a bug). Reported stuck zombies (next-steps #13) are a map/pathing issue, not a rule gap | Medium |
| A6 | Repath cadence | Random 0.5-1.0 s per zombie; immediate within 240 units | Fixed 1.0 s staggered grid + direct steering with line of sight | Close enough. Consider 0.5-1.0 s jitter (cheap) and repath immediately at close range (we already steer directly) | Low |
| A7 | Unreachable target | Ignore list → retarget → breadcrumbs | Nearest player each tick, no reachability memory | In co-op, a player on an unreachable ledge freezes zombies near them. Add: if path fails for player X, ignore X for ~3 passes and chase the next nearest | Medium (co-op) |
| A8 | Downed players | Not targets | Not targets (`gatherTargets` keeps only LifeState Alive) | Parity | — |
| A9 | Solo self-revive | 10 s; zombies retreat to 480-960 units away | `PerkConfig.SELF_REVIVE_TIME = 5` (HYPOTHESIS); zombies just lose their target and stand | Owner choice: 10 s is the BO3 value; add a "retreat" goal so getting up is not an instant re-down. Design call for roblox-architect | Medium (solo) |
| A10 | Melee | 64 units, ±60° cone, damage = asset (UNKNOWN) | 4.5 studs, no cone, 0.5 s windup, 1.5 s cooldown, 25 dmg (UNKNOWN placeholders) | No BO3 numbers to copy; tune by playtest (time-to-down) | Medium |
| A11 | Speed tiers | Roll table above | `RoundFormulas.rollSpeedTier` matches | Parity. Note D-044 Sprinter variant appears from R3 (always sprints): this front-loads sprinters ~8 rounds before BO3 would | Design note |
| A12 | Zigzag | Optional (default unknown) | None | Skip until UQ-035 answered | Low |

5. **Trade-offs:** exact BO3 crowd feel needs many agents; our alive cap and pathing budget (D-005) stay the binding constraints. The rule fixes above (A1, A2, A7) are cheap and do not raise path load.
