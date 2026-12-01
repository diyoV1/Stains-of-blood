# Points & economy

> Status: DRAFT · Last updated: 2026-12-01 · Agent: bo3-researcher + gsc-analyst
> Overall confidence: scoring rules **STRONGLY SUPPORTED**; purchase prices **UNKNOWN** (map data)

## 1. Subject
How players earn and lose points (hits, kills, headshots, melee, barricade repairs, penalties) and how purchases are checked.

## 2. Explanation
- **Start:** 500 points each (players 1–4). A table entry gives 3000 for players 5–8, which normal games don't reach.
- **Hit:** every damaging hit on a zombie gives 10 points (both the normal and the "light" hit event are 10). A separate aim-down-sights hit event computes `int(10 × 1.25)` = 12 before the round-up-to-10 step; whether that becomes 20 depends on the exact rounding helper (UQ-013), and when that event fires is not yet traced.
- **Kill:** 50 base + location bonus: head/helmet +50, neck +20, torso +10, other +0. Melee kill bonus +80 instead. Burn kill +10.
- **Multiplier:** a per-team point scalar (normally 1, 2 during double points) multiplies the result, after rounding up to a multiple of 10.
- **Barricades:** each board repaired gives its cost in points, until a per-round cap of `min(50 × round, 500)` is reached.
- **Penalties:** going down costs 5% of your points (rounded to 10). If a player dies without revive, each *other* player loses 10%.
- **Points are individual** (team points are always 0 in the default code).
- **Purchases:** allowed if points ≥ cost (or a specific GobbleGum makes it free).

Points for the killing blow (kill event only; the 10 points per earlier hit come on top): body 50, torso 60, neck 70, head 100, melee 130.

## 3. Evidence
| Claim | Origin | Confidence | Source |
|---|---|---|---|
| Start 500 (players 1–4), 3000 (5–8) | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm.gsc :: init_player_levelvars` |
| Hit: `damage` and `damage_light` both 10; `damage_ads` = int(10 × 1.25) | [DECOMP] | STRONGLY SUPPORTED | S01 defaults + `_zm_score.gsc` |
| Hit points granted per damaging hit unless the zombie is flagged `no_damage_points`, attacker can't score, or the weapon is a riot shield | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_spawner.gsc :: zombie_damage` |
| Kill base 50 for 1–4 players (separate vars per count, all 50) | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Bonus head/helmet 50, neck 20, torso_upper/lower 10, melee 80, burn 10 | [DECOMP] | STRONGLY SUPPORTED | S01 `player_add_points_kill_bonus` |
| Result = scalar × round-up-to-10(points) | [DECOMP] | STRONGLY SUPPORTED (exact helper semantics HYPOTHESIS, UQ-013) | S01 |
| Team points 0 by default | [DECOMP] | STRONGLY SUPPORTED | S01 `get_zombie_death_team_points` |
| Barricade reward per board = board cost; capped per round at min(50 × round, 500) per player (`rebuild_barrier_reward` accumulates) | [DECOMP] | STRONGLY SUPPORTED; board cost value UNKNOWN (UQ-012) | S01 `_zm_blockers.gsc`, `_zm.gsc` |
| Down penalty 5%; no-revive penalty 10% to teammates; died penalty 0% | [DECOMP] | STRONGLY SUPPORTED | S01 |
| Point split mechanic (`point_split_receiver`) on kills | [DECOMP] | STRONGLY SUPPORTED exists; when used UNKNOWN | S01 |
| Wall-buy, door, perk, box prices | — | UNKNOWN — per map/asset data | |

## 4. Sources and URLs
- S01 https://github.com/ate47/bo3-source @ fe040b1

## 5. Relevant code references
- `scripts/zm/_zm_score.gsc :: player_add_points(event, mod, hit_location, ...)`, `player_add_points_kill_bonus`, `get_points_multiplier`, `player_reduce_points`, `can_player_purchase`, `add_to_player_score`.
- `scripts/zm/_zm_spawner.gsc :: zombie_damage` — hit points.
- `scripts/zm/_zm_blockers.gsc :: handle_post_board_repair_rewards`.
- `scripts/zm/_zm.gsc` — defaults block and per-round barricade cap.
- Hooks: `level.a_func_score_events[event]`, `level.player_score_override`, `level.team_score_override`.

## 6. Verified behaviour
None at VERIFIED yet.

## 7. Assumptions
- Standard zombies, no powerups active, default map.

## 8. Unknowns
- UQ-012 board repair cost value.
- UQ-013 exact `round_up_score` semantics (affects ADS hit: 12 → 20?).
- UQ-014 purchase prices (we will set our own anyway).

## 9. Roblox implementation considerations
1. **BO3:** server-side `self.score` per player, events routed through one function with a switch.
2. **Purpose:** reward engagement (hits) more than efficiency, encouraging "training" and knife play; penalties make downs costly.
3. **Roblox differences:** we must defend against exploiters faking hits; points must only change from server-validated events.
4. **Proposal:** `EconomyService` (server) with `award(player, event, context)` and `trySpend(player, cost)`; event table mirroring BO3; points replicated via a player attribute or leaderstats.
5. **Trade-offs:** exact BO3 point values are cheap to copy and well-understood by players; prices will be our own (no map data, and we use original items).
