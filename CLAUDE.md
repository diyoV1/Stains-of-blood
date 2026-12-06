# CLAUDE.md — Stains of Blood

Project memory for Claude Code. Read this first in every session.

## What this project is

**Stains of Blood** is an original, round-based zombie survival game for **Roblox** (Luau). Its gameplay *mechanics* are modelled on Call of Duty: Black Ops III Zombies (BO3, engine codename "T7"). We study how BO3 works, document it with evidence, then re-implement the mechanics in Roblox.

- Owner: solo developer, Linux test machine (Roblox Studio via Vinegar), Windows machine available.
- Language: Luau. Sync: Rojo. Toolchain: Rokit (`rokit.toml`). Format: StyLua. Lint: Selene.
- Status: **playable prototype, not yet playtested by a human in a full run.** Co-op zombies on 3 maps (Hollowmere, Zone-7, Test Arena) and PvP (Free-for-all, Gun Game) on The Pit, picked from the menu. Play `builds/all-maps.rbxlx` (build: `python -I maps/tools/build_all_maps.py` then `rojo build maps/all-maps.project.json -o builds/all-maps.rbxlx`). No sounds uploaded yet; not published. See `project-management/progress.md` and `project-management/next-10-steps.md`.

## Hard rules

1. **Research before implementation.** Every major system goes through:
   `RESEARCH → DOCUMENTATION → TECHNICAL ANALYSIS → ROBLOX ARCHITECTURE → (owner approval) → IMPLEMENTATION → TESTING → DOCUMENTATION UPDATE`.
   Do not skip research or testing. Do not build two major systems at once without a dependency plan.
2. **Never invent technical information.** If you have not seen evidence, say UNKNOWN. If a source could not be accessed, record that in the doc instead of pretending you read it.
3. **Every finding carries a confidence label** (see below). Never silently upgrade a HYPOTHESIS to VERIFIED.
4. **Always tag the origin of a claim** (see "Source origin tags").
5. **No proprietary content in this repo.** Do not commit BO3/Activision/Treyarch assets, models, sounds, textures, animations, extracted game files, or copies of their scripts (stock or decompiled). Reference scripts by *path + function name* and describe behaviour in our own words; formulas may be restated as pseudocode.
6. **Original naming and art.** Do not use Treyarch trademarks or distinctive names in the Roblox game (e.g. "Pack-a-Punch", "Juggernog", "Mystery Box" branding, map names, character names). Mechanics are fine; branding is not. Keep a name-mapping table in `architecture/roblox-mapping.md`.
7. **Reverse engineering scope:** only files the owner legitimately owns or is authorised to inspect. Never bypass DRM, anti-cheat, access controls or online protections. Never touch online services.
8. **Ask the owner before:** installing software, downloading large repositories, modifying important existing files, major architectural changes, and **starting the first gameplay implementation**.
9. **Inspect before overwriting** any existing file.
10. **Git:** small commits with clear messages. Never commit secrets, `.env`, game files, or `ext/` research clones.
11. **Session hand-off:** at the end of every session, add an entry at the top of `project-management/recents.md`
    (done / next steps / notes) and commit it. The owner reads it with `/recent` (skill `.claude/skills/recent/`).

## Confidence labels

| Label | Meaning |
|---|---|
| **VERIFIED** | Directly supported by reliable documentation, source code we inspected, or repeatable observation. |
| **STRONGLY SUPPORTED** | Supported by multiple independent technical sources. |
| **HYPOTHESIS** | Plausible but not confirmed. |
| **UNKNOWN** | Insufficient evidence. |

Project policy for BO3 script evidence: code read from the **community decompiled dump** is at most STRONGLY SUPPORTED until it is (a) cross-checked against the official Mod Tools copy in `share/raw/scripts/` on the owner's machine, or (b) confirmed by in-game observation. Then it may become VERIFIED.

## Source origin tags

Use one of these on every claim:

- `[STOCK]` — stock BO3 behaviour (observed in the shipped game).
- `[MODTOOLS]` — official Black Ops III Mod Tools functionality or files shipped with them.
- `[DECOMP]` — reverse-engineered: read from decompiled stock scripts (e.g. ate47/bo3-source).
- `[COMMUNITY]` — community mods, wikis, forum posts, calculators. Never treat as Treyarch's implementation.
- `[HYPOTHESIS]` — our own reasoning.
- `[ROBLOX]` — Roblox engine behaviour or our Roblox design.

