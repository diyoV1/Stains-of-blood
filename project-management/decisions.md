# Decisions log

| ID | Date | Decision | Alternatives | Rationale | Status |
|---|---|---|---|---|---|
| D-000 | 2026-12-01 | Project name **Stains of Blood**, repo `stains-of-blood`, delivered as zip first | — | Owner choice | DECIDED (owner) |
| D-001 | — | Mod Tools cross-check: install BO3 Mod Tools on Windows to read `share/raw/scripts`? | Rely on decompiled dump only | Only path to VERIFIED for script facts | PENDING (owner) |
| D-002 | — | Unit conversion BO3 units → studs (UQ-006) | e.g. treat 1 unit as 1 inch and convert with an assumed stud length (both assumptions unverified); or scale by the ratio of BO3 to Roblox character height (simpler, gameplay-driven) | Affects every distance tunable | PENDING (owner) |
| D-003 | — | Approve proposed service architecture (`architecture/game-systems.md`) | ECS-style systems; fewer, larger services | Needed before prototype | PENDING (owner) |
| D-004 | — | Original names for branded mechanics (`architecture/roblox-mapping.md`) | Owner's own names | IP safety | PENDING (owner) |
| D-005 | — | NPC approach (Humanoid vs lightweight rig) and alive cap | — | After benchmark spike R2 | PENDING (benchmark) |
| D-006 | 2026-12-01 | Toolchain: Rokit-managed Rojo 7.7.1, StyLua 2.6.0, Selene 0.33.0, Lune 0.11.2 | Aftman/Foreman; manual binaries | Roblox docs recommend Rokit; pinned versions avoid drift | PROPOSED (install needs owner) |
