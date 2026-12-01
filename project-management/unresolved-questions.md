# Unresolved questions

Status: `OPEN` · `IN PROGRESS` · `RESOLVED (date, how)`. Contradictions are recorded here with both sides.

| ID | Question | Why it matters | Evidence so far | Next step | Status |
|---|---|---|---|---|---|
| UQ-001 | Is zombie health from R10 computed with per-step truncation (`h += int(h*0.1)`, R20 = 2701) or as published community charts (R20 = 2710)? | Exact health parity | [DECOMP] truncation (S01); [COMMUNITY] BO1-era charts higher (S23) | Cross-check Mod Tools copy; in-game hit count at R11+ | OPEN |
| UQ-002 | Zombie count off-by-one at exact-integer rounds (R30 solo 105 vs 104) | Exact count parity | Script form gives 105 in float32 and float64; community closed form 0.18r² loses precision | Low priority; confirm in game at R30 solo if ever | OPEN (likely artefact) |
| UQ-003 | High-round health: stays at previous value on overflow (BO3 code) vs "resets around round 200" (wiki) | Edge case only | [DECOMP] guard keeps old; [COMMUNITY] reset claim likely from other games | Decide our own cap for Roblox anyway | OPEN |
| UQ-004 | Which stock maps override `max_zombie_func`, spawn delay, between-round delay? | Map-specific tuning | Hooks exist (S01) | grep map scripts in S01 | OPEN |
| UQ-005 | Meaning of `zombie_intermission_time` = 15 s | Game-over flow | Exists in defaults | Trace usages in S01 | OPEN |
| UQ-006 | BO3 unit → Roblox stud conversion | Melee reach, radii, speeds | HYPOTHESIS: 1 BO3 unit ≈ 1 inch (idTech heritage) — unverified | Owner decision (design choice) | OPEN |
| UQ-007 | How a spawn location is chosen among active ones | Spawn feel | Spawner picked randomly; location choice inside `spawn_zombie` not read | Read `zombie_utility::spawn_zombie` | OPEN |
| UQ-008 | Special enemy scheduling (dog rounds etc.) | Phase 7 | `register_custom_ai_spawn_check` hook | Research `_zm_ai_dogs` | OPEN |
| UQ-009 | Weapon damage, headshot & limb multipliers | Time-to-kill feel | Not in zombies scripts; HYPOTHESIS: weapon assets (APE/GDT) | Check Mod Tools APE | OPEN |
| UQ-010 | Retail default target selection: script path or code path (`scr_zm_use_code_enemy_selection`)? | AI accuracy | Both exist | Search dvar default in S01/Mod Tools | OPEN |
| UQ-011 | Zombie melee damage and attack cadence | Player survival tuning | Damage on notetrack; amount unknown | AI archetype assets / observation | OPEN |
| UQ-012 | Boards per barricade, tear timing, board repair point value | Barricades & economy | Reward = `cost` per board, cap min(50R,500) | Read `_zm_blockers.gsc` fully | OPEN |
| UQ-013 | Exact semantics of `round_up_score` / `round_up_to_ten` | Points rounding (ADS hit 12 → 20?) | Function names suggest ceil to 10 | Read `_zm_utility.gsc` | OPEN |
| UQ-014 | Purchase prices | Economy balance | Map data | Not needed (original items) | OPEN (low) |
| UQ-015 | Default bleed-out time (`player_lastStandBleedoutTime`) | Downed state | Engine dvar | Stopwatch in game / Mod Tools configs | OPEN |
| UQ-016 | Player health regeneration in BO3 zombies | Player survival | Unknown for zombies | Research | OPEN |
| UQ-017 | Damage a zombie hit deals to a player | Player survival | Linked to UQ-011 | Research | OPEN |
| UQ-018 | Can BO3 Mod Tools run on Linux (Proton)? | Owner workflow | One Steam thread about Steam Deck install, outcome unknown | Owner may test, or use Windows | OPEN |
| UQ-019 | Does Studio multi-client testing work under Vinegar? | Multiplayer testing on Linux | Studio itself supported by Vinegar | Owner test in Phase 0 | OPEN |
