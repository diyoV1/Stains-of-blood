# Power-up drops (Max Ammo, Insta-Kill, Double Points, Nuke, Carpenter)

> Status: DRAFT · Last updated: 2026-12-03 · Author/agent: main session (owner pre-approved the "fun pack", D-043)
> Overall confidence: STRONGLY SUPPORTED (decompiled scripts, not yet cross-checked with the Mod Tools copy or in game)

## 1. Subject
BO3 (T7) Zombies default power-up drop cycle: when a killed zombie drops a power-up, which one, how long it stays on the
ground, and what the five base power-ups do. Map-specific and Gobblegum-specific power-ups (fire sale, minigun, free perk,
bonus points, the BGB "Power Vacuum" / "Temporal Gift" changes) are out of scope.

## 2. Explanation
The game keeps a running total of every point the team has *earned*. When that total passes a threshold, a flag is raised:
the next zombie killed will drop a power-up. After each raise the threshold moves up by an increment that itself grows by
14 %, so drops get rarer as scores climb. Independently, 3 % of kills drop one anyway. No more than four drops happen per
round. The drop must land inside the playable area, otherwise it is cancelled and does not count.

Which power-up drops comes from a shuffled list that is walked in order and reshuffled when it wraps, skipping any whose
own rule says "not now" (Carpenter only when enough windows are destroyed). A dropped power-up sits for 15 s, then blinks
faster and faster and disappears after 26.5 s in total. Any player who walks into it (64 units) picks it up for the team.

Effects: Max Ammo refills every player's reserve ammo; Insta-Kill makes zombies die to any damage for 30 s; Double Points
doubles every point award for 30 s; Nuke kills every zombie one by one (0.1-0.7 s apart) and pays each player 400;
Carpenter rebuilds every barricade and pays each player 200. Grabbing a running timed power-up resets it to 30 s.

