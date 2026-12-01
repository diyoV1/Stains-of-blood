# Weapons — not yet researched

Planned for Phase 1 (see roadmap). What we know so far:

- Per-weapon damage, headshot multipliers, fire rate, clip/reserve sizes are **not** in the zombies GSC scripts we read. HYPOTHESIS: they live in weapon asset definitions editable in Mod Tools (APE/GDT). Status UNKNOWN until checked on the owner's Mod Tools install (S02). — UQ-009
- Scripts register "hi-score" weapons and melee weapons (`_zm_spawner.gsc :: player_using_hi_score_weapon`, `_zm_utility.gsc :: register_melee_weapon_for_level`). — [DECOMP] STRONGLY SUPPORTED that the mechanism exists.
- Community weapon-pack changelogs mention per-weapon headshot multipliers being tuned (e.g. a BO1 weapon pack fixing an Uzi multiplier), consistent with per-weapon asset data. — [COMMUNITY] weak evidence.

Roblox note: weapons will be our own original designs; BO3 data is only for *feel* (time-to-kill curves vs zombie health).
