# Core loop and session length

> Status: DRAFT · Last updated: 2026-12-04 · Author/agent: game-design-researcher
> Overall confidence: HYPOTHESIS (design reasoning on top of [ROBLOX] docs and our own code/docs)

## 1. Subject
How the three loop layers of Stains of Blood work (moment-to-moment, round-to-round, session-to-session), and whether a full
run fits Roblox play sessions. Game-design fundamental, not a BO3 mechanic study.

## 2. Explanation
A wave-survival shooter has three nested loops:
- **Moment-to-moment (seconds):** move, aim, shoot, hear and see the hit, earn Blood, avoid being cornered.
- **Round-to-round (minutes):** spend Blood on guns, doors, perks, box, forge; round number climbs; the break gives a breather.
- **Session-to-session (days):** a reason to come back tomorrow: goals that persist, mastery, friends, new content.

Roblox's own guidance says the core loop should be "a repeatable cycle of satisfying actions and rewards that grows
progressively more challenging", and that games need short-, mid- and long-term goals (S62, S60).

Stains of Blood today has a deep loop 1 and loop 2 (built, mostly unplaytested) and almost no loop 3: only menu settings
persist between visits (D-049). Per-game stats are shown and then reset (D-050).

## 3. Evidence
- Roblox: "The core loop is the fundamental gameplay cycle"; plan short-, mid- and long-term goals; keep enough content
  available in the first session — [ROBLOX] STRONGLY SUPPORTED — S62, S60.
- Roblox: D1 retention and average session time are the first metrics to watch — [ROBLOX] PARTIAL read (search snippet) — S63.
- Our loop 1: movement (D-014/D-018), 16 weapons (D-034/D-039), hit reactions, blood FX, hit-stop (D-020/D-038), combos
  (D-047) — [ROBLOX] code exists; feel UNVERIFIED by a human playtest (progress.md, fun-pack.md "Studio check").
- Our loop 2: wall guns, doors, perks, box, forge, power-ups, special zombies, quest, final boss at round 25 (D-023 … D-046) —
  [ROBLOX] code exists; Zone-7 never played by a human (D-035 "NOT playtested").
- Our loop 3: settings saved (D-049); stats per game only (D-050: "Saved lifetime stats (needs DataStore design, later)") —
  [ROBLOX] VERIFIED by reading decisions.md.
- All 45 sound slots are still empty: `asset-handoff.md` has no uploads; `next-10-steps.md` step 9 still open —
  [ROBLOX] VERIFIED (docs read 2026-12-04). Loop 1 therefore runs silent today.

### Session length to reach the final boss (estimate)
Zombie totals from `tests/reference-model/bo3_formulas.py :: zombie_count_for_round`, hand-calculated (re-run the model
to confirm):
- Solo, rounds 1–24: about **950** zombies; round 25 adds about 80 plus the boss.
- 4 players, rounds 1–24: about **3,150** zombies.
- Breaks: 24 × 10 s = 4 min (RoundConfig.BETWEEN_ROUND_TIME).
- Kill rate per player is UNKNOWN (no playtest). At an assumed 2–3 s per zombie solo, reaching the boss takes roughly
  **35–50 minutes** of uninterrupted play — [HYPOTHESIS], arithmetic on an assumed kill rate.
- A failed run restarts at round 1 (D-022/D-024). There is no save/resume.

## 4. Sources and URLs
S60, S62, S63 (`research/sources/source-registry.md`). Internal: `project-management/decisions.md`, `architecture/fun-pack.md`,
`implementation/shared/RoundConfig.luau`, `implementation/shared/BossConfig.luau` (FINAL_ROUND = 25).

## 5. Relevant code references
- `implementation/shared/RoundConfig.luau` — START_DELAY 5, BETWEEN_ROUND_TIME 10, GAME_OVER_TIME 15.
- `implementation/shared/BossConfig.luau` — FINAL_ROUND 25.
- `implementation/server/EconomyService.luau :: join` — every joiner gets START_POINTS (also mid-game).

## 6. Verified behaviour
- Only settings persist between sessions (decisions.md D-049, D-050).
- No sound asset ids are set (asset-handoff.md empty).

## 7. Assumptions
- Roblox players often play in shorter, interrupted sessions (mobile majority, S68) — [HYPOTHESIS]; no Roblox number for
  genre session length was found.
- Players value seeing the boss; a boss only reachable after ~40 min is seen by few — [HYPOTHESIS].

## 8. Unknowns
- Real kill rate and time per round (needs a measured playtest; HAND-OFF to qa-engineer).
- Benchmark average session time for Roblox wave shooters: UNKNOWN (Roblox shows benchmarks only inside the creator
  dashboard of a published game).

## 9. Roblox implementation considerations
- Loop 1 is the base of everything; ship sound before more systems.
- Offer a shorter "run" (for example a final round chosen at start, or a mid-boss earlier) so one sitting can reach a
  climax. Value changes go through a feel/tuning pass (no `feel-tuning` skill exists yet; use `game-feel`).
- Loop 3 needs a small, ethical persistence layer: lifetime stats, milestones (badges), cosmetic unlocks earned by play.
  Design → `roblox-architect`.