## 3. Evidence
- Drop increment starts at 2000 — [DECOMP] STRONGLY SUPPORTED — S01 `_zm_powerups.gsc :: init` (`zombie_powerup_drop_increment`).
- Max 4 drops per round, counter reset at round start — [DECOMP] STRONGLY SUPPORTED — S01 `init` (`zombie_powerup_drop_max_per_round`), `powerup_round_start`, `powerup_drop`.
- First threshold = players × start score + increment; on crossing: increment × 1.14, threshold = current total + increment, flag raised — [DECOMP] STRONGLY SUPPORTED — S01 `watch_for_drop` (sums `score_total` every 0.5 s).
- A kill drops when `randomint(100) <= 2` (3 %) or the flag is up; the flag is lowered after a successful drop — [DECOMP] STRONGLY SUPPORTED — S01 `powerup_drop`.
- Drops outside a `player_volume` are deleted and not counted — [DECOMP] STRONGLY SUPPORTED — S01 `powerup_drop`.
- Shuffled bag, reshuffled on wrap; ids whose `func_should_drop_with_regular_powerups` is false are skipped — [DECOMP] STRONGLY SUPPORTED — S01 `randomize_powerups`, `get_next_powerup`, `get_valid_powerup`.
- On the ground: 15 s, then 40 blinks (15 × 0.5 s, 10 × 0.25 s, 15 × 0.1 s) = 26.5 s — [DECOMP] STRONGLY SUPPORTED — S01 `powerup_timeout`.
- Grab range: squared distance 4096 (64 units) — [DECOMP] STRONGLY SUPPORTED — S01 `powerup_grab`. Players in last stand cannot grab by default — same function.
- The pickup spawns 40 units above the drop point — [DECOMP] STRONGLY SUPPORTED — S01 `powerup_drop`.
- Double Points and Insta-Kill last 30 s; grabbing again while running sets the timer back to 30 — [DECOMP] STRONGLY SUPPORTED — S01 `init`, `double_points_powerup`; `_zm_powerup_double_points.gsc`, `_zm_powerup_insta_kill.gsc`.
- Double Points sets `zombie_point_scalar` to 2; `player_add_points` multiplies EVERY event's points by it (kills, damage, carpenter, nuke, …) — [DECOMP] STRONGLY SUPPORTED — `_zm_score.gsc :: player_add_points`, `get_points_multiplier`; `_zm_powerup_double_points.gsc`.
- Nuke: 0.5 s after the flash, kills zombies one by one with `randomfloatrange(0.1, 0.7)` waits, then 400 points to every player on the team — [DECOMP] STRONGLY SUPPORTED — `_zm_powerup_nuke.gsc :: nuke_powerup`.
- Max Ammo gives max stock (`givemaxammo`) for each primary weapon — [DECOMP] STRONGLY SUPPORTED — `_zm_powerup_full_ammo.gsc :: full_ammo_powerup`. Clip refill: UNKNOWN (engine function behaviour).
- Carpenter: 200 points each, drops only with ≥ 5 destroyed windows — [DECOMP] STRONGLY SUPPORTED — see `research/zombies/barricades.md`.
- All five base power-ups use `func_should_always_drop` (except Carpenter's own rule) — [DECOMP] STRONGLY SUPPORTED — `add_zombie_powerup` calls in each `_zm_powerup_*.gsc`.

## 4. Sources and URLs
- S01 ate47/bo3-source @ `fe040b1` — https://github.com/ate47/bo3-source — fetched 2026-12-03 as single raw files into the
  git-ignored `ext/bo3-source/`: `scripts/zm/_zm_powerups.gsc`, `_zm_powerup_double_points.gsc`, `_zm_powerup_insta_kill.gsc`,
  `_zm_powerup_nuke.gsc`, `_zm_powerup_full_ammo.gsc`, `_zm_score.gsc`.
- Not yet cross-checked against the official Mod Tools copy (`share/raw/scripts/zm/`), so nothing here is VERIFIED.

## 5. Relevant code references
- `scripts/zm/_zm_powerups.gsc` :: `init`, `watch_for_drop`, `powerup_round_start`, `powerup_drop`, `randomize_powerups`,
  `get_next_powerup`, `get_valid_powerup`, `powerup_grab`, `powerup_timeout`, `double_points_powerup`.
- `scripts/zm/_zm_score.gsc` :: `player_add_points`, `get_points_multiplier`.
- `scripts/zm/_zm_powerup_nuke.gsc` :: `nuke_powerup`; `_zm_powerup_full_ammo.gsc` :: `full_ammo_powerup`.

Pseudocode (our words):
```
every 0.5 s: total = sum of players' earned score
  if total > threshold: increment *= 1.14; threshold = total + increment; dropFlag = true
on zombie death (drop point):
  if dropsThisRound >= 4: return
  r = randomInt(0..99)
  if r > 2 and not dropFlag: return
  spawn pickup; if not inside playable area: delete, return
  dropsThisRound += 1; dropFlag = false
```

## 6. Verified behaviour
None yet (all [DECOMP]).

## 7. Assumptions
- `score_total` counts points earned, never lowered by spending — HYPOTHESIS (name and use suggest it; the increment site was
  not traced). Our build counts every positive point change.
- Kills that no player made (Nuke, hazards, our exploding zombies) do not drop — HYPOTHESIS (`zombie_death_event` drop
  conditions not traced).
- Bosses ignore Insta-Kill — HYPOTHESIS.

## 8. Unknowns
- UQ-033: distance conversion for the 64-unit grab radius and 40-unit hover (depends on D-002 `UNITS_TO_STUDS`).
- Where `powerup_drop` is called from on zombie death and which deaths are excluded (not traced).
- Whether Max Ammo also refills the magazine (engine `givemaxammo`).

## 9. Roblox implementation considerations
- Server-only: `PowerupService` owns flags, timers and pickups; clients only see a glowing part and HUD timers read from
  `GameState` attributes. Rules are pure in `PowerupLogic` (Lune tests).
- "Playable area" = inside any `ZoneVolume` marker part.
- Point scalar and insta-kill are hooks (`EconomyService.setPointScalar`, `DamageService.setDamageModifier`) so neither
  service depends on power-ups.
- Names follow `architecture/roblox-mapping.md`: Resupply / Deathtouch / Bounty / Purge / Rebuild.
