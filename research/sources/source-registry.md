# Source Registry

Every source used or considered. Update when a source is accessed, found unreachable, or re-evaluated.

**Status:** `ACCESSED` (read by us, date) · `PARTIAL` (only search snippet / part of page) · `INACCESSIBLE` (reason) · `NOT YET CHECKED`
**Origin:** `[MODTOOLS]` official tools/files · `[DECOMP]` decompiled stock code · `[COMMUNITY]` community · `[STOCK]` observed retail game · `[ROBLOX]` Roblox platform

Last full review: 2026-12-01.

## Tier 1 — Primary evidence for mechanics

| # | Source | Origin | Status | Use | Reliability notes |
|---|---|---|---|---|---|
| S01 | **ate47/bo3-source** — decompiled BO3 GSC/CSC dump. https://github.com/ate47/bo3-source (commit `fe040b1`) | [DECOMP] | ACCESSED 2026-12-01 (shallow blob-filtered clone; read `_zm.gsc`, `_zm_score.gsc`, `_zm_spawner.gsc`, `_zm_zonemgr.gsc`, `_zm_laststand.gsc`, `_zm_blockers.gsc`, `_zm_behavior.gsc`, `_zm_utility.gsc`, `shared/ai/zombie.gsc`, `shared/ai/zombie_utility.gsc`). 2026-12-01 (barricades): individual raw fetches @ `fe040b1` into `ext/bo3-source/` of `_zm_blockers.gsc` (window parts read in full), `_zm_behavior.gsc`, `_zm_spawner.gsc`, `_zm_utility.gsc`, `_zm.gsc`, `_zm_score.gsc`, `_zm_powerup_carpenter.gsc`, `_zm_powerups.gsc`, `_zm_pers_upgrades.gsc`, `shared/util_shared.gsc`). 2026-12-02 (perks): raw fetches of `_zm_perk_juggernaut.gsc`, `_zm_perk_quick_revive.gsc`, `_zm_perk_sleight_of_hand.gsc`, `_zm_perk_doubletap2.gsc`, `_zm_perks.gsc` (read through a summarising fetch tool) | Core formulas and logic | Produced with Atian COD Tools. Decompiler output, dev strings stripped. The author says it is "a simple port" and better dumps may exist. No licence file for the code (it is Activision's). **Do not copy into repo.** Max confidence STRONGLY SUPPORTED until cross-checked with S02. |
| S02 | **BO3 Mod Tools `share/raw/scripts`** — stock scripts shipped with the official Mod Tools (Steam, Windows) | [MODTOOLS] | NOT YET CHECKED (needs owner's install) | Upgrade S01 findings to VERIFIED | Existence strongly supported: Resxt/T7-Scripts README tells modders to look in `share\raw\scripts` and to load it into VS Code for searching; Modme tutorials resolve `#using` paths from `Share\Raw`. Whether *every* zm script is included raw is UNKNOWN. |
| S03 | **Black Ops III game (retail)** — direct observation | [STOCK] | NOT YET CHECKED | Resolve contradictions (UQ-001 etc.) | Owner owns? → ask. Observation needs a method (e.g. counting hits with a known-damage weapon). |

## Tier 2 — Modding documentation and community code

| # | Source | Origin | Status | Use | Notes |
|---|---|---|---|---|---|
| S10 | Modme Wiki https://wiki.modme.co (source repo https://github.com/dtzxporter/modmewiki) | [COMMUNITY] | PARTIAL (search snippets only) | Mod Tools workflow, zone files, scripting basics | Community-run, founded by DTZxPorter. Repo last pushed 2023-09. |
| S11 | Modme forum archive https://github.com/dtzxporter/ModmeForum | [COMMUNITY] | PARTIAL (thread 2683 snippet: Abnormal202 scripting tutorial on `#using` and zone `scriptparsetree`) | GSC scripting tutorials | Archive of forum threads as markdown. |
| S12 | Resxt/T7-Scripts https://github.com/Resxt/T7-Scripts | [COMMUNITY] | PARTIAL | GSC conventions, zone-file usage, pointer to `share/raw` | Community scripts — not Treyarch implementation. |
| S13 | func-vehicle/zm_bgb_machine https://github.com/func-vehicle/zm_bgb_machine | [COMMUNITY] | PARTIAL | Example of an open-source recreation of a stock BO3 machine | Credits Scobalula (Cerberus) and DTZxPorter (Wraith). |
| S14 | Polystyreeni/BO3 https://github.com/Polystyreeni/BO3 | [COMMUNITY] | PARTIAL | Custom map scripts ("Project Elemental") | |
| S15 | MotoLegacy/Mob-of-the-Dead-Patch https://github.com/MotoLegacy/Mob-of-the-Dead-Patch | [COMMUNITY] | PARTIAL | Large community BO3 mod source | Mixed licensing; parts based on BO2 decompilations — avoid copying. |
| S16 | Black Ops 3 Mod Tools "Super Guide" https://autumnnippert.github.io/cod_miniwiki/super_guide/start | [COMMUNITY] | PARTIAL | Install & tool overview (Radiant, APE, modlauncher; additional assets ≈50 GB) | |
| S17 | Steam: Black Ops III – Mod Tools discussions https://steamcommunity.com/app/455130/discussions | [COMMUNITY] | PARTIAL | Troubleshooting; notes a thread on installing Mod Tools on Steam Deck | Linux/Proton viability UNKNOWN. |
| S18 | ate47/t9-src (decompiled BOCW scripts) https://github.com/ate47/t9-src | [DECOMP] | PARTIAL | Out of scope (different game) — listed to avoid confusion | |

## Tier 3 — Community analysis / numbers (cross-check only)

| # | Source | Origin | Status | Notes |
|---|---|---|---|---|
| S20 | Zombacus calculator https://www.zombacus.com | [COMMUNITY] | PARTIAL (about page) | Supports BO3 round stats; author says counts come from released formula data/code. |
| S21 | "The Math of COD Zombies" https://jackhanke.github.io/posts/zombies | [COMMUNITY] | PARTIAL | Reproduces Zombacus R1–9 count table and R≥10 closed form. Matches our model except float-precision off-by-one (UQ-002). |
| S22 | Call of Duty Fandom wiki — zombie health | [COMMUNITY] | PARTIAL | 150 +100/round to R9, +10%/round from R10. Mentions a reset to R1 health "around round 200" — that is from older games; BO3 decompiled code instead keeps the previous value on overflow (UQ-003). |
| S23 | Health tables (gamingreality.com 2011; callofdutyzombies.com zombie charts) | [COMMUNITY] | PARTIAL | BO1-era guides; table values diverge slightly from BO3 truncation from R11 (UQ-001). |
| S24 | expertbeacon.com "How many zombies are in each round of Black Ops 3" | [COMMUNITY] | PARTIAL | **Unreliable** — claims a 70-per-round cap from R30, contradicted by code (S01) and S20/S21. Do not use. |
| S25 | cyberpost.co articles on player scaling | [COMMUNITY] | PARTIAL | **Unreliable**, vague/SEO. Do not use as evidence. |
| S26 | COD Engine Research wiki — "ZBarrier Asset" https://codresearch.dev/index.php/ZBarrier_Asset | [COMMUNITY] | ACCESSED 2026-12-01 | Community RE of the BO2/BO3 zbarrier asset: `boards[6]`, `numBoardsInBarrier`, `numAttackSlots`, `attackSpotHorzOffset`, `taunts`, `reachThroughAttacks`, `numRepsToPullProBoard`; example uses 6 boards. Authors say the source format is unknown/guessed. Not Treyarch documentation. |
| S27 | Call of Duty Fandom wiki — "Barrier" https://callofduty.fandom.com/wiki/Barrier | [COMMUNITY] | INACCESSIBLE: HTTP 402 (2026-12-01); search snippets only | Snippets were about BO1 (6 planks, 10 pts) / BO2 — not BO3 evidence. |
| S28 | Call of Duty Fandom wiki — Speed Cola | [COMMUNITY] | PARTIAL (search snippet only, 2026-12-01) | Says the perk greatly increases barrier rebuild rate, except the BO2 variant. Contradicts S01 code reading (UQ-022). |
| S29 | GameSkinny "Black Ops 3 official zombies mode guide" https://www.gameskinny.com/tips/black-ops-3-official-zombies-mode-guide/ | [COMMUNITY] | INACCESSIBLE: HTTP 403 (2026-12-01); search snippet only | Snippet: "10 extra points per board" for BO3. Weak corroboration only. |

## Tier 4 — Reverse-engineering tools (not yet evaluated)

| # | Tool | Status | Notes |
|---|---|---|---|
| S30 | Atian COD Tools https://github.com/ate47/atian-cod-tools | NOT YET CHECKED | Used to produce S01. |
| S31 | Cerberus (GSC decompiler, Scobalula) | NOT YET CHECKED | Referenced by Kotaku (2019) as enabling discovery of hidden BO3 script content; credited in S13. Source location not yet confirmed. |
| S32 | Ghidra https://github.com/NationalSecurityAgency/ghidra | NOT YET CHECKED | General-purpose; Linux native. |

## Tier 5 — Roblox / tooling

| # | Source | Origin | Status | Notes |
|---|---|---|---|---|
| S40 | Vinegar https://github.com/vinegarhq/vinegar, FAQ https://vinegarhq.org/Home/rol_faq.html | [COMMUNITY] | PARTIAL | Runs Studio on Linux via Wine. FAQ: Roblox said Studio won't get Hyperion; Vinegar can't guarantee function. |
| S41 | Roblox Creator Docs — Rojo / external tools https://create.roblox.com/docs/projects/rojo | [ROBLOX] | PARTIAL | Recommends Rokit for pinning Rojo/Wally/Lune. |
| S42 | Rokit https://github.com/rojo-rbx/rokit | [COMMUNITY] | PARTIAL | Linux install via script in README. |
| S43 | Tool versions via `git ls-remote --tags` | — | ACCESSED 2026-12-01 | rojo 7.7.1, StyLua 2.6.0, selene 0.33.0, lune 0.11.2 |

## Inaccessible / limitations log

| Date | What | Why |
|---|---|---|
| 2026-12-01 | GitHub REST API for ate47/bo3-source | Session-level API restriction (HTTP 403). Worked around with plain `git clone` (works). |
| 2026-12-01 | Mod Tools `share/raw` (S02) | Not installed in the research environment; needs the owner's Windows machine. |
| 2026-12-01 | Modme wiki pages | Only search snippets read so far; full pages not yet fetched. |
| 2026-12-01 | Fandom wiki Barrier page (S27) | HTTP 402 to automated fetch. |
| 2026-12-01 | GameSkinny BO3 guide (S29) | HTTP 403 to automated fetch. |
