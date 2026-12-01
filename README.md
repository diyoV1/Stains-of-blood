# Stains of Blood

An original round-based zombie survival game for Roblox, with mechanics researched from Call of Duty: Black Ops III Zombies.

> **Status: research phase.** The repo currently holds the research knowledge base, agent/skill definitions, architecture drafts and the roadmap. No gameplay code yet.

## Quick start (Linux)

1. **Roblox Studio** via [Vinegar](https://vinegarhq.org) (Flatpak): `flatpak install flathub org.vinegarhq.Vinegar`, then *Install Studio* inside Vinegar. Unofficial; Studio support may break.
2. **Rokit** (toolchain manager): see <https://github.com/rojo-rbx/rokit> for the install script.
3. In this folder: `rokit install` → installs the pinned Rojo, StyLua, Selene and Lune versions from `rokit.toml`.
4. Install the Rojo Studio plugin: `rojo plugin install`.
5. Open the folder in **Claude Code**; it will pick up `CLAUDE.md`, `.claude/agents/` and `.claude/skills/`.

Nothing above is required to read the research.

## Read first

| File | What it is |
|---|---|
| `CLAUDE.md` | Project rules, confidence labels, workflow |
| `research/initial-research-report.md` | First research report (rounds, spawning, AI, health, points) |
| `research/sources/source-registry.md` | Every source used, with access status |
| `project-management/roadmap.md` | Phased plan, dependencies, risks |
| `project-management/unresolved-questions.md` | What we don't know yet |
| `architecture/` | Proposed Roblox design (needs owner approval) |

## Legal / content policy

Mechanics only. No Activision/Treyarch assets, extracted files, script copies or trademarked names go into this repository or the Roblox game. See `CLAUDE.md`, rules 5–7.

## Reference model

`tests/reference-model/bo3_formulas.py` re-implements the documented BO3 formulas in plain Python and checks them against independent community tables. Run: `python3 tests/reference-model/bo3_formulas.py`.
