# Special rounds: dog rounds

> Status: DRAFT · Last updated: 2026-12-04 · Agent: bo3-researcher
> Overall confidence: scheduling / counts / spawn pacing **STRONGLY SUPPORTED**; effective dog health **HYPOTHESIS** (UQ-034)

## 1. Subject
How the shared BO3 dog-round module schedules and runs a special round of fast dog enemies. It is **opt-in per map** (a map must call `enable_dog_rounds`); many BO3 maps use other special enemies instead. We study it as the template for a "special round" mechanic, not to copy dogs.

## 2. Explanation
When a map enables dog rounds, the first one comes 4-6 rounds after the start round (rounds 5-7 in a normal game), then every 4 or 5 rounds. A dog round replaces the normal spawn and wait functions for that round:
- A start sound/announcer, then 7 s of build-up before the first dog.
- Budget = players × 6 for the first two dog rounds, players × 8 afterwards.
- At most 2 dogs alive per valid (standing) player, plus the normal 24 cap.
- Dogs spawn quicker as the round goes on: wait = (3 / 2.5 / 2 / 1.5 s for dog round 1/2/3/4+) − (dogs spawned / budget), never below 0.05 s.
- Each dog targets the **least-hunted** valid player, which spreads dogs across the team.
- Dog health steps by dog-round number: 400, 900, 1300, 1600 (cap); the script then multiplies by a dvar that it sets to 4.0 by default (see UQ-034).
- The last dog drops a guaranteed **Max Ammo** power-up. A short aftermath (about 8 s) and a 7 s wait follow before the normal break.
- The round counts as a normal round for the round number; normal zombie rounds resume afterwards.

## 3. Evidence
All [DECOMP] = S01 `scripts/zm/_zm_ai_dogs.gsc` @ `fe040b1`, read 2026-12-04.

| Claim | Origin | Confidence | Source |
|---|---|---|---|
| Opt-in: `dog_rounds_enabled = 0` at init; `enable_dog_rounds` starts the tracker | [DECOMP] | STRONGLY SUPPORTED | S01 `init`, `enable_dog_rounds` |
| First dog round = round + `randomintrange(4, 7)`; next = round + `randomintrange(4, 6)` | [DECOMP] | STRONGLY SUPPORTED (exclusive upper bound assumed → +4..6, then +4..5) | S01 `dog_round_tracker` |
| Swaps `round_spawn_func` / `round_wait_func` for that round; sets flags `dog_round`, `special_round`; `ai_meleeRange` 100 during the round | [DECOMP] | STRONGLY SUPPORTED | S01 `dog_round_tracker`, `dog_round_start`, `dog_round_stop` |
| Budget players×6 (dog rounds 1-2), players×8 (3+) | [DECOMP] | STRONGLY SUPPORTED | S01 `dog_round_spawning` |
| 1 s + 6 s before spawning starts | [DECOMP] | STRONGLY SUPPORTED | S01 `dog_round_spawning` |
| Alive limit: dogs alive < 2 × valid players (re-checked every 2 s), and < 24 | [DECOMP] | STRONGLY SUPPORTED | S01 `dog_round_spawning` |
| Spawn wait (3/2.5/2/1.5) − count/max, min 0.05 s | [DECOMP] | STRONGLY SUPPORTED | S01 `waiting_for_next_dog_spawn` |
| Target = least-hunted valid player | [DECOMP] | STRONGLY SUPPORTED | S01 `get_favorite_enemy` |
| Base dog health 400 / 900 / 1300 / 1600 by dog-round count, capped 1600 | [DECOMP] | STRONGLY SUPPORTED | S01 `dog_health_increase` |
| Effective health = base × `scr_dog_health_walk_multiplier`, which init sets to "4.0" when empty | [DECOMP] | HYPOTHESIS that this ×4 applies in retail (UQ-034); community sources commonly quote the base values only (not read in full) | S01 `init`, `dog_init` |
| Last dog drops Max Ammo at its position | [DECOMP] | STRONGLY SUPPORTED | S01 `dog_round_aftermath`, `dog_death` |
| Kill points use the normal `death` event | [DECOMP] | STRONGLY SUPPORTED | S01 `dog_death` |

## 4. Sources and URLs
- S01 https://github.com/ate47/bo3-source @ `fe040b1`, `scripts/zm/_zm_ai_dogs.gsc` (raw fetch 2026-12-04, git-ignored `ext/`).
- Community dog health pages: not read (Fandom returns HTTP 402 to automated fetch, see S27 note).

## 5. Relevant code references
`scripts/zm/_zm_ai_dogs.gsc :: init, enable_dog_rounds, dog_round_tracker, dog_round_start, dog_round_stop, dog_round_spawning, waiting_for_next_dog_spawn, dog_health_increase, get_favorite_enemy, dog_init, dog_death, dog_round_aftermath, dog_round_wait_func`.

## 6. Verified behaviour
None.

## 7. Assumptions
- `randomintrange` upper bound exclusive.
- Maps that use dogs do not override the tracker (`level.dog_round_track_override`).

## 8. Unknowns
- UQ-034 whether the ×4 health dvar applies in retail.
- Dog melee damage and speed (asset data).

## 9. Roblox implementation considerations
1. **BO3:** a per-map module that hijacks one round's spawn/wait functions.
2. **Purpose:** a periodic change of rhythm (fast, few, spread across players), a predictable reward (Max Ammo), and a mid-game climax every 4-5 rounds.
3. **Roblox differences:** our `RoundService` already supports a round-type hook (boss hooks, D-040), so a special round fits as another hook (`isSpecialRound`, own budget/spawn/wait rules).
4. **Proposal (for roblox-architect, original theme, no dog branding required):** a "pack round" from about R5, every 4-6 rounds: budget players×6 → ×8, at most 2 alive per standing player, spawn wait that shrinks within the round, least-hunted targeting, guaranteed ammo refill at the last kill.
5. **Trade-offs:** adds an enemy type (model, animation, pathing for a smaller agent). Could reuse the zombie rig with a "Sprinter" variant first to test the rhythm before new art.