## Where things live

```
CLAUDE.md                     this file
README.md                     human overview
.claude/agents/               8 specialised subagents
.claude/skills/               12 reusable skills (update them as knowledge is verified)
research/                     evidence-based research docs, one subject per file
  sources/source-registry.md  every source we use, with access status
reverse-engineering/          RE scope, tools, file formats, findings
architecture/                 Roblox system design (PROPOSED until owner approves)
implementation/               Luau source (empty until prototype is approved)
maps/                         original maps: paper plans, Rojo greybox files, lighting, per-map asset lists
content/                      shared asset registry (origin + licence for every asset)
tests/                        test plans + reference models of BO3 formulas
project-management/           roadmap, progress, unresolved questions, decisions
templates/                    copy these when writing new docs
default.project.json          Rojo mapping of implementation/ to the DataModel
rokit.toml · stylua.toml · selene.toml · .luaurc   toolchain + code style config
.claude/settings.json         Claude Code permissions (blocks secret reads, asks before installs/pushes)
.githooks/pre-commit          guard against committing game files and secrets (enable: git config core.hooksPath .githooks)
```

Ownership (one owner per artefact): research docs, source registry, unresolved questions, `zombies-mechanics` skill → `bo3-researcher` · code references + `tests/reference-model/` → `gsc-analyst` · RE findings → `re-specialist` · `architecture/` + PROPOSED decisions → `roblox-architect` · `implementation/` → `luau-developer` · test reports → `qa-engineer` · `research/level-design/`, `maps/`, `content/` → `level-designer` · `research/game-design/`, `game-audit.md`, `design-backlog.md` → `game-design-researcher` · APPROVED decisions → owner only.

## Agents (in `.claude/agents/`)

Prefer the main session for small tasks; use subagents only for large, self-contained jobs. Agents load skills on demand (Skill tool); none are preloaded. `luau-developer`, `qa-engineer`, `gsc-analyst` run on `sonnet`; the others inherit the session model.

| Agent | Use it for |
|---|---|
| `bo3-researcher` | Finding and evaluating sources; writing research docs. |
| `gsc-analyst` | Reading GSC/CSC scripts and explaining behaviour precisely. |
| `re-specialist` | Binary/file-format questions, tool guidance (Ghidra etc.), within legal scope. |
| `roblox-architect` | Translating a documented mechanic into a Roblox design. |
| `luau-developer` | Implementing approved designs in Luau. |
| `qa-engineer` | Reviewing code against specs, finding bugs and exploits. |
| `level-designer` | Original map research, paper plans, Rojo greybox maps, marker placement, lighting, asset list. |
| `game-design-researcher` | Game-design fundamentals research, scored game audit, prioritized design backlog (what to build next). |

Hand-offs: researcher/analyst → research doc → architect → design doc → (owner approval) → developer → qa-engineer. Maps: level-designer → plan/greybox → (owner approval) → rules questions to architect, spawn/route checks to qa-engineer.

## Research doc requirements

Every research document (copy `templates/research-doc.md`) contains:
1. Subject 2. Explanation 3. Evidence 4. Sources and URLs 5. Code references 6. Verified behaviour 7. Assumptions 8. Unknowns 9. Roblox implementation considerations.

Every BO3 → Roblox translation explains: how BO3 does it, what it achieves, how Roblox differs, proposed Roblox implementation, limitations and trade-offs.

## Roblox principles

- Server-authoritative gameplay. Clients send *intent*, never results.
- Validate every RemoteEvent argument on the server (type, range, rate, ownership, distance).
- Modules over monoliths; one responsibility per ModuleScript.
- Pure logic (formulas, state machines) kept free of Roblox APIs so it can be unit-tested.
- Do not assume BO3 engine features exist in Roblox (no behaviour trees, no zones/volumes as engine concepts, different distance units — the BO3-unit-to-stud conversion is an open project decision, see `project-management/unresolved-questions.md`).

## Owner communication

Explain decisions in plain language, show alternatives and trade-offs for important choices, and never claim a task is done when it is not.
