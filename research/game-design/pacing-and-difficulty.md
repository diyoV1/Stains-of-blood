# Pacing and difficulty curve

> Status: DRAFT · Last updated: 2026-12-04 · Author/agent: game-design-researcher
> Overall confidence: HYPOTHESIS for our proposals; STRONGLY SUPPORTED for the Left 4 Dead description (slide text read)

## 1. Subject
Tension and release, spikes and plateaus, fail states and comebacks in a round-based co-op shooter, and how Stains of
Blood's current curve compares.

## 2. Explanation
Good horde games alternate pressure and relief. The best-documented example is Valve's Left 4 Dead "AI Director": it
tracks how stressed each survivor is and changes **how often** threats come (frequency), not how strong they are
(amplitude), so peaks are reliable without overwhelming the team (S70).

Round-based Zombies already has a built-in rhythm: a round ramps up as the budget spawns, the last zombie sprints, then a
10 s break. Difficulty rises every round through count, health and speed (our `RoundFormulas`, from BO3 research).
What it lacks by design is a *within-round* relax beat and any response to how the team is doing.

## 3. Evidence
- L4D Director: per-survivor "intensity" rises on taking damage, being incapacitated, being pushed off ledges, and when
  nearby Infected die; it decays over time but not while being attacked — [COMMUNITY] STRONGLY SUPPORTED — S70 (text
  mirror of Booth's GDC 2009 slides).
- L4D states: Build Up (full population until intensity peaks) → Sustain Peak "3-5 seconds" → Peak Fade (minimal
  population) → Relax 30–45 s, then Build Up again; boss encounters are outside this system — [COMMUNITY] STRONGLY
  SUPPORTED — S70.
- Stated purpose: reliable peaks without overwhelming; varies frequency not difficulty; peaks differ between runs —
  [COMMUNITY] STRONGLY SUPPORTED — S70.
- Coverage that the Director gives struggling players fewer infected and more health items — [COMMUNITY] HYPOTHESIS
  (secondary article snippet only, not in the slides read) — S70 search results.
- Our curve: BO3 count/health/speed formulas unchanged; specials from R3 (6 % rising to 30 %); final boss at R25; 10 s
  breaks — [ROBLOX] VERIFIED from decisions D-022, D-040, D-044 and RoundConfig.
- No playtest data exists on time per round, deaths or where runs end — [ROBLOX] VERIFIED (no `tests/reports/playtest-*`).

## 4. Sources and URLs
S70 https://www.readkong.com/page/the-ai-systems-of-left-4-dead-michael-booth-valve-9664541 (original Valve PDF
https://cdn.fastly.steamstatic.com/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf could not be text-extracted).
S71 (co-op design talk, inaccessible). Internal: decisions.md, `research/zombies/round-management.md`.

## 5. Relevant code references
- `implementation/shared/RoundFormulas.luau` (count, health, spawn delay, speed).
- `implementation/shared/ZombieVariantConfig.luau` (special rates).
- `implementation/shared/RoundConfig.luau` (break 10 s).

## 6. Verified behaviour
None for feel: nothing here has been measured in a playtest.

## 7. Assumptions
- BO3's curve is a good starting point but was tuned for a console audience with long sessions — [HYPOTHESIS].
- Rounds 1–4 are slow on purpose in BO3 (few zombies, walkers). For a Roblox first impression this may be too slow:
  round 1 solo is 6 walkers (reference model) — [HYPOTHESIS]; measure "time to first fun".
- Rounds ~15–25 may become a grind (≈40–80 zombies each solo, more health) with little new content — [HYPOTHESIS].

## 8. Unknowns
- Time per round, damage taken per round, where solo and 4-player runs end (needs qa-engineer playtest plan).
- How BO3 itself handles within-round lulls, if at all (HAND-OFF to bo3-researcher, optional).

## 9. Roblox implementation considerations
- Do **not** add a hidden rubber-band first; measure. If mid rounds drag, cheapest levers (all tunables): short "quiet"
  beat at round start, music/stinger on round start and last zombie, round-start horde burst, caps on round length.
- A light intensity signal (damage taken recently, downs) could later gate special-zombie spawns or power-up luck,
  frequency only, never hidden damage changes — [HYPOTHESIS], design → `roblox-architect`, values → `game-feel` flow.
- Difficulty modes (Normal / Hard) are a common, transparent alternative to hidden adaptation (seen on a competitor page,
  see competitors doc).
