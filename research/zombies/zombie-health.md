# Zombie health scaling & damage

> Status: DRAFT · Last updated: 2026-12-01 · Agent: bo3-researcher + gsc-analyst
> Overall confidence: base scaling **STRONGLY SUPPORTED**; damage multipliers **UNKNOWN**

## 1. Subject
Base health of a standard zombie per round; how damage and headshots work; what is still unknown (weapon multipliers, damage types).

## 2. Explanation
Every round the game recomputes one shared value, `level.zombie_health`, before spawning begins. It starts at 150 and adds 100 per round up to round 9 (950). From round 10 it grows by 10% per round, with each step truncated to a whole number. If the value would overflow, it keeps the previous value instead of increasing.

Headshot multipliers and per-weapon damage are **not** in these scripts. They are believed to live in weapon asset data (Mod Tools APE/GDT), so they are UNKNOWN for now.

## 3. Evidence
| Claim | Origin | Confidence | Source |
|---|---|---|---|
| Start 150, +100 per round until R9, ×1.1 per round from R10 | [DECOMP] + [COMMUNITY] | STRONGLY SUPPORTED | S01; S22; S23 |
| Each step from R10 adds `int(health × 0.1)` (truncation every round) | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Community tables give slightly higher values from R11 (e.g. R20: 2710 vs our 2701) | [COMMUNITY] | Contradiction — UQ-001 | S23 |
| On overflow, health stays at the previous value (no reset) | [DECOMP] | STRONGLY SUPPORTED | S01 |
| "Health resets to round-1 level around round 200" | [COMMUNITY] | Likely other games; contradicts BO3 code — UQ-003 | S22 |
| Health recomputed at the start of each round's spawning (`ai_calculate_health(level.round_number)`) | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Insta-kill/powerups, special-enemy health multipliers | — | UNKNOWN (not yet researched) | |
| Headshot / limb damage multipliers per weapon | — | UNKNOWN; HYPOTHESIS: weapon asset fields | |
| Damage types used by scripts: `MOD_MELEE`, `MOD_BURNED`, `MOD_GRENADE`, `MOD_GRENADE_SPLASH`, `MOD_UNKNOWN` (and others) | [DECOMP] | STRONGLY SUPPORTED that these exist; full list UNKNOWN | S01 (`_zm_score.gsc`) |
| Hit locations used by scripts: `head`, `helmet`, `neck`, `torso_upper`, `torso_lower` (+ others default) | [DECOMP] | STRONGLY SUPPORTED | S01 |

## 4. Sources and URLs
- S01 https://github.com/ate47/bo3-source @ fe040b1
- S22 Call of Duty Fandom wiki (zombie health) — partial
- S23 gamingreality.com (2011), callofdutyzombies.com "zombie charts" — partial, BO1-era

## 5. Relevant code references
- `scripts/shared/ai/zombie_utility.gsc :: ai_calculate_health(round_number)` — pseudocode:
  ```
  h = 150
  for i in 2..round_number:
      if i >= 10:
          old = h; h = h + int(h * 0.1)
          if h < old: h = old; stop          # overflow guard
      else:
          h = int(h + 100)
  ```
- Defaults: `scripts/zm/_zm.gsc` `set_zombie_var` block (`zombie_health_start` 150, `zombie_health_increase` 100, `zombie_health_increase_multiplier` 0.1).
- Damage entry: `scripts/zm/_zm_spawner.gsc :: zombie_damage` (points on hit; see economy doc). Health subtraction itself happens in engine/actor damage callbacks — not yet traced.

Values (reference model): R1 150 · R5 550 · R9 950 · R10 1045 · R15 1679 · R20 2701 · R30 7000 · R50 47 073 · R100 5 525 295. Growth stops ≈ R162 *if* GSC ints are 32-bit signed (HYPOTHESIS).

## 6. Verified behaviour
None at VERIFIED yet.

## 7. Assumptions
- Standard zombie archetype only; map/special enemies may override.
- GSC integers are 32-bit (HYPOTHESIS, affects only very high rounds).

## 8. Unknowns
- UQ-001 truncation vs community table — confirm by observation.
- UQ-003 high-round behaviour (cap/reset).
- UQ-009 headshot & per-weapon multipliers; where engine applies damage.

## 9. Roblox implementation considerations
1. **BO3:** one shared health value per round, assigned to every zombie at spawn.
2. **Purpose:** steadily require more damage (better weapons/upgrades) over time; exponential growth from R10 forces progression.
3. **Roblox differences:** Humanoid health is a float with default max 100; we can set `MaxHealth`/`Health` to any number, or track health ourselves in the NPC manager (recommended — keeps damage server-side and avoids Humanoid overhead).
4. **Proposal:** `RoundFormulas.zombieHealth(round)` reproducing the integer truncation; NPC health stored server-side; damage pipeline `DamageService` with hit-location multipliers as config (values TBD).
5. **Trade-offs:** Exact BO3 numbers reach millions — fine in Luau (doubles, exact up to 2^53). Since multipliers are unknown, initial weapon balance will be our own design until UQ-009 is answered.
