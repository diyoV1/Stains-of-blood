# Progress log

## 2026-12-01 — Phase 0: toolchain installed
**Done**
- `rokit install` run on the owner's Linux machine (rokit 1.2.0). Installed versions match `rokit.toml`: Rojo 7.7.1, StyLua 2.6.0, Selene 0.33.0, Lune 0.11.2.
- Smoke test: `rojo build default.project.json` succeeds; `stylua --check implementation` passes; `selene implementation` 0 errors / 0 warnings (placeholders only).
- Pre-commit hook active (`core.hooksPath = .githooks`).

**Remaining in Phase 0 (owner)**
- `rojo plugin install` and confirm the plugin loads in Studio under Vinegar.
- Studio playtest incl. *Clients and Servers* (R1 / UQ-019).
- Push repo to GitHub; decide on BO3 Mod Tools install.

## 2026-12-01 — Claude Code infrastructure restored and completed
**Why:** on the owner's machine the hidden `.claude/` folder and `.gitignore` were missing after copying. Rebuilt from `CLAUDE.md` and the project docs as source of truth.

**Done**
- 6 agents rewritten in `.claude/agents/` with explicit sections: responsibilities, expertise, boundaries, evidence standards, output format, collaboration; each preloads its skills via the `skills` field.
- 8 skills rewritten in `.claude/skills/` with sections: description, when to activate, step-by-step workflow, references, technical guidelines, deliverables. Frontmatter limited to `name` + `description` (portable).
- `zombies-mechanics` table: wording clarified only (move-speed base, weapon data marked HYPOTHESIS, melee damage row added as UNKNOWN). No research value or confidence changed.
- New config: `default.project.json`, `.luaurc`, `stylua.toml`, `selene.toml`, `.gitattributes`, `.claude/settings.json`, `.githooks/pre-commit`; `implementation/{server,client,shared}/` placeholders. `.gitignore` hardened (ext/, BO3 files incl. .gsc/.csc, secrets/keys/tokens, place files).
- `CLAUDE.md`: added config file list and one-owner-per-artefact table (no rule changes).
- Decisions D-007 (test runner, PENDING) and D-008 (config, PROPOSED) added.

**Quality control (all passed)**
- 6/6 agents and 8/8 skills present; YAML frontmatter parses; names unique, lowercase-hyphen, match directories, no reserved names; descriptions 215–301 chars.
- Every agent's preloaded skills exist; tools lists valid.
- Ownership de-duplicated (see CLAUDE.md table); reference model owned by gsc-analyst only.
- `git check-ignore` confirmed for ext/, .env, keys, settings.local.json, place files, share/raw; config files tracked.
- Pre-commit hook tested on a throwaway clone: blocked a GitHub token and a `.env`; allowed a clean commit.
- Reference model still exits 0. No finding labelled VERIFIED.

**Owner action:** after unzipping run `ls -la` (hidden files) and `git config core.hooksPath .githooks`.

## 2026-12-01 — Project initialised
**Done**
- Task 1: environment inspected. Cloud workspace has git, Python, Node; Roblox toolchain not installed (owner approval needed). Linked computer is Windows; owner tests on a separate Linux PC. Studio on Linux is possible via Vinegar (unofficial).
- Task 2: BO3 resource survey → `research/sources/source-registry.md` (25+ sources, tiered, with access status).
- Task 3: repo structure, `CLAUDE.md`, 6 agents, 8 skills, templates, `.gitignore`, pinned `rokit.toml`.
- Task 4: initial research report + 5 research docs + early last-stand notes; reference model with cross-checks (`tests/reference-model/bo3_formulas.py`, passing with 24 documented discrepancies).
- Task 5: roadmap with dependencies and risks; 19 unresolved questions logged.

**Not done / limitations**
- Nothing is VERIFIED yet: the official Mod Tools script copy hasn't been checked (needs owner's install).
- Modme wiki pages only read via search snippets.
- No gameplay code (by design).
- Repo delivered as a zip; not yet pushed to GitHub.

**Next**
- Owner: Phase 0 setup; review architecture drafts; answer decisions D-001…D-004.
