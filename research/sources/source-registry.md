# Source Registry

Every source used or considered. Update when a source is accessed, found unreachable, or re-evaluated.

**Status:** `ACCESSED` (read by us, date) · `PARTIAL` (only search snippet / part of page) · `INACCESSIBLE` (reason) · `NOT YET CHECKED`
**Origin:** `[MODTOOLS]` official tools/files · `[DECOMP]` decompiled stock code · `[COMMUNITY]` community · `[STOCK]` observed retail game · `[ROBLOX]` Roblox platform

Last full review: 2026-12-01.

## Tier 1 — Primary evidence for mechanics

| # | Source | Origin | Status | Use | Reliability notes |
|---|---|---|---|---|---|
| S01 | **ate47/bo3-source** — decompiled BO3 GSC/CSC dump. https://github.com/ate47/bo3-source (commit `fe040b1`) | [DECOMP] | ACCESSED 2026-12-01 (shallow blob-filtered clone; read `_zm.gsc`, `_zm_score.gsc`, `_zm_spawner.gsc`, `_zm_zonemgr.gsc`, `_zm_laststand.gsc`, `_zm_blockers.gsc`, `_zm_behavior.gsc`, `_zm_utility.gsc`, `shared/ai/zombie.gsc`, `shared/ai/zombie_utility.gsc`). 2026-12-01 (barricades): individual raw fetches @ `fe040b1` into `ext/bo3-source/` of `_zm_blockers.gsc` (window parts read in full), `_zm_behavior.gsc`, `_zm_spawner.gsc`, `_zm_utility.gsc`, `_zm.gsc`, `_zm_score.gsc`, `_zm_powerup_carpenter.gsc`, `_zm_powerups.gsc`, `_zm_pers_upgrades.gsc`, `shared/util_shared.gsc`). 2026-12-02 (perks): raw fetches of `_zm_perk_juggernaut.gsc`, `_zm_perk_quick_revive.gsc`, `_zm_perk_sleight_of_hand.gsc`, `_zm_perk_doubletap2.gsc`, `_zm_perks.gsc` (read through a summarising fetch tool) 2026-12-03 (power-ups): raw fetches @ `fe040b1` of `_zm_powerups.gsc`, `_zm_powerup_double_points.gsc`, `_zm_powerup_insta_kill.gsc`, `_zm_powerup_nuke.gsc`, `_zm_powerup_full_ammo.gsc`, `_zm_score.gsc` (research/zombies/powerups.md). 2026-12-06 (attachments): raw fetches into the scratchpad of `_zm_weapons.gsc`, `_zm_magicbox.gsc`, `_zm_pack_a_punch.gsc`, `_zm_pack_a_punch_util.gsc` (research/weapons/attachments.md). 2026-12-04 (AI + rounds): raw fetches @ `fe040b1` of `_zm.gsc`, `_zm_behavior.gsc`, `_zm_spawner.gsc`, `_zm_utility.gsc`, `_zm_ai_dogs.gsc`, `_zm_zonemgr.gsc`, `_zm_blockers.gsc`, `shared/ai/zombie.gsc`, `shared/ai/zombie_utility.gsc`, read directly with grep/sed (research/ai/zombie-ai.md, research/zombies/round-management.md, dog-rounds.md). 2026-12-05 (gap analysis): tree listing (blob-less shallow clone in the session scratchpad, outside the repo) + raw fetches into the scratchpad of ~38 files (box, Pack-a-Punch, all perks, bgb + bgb machine, laststand, playerhealth, melee/bowie, weapons, extra power-ups, traps, monkey bomb, hero weapon, shields, mines, power, audio, stats); list in `research/gap-analysis-2026-12-05.md` §4. | Core formulas and logic | Produced with Atian COD Tools. Decompiler output, dev strings stripped. The author says it is "a simple port" and better dumps may exist. No licence file for the code (it is Activision's). **Do not copy into repo.** Max confidence STRONGLY SUPPORTED until cross-checked with S02. |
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
| S20 | Zombacus calculator https://www.zombacus.com | [COMMUNITY] | PARTIAL (about page; calculator page https://www.zombacus.com/zombiecalculator fetched 2026-12-04: lists BO3 under "Normal"; numbers computed client-side, none in page text) | Supports BO3 round stats; author says counts come from released formula data/code. |
| S21 | "The Math of COD Zombies" https://jackhanke.github.io/posts/zombies | [COMMUNITY] | ACCESSED 2026-12-04 (count table R1 6-10, R2 8-12; R≥10 closed forms; no health/speed/delay content) | Reproduces Zombacus R1–9 count table and R≥10 closed form. Matches our model except float-precision off-by-one (UQ-002). |
| S22 | Call of Duty Fandom wiki — zombie health | [COMMUNITY] | PARTIAL | 150 +100/round to R9, +10%/round from R10. Mentions a reset to R1 health "around round 200" — that is from older games; BO3 decompiled code instead keeps the previous value on overflow (UQ-003). |
| S23 | Health tables (gamingreality.com 2011; callofdutyzombies.com zombie charts) | [COMMUNITY] | PARTIAL | BO1-era guides; table values diverge slightly from BO3 truncation from R11 (UQ-001). |
| S24 | expertbeacon.com "How many zombies are in each round of Black Ops 3" | [COMMUNITY] | PARTIAL | **Unreliable** — claims a 70-per-round cap from R30, contradicted by code (S01) and S20/S21. Do not use. |
| S25 | cyberpost.co articles on player scaling | [COMMUNITY] | PARTIAL | **Unreliable**, vague/SEO. Do not use as evidence. |
| S26 | COD Engine Research wiki — "ZBarrier Asset" https://codresearch.dev/index.php/ZBarrier_Asset | [COMMUNITY] | ACCESSED 2026-12-01 | Community RE of the BO2/BO3 zbarrier asset: `boards[6]`, `numBoardsInBarrier`, `numAttackSlots`, `attackSpotHorzOffset`, `taunts`, `reachThroughAttacks`, `numRepsToPullProBoard`; example uses 6 boards. Authors say the source format is unknown/guessed. Not Treyarch documentation. |
| S27 | Call of Duty Fandom wiki — "Barrier" https://callofduty.fandom.com/wiki/Barrier | [COMMUNITY] | INACCESSIBLE: HTTP 402 (2026-12-01); search snippets only | Snippets were about BO1 (6 planks, 10 pts) / BO2 — not BO3 evidence. |
| S28 | Call of Duty Fandom wiki — Speed Cola | [COMMUNITY] | PARTIAL (search snippet only, 2026-12-01) | Says the perk greatly increases barrier rebuild rate, except the BO2 variant. Contradicts S01 code reading (UQ-022). |
| S29 | GameSkinny "Black Ops 3 official zombies mode guide" https://www.gameskinny.com/tips/black-ops-3-official-zombies-mode-guide/ | [COMMUNITY] | INACCESSIBLE: HTTP 403 (2026-12-01); search snippet only | Snippet: "10 extra points per board" for BO3. Weak corroboration only. |
| S80 | very-inky/Cod-Zombie-Health-Calculator https://github.com/very-inky/Cod-Zombie-Health-Calculator | [COMMUNITY] | ACCESSED 2026-12-04 (README only) | Fan tool; says all Black Ops games share default health values; formula +flat increase per round to R9, ×1.1 per round from R10; no defaults or truncation stated. Weak independent support for the health curve. |
| S81 | callofduty.com blog "Call of Duty: Black Ops 3 Zombies — GobbleGum 101" https://www.callofduty.com/blog/archives/call-of-duty-black-ops-3-zombies--gobblegum-101 | [STOCK] (publisher description) | INACCESSIBLE: ECONNRESET twice (2026-12-05) | Would be the best non-code source for gum rules; retry later. |
| S82 | Search snippets on Liquid Divinium / Mega gums (segmentnext.com, sportskeeda.com, escapistmagazine.com) | [COMMUNITY] | PARTIAL (search snippets only, 2026-12-05) | Low reliability; used only to say a meta-currency exists. |
| S83 | Wikipedia "Call of Duty: Black Ops III"; Activision support "Prestige mode in Call of Duty: Black Ops III" | [COMMUNITY] / [STOCK] (support page) | PARTIAL (search snippets only, 2026-12-05) | Zombies has its own XP progression (Wikipedia); 55 ranks + 10 prestiges + Master Prestige are multiplayer numbers. Zombies rank numbers UNKNOWN (UQ-039). |
| S84 | Call of Duty Fandom wiki — BO3 attachment pages, read as wikitext via MediaWiki API https://callofduty.fandom.com/api.php?action=parse (Attachment, Category:Call of Duty: Black Ops III Attachments + its 21 pages, Silencer, Fast Mag, Long Barrel, Stock, Quickdraw Handle, Weapon Kits (Zombies), Weapon Level, KN-44 + 8 `/Attachments` galleries, Template:CoD12 Attachments) | [COMMUNITY] | ACCESSED 2026-12-06 | Attachment list, MP effects/numbers, class lists, ZM kit description (research/weapons/attachments.md). Single wiki; numbers MP-only; internal contradiction on High Caliber (UQ-045). API works where normal page fetch gives HTTP 402 (S27). |
| S85 | mp1st.com "Black Ops 3 Beta – All Weapons, Attachments…" https://mp1st.com/?p=76110 | [COMMUNITY] | ACCESSED 2026-12-06 | Independent list of 12 non-optic attachment names (beta). No effects or numbers. |
| S86 | Prima Games BO3 eGuide, Arsenal > Attachments 1/2 https://primagames.com/eguides/call-of-duty-black-ops-iii-eguide/multiplayer/arsenal/attachments-1 | [COMMUNITY] | INACCESSIBLE: HTTP 403 (2026-12-06) | Official strategy guide; would be the best second source for effects. |
| S87 | gamezo.gg BO3 Zombies attachment guide https://gamezo.gg/?p=65000 | [COMMUNITY] | INACCESSIBLE: HTTP 526 (2026-12-06); search snippet only | Snippet names Rapid Fire, Laser Sight, ELO, Long Barrel as Zombies picks. Weak. |
| S88 | Roblox Creator Docs — Teleport between places https://create.roblox.com/docs/projects/teleport | [ROBLOX] | ACCESSED 2026-12-07 | Official. `TeleportAsync` server-only, `ReservedServerId`, teleport data not secure, retries / `TeleportInitFailed`, Studio Test/Team Test support. No per-call player limit or rate limit stated. |
| S89 | Roblox Engine API — TeleportOptions https://create.roblox.com/docs/reference/engine/classes/TeleportOptions | [ROBLOX] | ACCESSED 2026-12-07 | Official. Routing options mutually exclusive; `ShouldReserveServer` / `ReservedServerAccessCode` deprecated. |
| S90 | Roblox Engine API — SocialService / TeleportService class pages https://create.roblox.com/docs/reference/engine/classes/SocialService | [ROBLOX] | PARTIAL 2026-12-07 | Signatures only (`PromptGameInvite`, `CanSendGameInviteAsync`, `GetPartyAsync`); details collapsed in the fetched text. |
| S91 | Roblox DevForum announcement "Updates to Invites: Joining Friends Just Got Easier" https://devforum.roblox.com/t/updates-to-invites-joining-friends-just-got-easier/2729692 | [ROBLOX] | PARTIAL (search summary, 2026-12-07) | Roblox staff: invite joins land in the inviter's server; full server → join queue; non-start-place rule. Page not fetched directly. |
| S92 | DevForum bug report "Game invites fail based on user's privacy settings" https://devforum.roblox.com/t/game-invites-fail-based-on-users-privacy-settings/4834916 | [COMMUNITY] | PARTIAL (search summary, 2026-12-07) | Invite fails when inviter's join privacy is "No one". |
| S93 | GitHub issue besessener/TowerOfBlox #97 https://github.com/besessener/TowerOfBlox/issues/97 | [COMMUNITY] | PARTIAL (search summary, 2026-12-07) | Claims `GetJoinData().ReferredByPlayerId` identifies the inviter. Low reliability; confirm live. |
| S94 | Roblox Creator Docs — Memory stores https://create.roblox.com/docs/cloud-services/memory-stores | [ROBLOX] | ACCESSED 2026-12-07 | Official. Structures, quotas (64 KB + 1.2 KB × users; 1000 + 120 × CCU req/min), Studio isolation. |
| S95 | Roblox Engine API — MemoryStoreQueue https://create.roblox.com/docs/reference/engine/classes/MemoryStoreQueue | [ROBLOX] | ACCESSED 2026-12-07 | Official. `AddAsync`, `ReadAsync` (count ≤ 100, invisibility), `RemoveAsync`. |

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

## Tier 6 — Game design, Roblox platform and competitors (game-design-researcher, `research/game-design/`)

| # | Source | Origin | Status | Confidence / notes |
|---|---|---|---|---|
| S60 | Roblox Creator Docs — Onboarding https://create.roblox.com/docs/production/game-design/onboarding | [ROBLOX] | ACCESSED 2026-12-04 | Official. Three principles, D1/funnel framing, starter items, goals, "moments of joy". No numeric targets. |
| S61 | Roblox Creator Docs — Onboarding techniques https://create.roblox.com/docs/production/game-design/onboarding-techniques | [ROBLOX] | ACCESSED 2026-12-04 | Official. Visual elements, contextual tutorials, timed hints; don't front-load. |
| S62 | Roblox Creator Docs — Recommended strategies https://create.roblox.com/docs/get-started/strategies | [ROBLOX] | ACCESSED 2026-12-04 | Official. Core loop, goals, social play, cross-platform, monetization tips. |
| S63 | Roblox Creator Docs — Retention analytics https://create.roblox.com/docs/production/analytics/retention | [ROBLOX] | PARTIAL (search snippet only, 2026-12-04) | D1/D7/D30 definitions; D1 + session time first metrics. |
| S64 | Roblox Creator Docs — Funnel events https://create.roblox.com/docs/production/analytics/funnel-events | [ROBLOX] | ACCESSED 2026-12-04 | Official. `LogOnboardingFunnelStepEvent`, server-only, published places only. |
| S65 | Roblox Creator Docs — Content maturity https://create.roblox.com/docs/production/promotion/content-maturity | [ROBLOX] | ACCESSED 2026-12-04 | Official. Label eligibility (Moderate → Select 9–15 + 16+; Restricted → 18+ verified); unrated games restricted. Label descriptors read only in localised snippets. |
| S66 | Roblox Creator Docs — Paid random items https://create.roblox.com/docs/production/monetization/paid-random-items | [ROBLOX] | PARTIAL (search snippets, 2026-12-04) | Odds disclosure, PolicyService restriction. Re-read in full before any shop design. |
| S67 | Roblox Creator Docs — Invite prompts https://create.roblox.com/docs/production/promotion/invite-prompts | [ROBLOX] | ACCESSED 2026-12-04 | Official. `PromptGameInvite`, `LaunchData` ≤ 200 chars. |
| S68 | PocketGamer.biz, "80% of Roblox users are on mobile…" (2025-04-23) https://www.pocketgamer.biz/80-of-roblox-users-are-on-mobile-contributing-46-of-robux-revenue/ | [ROBLOX] (secondary) | ACCESSED 2026-12-04 | Cites Roblox annual report: 2024 DAU mobile 80 % / PC 17 % / console 3 %. Primary report not read → STRONGLY SUPPORTED, not VERIFIED. |
| S69 | Roblox Q2 2025 press release / Q4 2025 shareholder letter (s27.q4cdn.com) | [ROBLOX] | PARTIAL (search snippets only) | DAU figures only; no 2025 device split found. |
| S70 | Mike Booth, "The AI Systems of Left 4 Dead", GDC 2009 (Valve). PDF https://cdn.fastly.steamstatic.com/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf; text mirror https://www.readkong.com/page/the-ai-systems-of-left-4-dead-michael-booth-valve-9664541 | [COMMUNITY] | ACCESSED 2026-12-04 via text mirror (Valve PDF downloaded but not text-extractable here) | Adaptive dramatic pacing: intensity, Build Up / Sustain Peak / Peak Fade / Relax. STRONGLY SUPPORTED (mirror of primary slides). |
| S71 | Valve, "Replayable Cooperative Game Design: Left 4 Dead", GDC 2009 https://cdn.fastly.steamstatic.com/apps/valve/2009/GDC2009_ReplayableCooperativeGameDesign_Left4Dead.pdf | [COMMUNITY] | INACCESSIBLE (binary PDF, no text extraction available, 2026-12-04) | Not used as evidence. |
| S72 | Jonasson & Purho, "Juice It or Lose It", GDC Europe 2012 (GDC Vault https://gdcvault.com/play/1016487 ; YouTube Fy0aCDmgnxg) | [COMMUNITY] | PARTIAL (search snippets only; video not watched) | Background for juice only; no claims cited from it. |
| S73 | Ryan, Rigby & Przybylski (2006), self-determination theory / PENS (selfdeterminationtheory.org summary) | [COMMUNITY] | PARTIAL (search snippets only; paper not read) | Competence / autonomy / relatedness predict enjoyment and future play. HYPOTHESIS until read. |
| S74 | Roblox game page — Project Lazarus: Zombies https://www.roblox.com/games/443406476 | [COMMUNITY] | ACCESSED 2026-12-04 | Observed page text only (description, platforms incl. controller/console). |
| S75 | Roblox game page — Zombie Attack https://www.roblox.com/games/1240123653 | [COMMUNITY] | ACCESSED 2026-12-04 | Observed page text only (friends, boss, rare zombies, group perk). |
| S76 | Roblox game page — Zombie Uprising https://www.roblox.com/games/4972091010 | [COMMUNITY] | ACCESSED 2026-12-04 | Observed: 150+ weapons, battle pass with cases / income boosts, Premium/group +10 % cash and +1,500 start points. |
| S77 | Third-party roundups (thegamer.com, pocketgamer.com, sportskeeda.com, earnaldo.com) | [COMMUNITY] | PARTIAL (search snippets, 2026-12-04) | Low reliability; earnaldo.com (Robux-rewards site) unreliable. Mode / player-count / boss-cadence claims HYPOTHESIS only. |

## Inaccessible / limitations log

| Date | What | Why |
|---|---|---|
| 2026-12-01 | GitHub REST API for ate47/bo3-source | Session-level API restriction (HTTP 403). Worked around with plain `git clone` (works). |
| 2026-12-01 | Mod Tools `share/raw` (S02) | Not installed in the research environment; needs the owner's Windows machine. |
| 2026-12-01 | Modme wiki pages | Only search snippets read so far; full pages not yet fetched. |
| 2026-12-01 | Fandom wiki Barrier page (S27) | HTTP 402 to automated fetch. |
| 2026-12-01 | GameSkinny BO3 guide (S29) | HTTP 403 to automated fetch. |
| 2026-12-04 | nazizombies.fandom.com/wiki/Zombie | HTTP 402 to automated fetch (same as S27). Not used. |
| 2026-12-04 | Valve GDC 2009 PDFs (S70, S71) | Downloaded as binary; no PDF text extraction available in this environment. S70 read via a text mirror; S71 not read. |
| 2026-12-04 | Roblox game pages (S74–S76) | Fetched pages showed "no running experiences" and no player counts / maturity / server size; nothing inferred from that. |
| 2026-12-05 | callofduty.com GobbleGum 101 blog (S81) | ECONNRESET on two fetch attempts. |
| 2026-12-06 | Prima Games eGuide (S86), gamezo.gg (S87) | HTTP 403 / HTTP 526. Fandom read via its MediaWiki API instead of page fetch (S84). |
| S96 | Roblox Engine API — MarketplaceService https://create.roblox.com/docs/reference/engine/classes/MarketplaceService | [ROBLOX] | ACCESSED 2026-12-07 | Official. ProcessReceipt guarantees/limits, BindReceiptHandler, purchase-finished events. |
| S97 | Roblox Creator Docs — Passes https://create.roblox.com/docs/production/monetization/passes | [ROBLOX] | ACCESSED 2026-12-07 | Official. One-time passes, ownership checks, free trials (2026-12-02), "don't save pass benefits". |
| S98 | Roblox Creator Docs — Developer products https://create.roblox.com/docs/production/monetization/developer-products | [ROBLOX] | ACCESSED 2026-12-07 | Official. Price range, receipts, cross-game sales disabled 2026-05-30. |
| S99 | Roblox Creator Docs — Intellectual Property Guidelines https://create.roblox.com/docs/production/publishing/ip-guidelines | [ROBLOX] | ACCESSED 2026-12-07 | Official. Unauthorized IP prohibited and removed; repeat infringers suspended. |

## Tier 6b — Gunsmith research (game-design-researcher, `research/game-design/gunsmith-layout.md`, 2026-12-07)

Call of Duty publisher posts describe other games (not BO3), so they are tagged `[COMMUNITY]`. No game was played and no screenshot was examined.

| # | Source | Origin | Status | Confidence / notes |
|---|---|---|---|---|
| S100 | Activision blog "The Basics of Call of Duty: Modern Warfare: Loadouts" (2019-10) https://blog.activision.com/call-of-duty/2019-10/The-Basics-of-Call-of-Duty-Modern-Warfare-Loadouts | [COMMUNITY] (publisher) | ACCESSED 2026-12-07 | Official. Gunsmith parts (attachments, stats, preview rotate/zoom/pan, customize tab), slot click zooms to the part, hover shows pro/con + stat change, "Equipped" n/5, perk instead of 5th. Says 8 then 7 areas (inconsistent). |
| S101 | callofduty.com "Launch Comms: Weapons Hot… Black Ops 6" https://www.callofduty.com/blog/2024/10/call-of-duty-black-ops-6-launch-comms-weapons-attachments-intel | [COMMUNITY] (publisher) | INACCESSIBLE: ECONNRESET (2026-12-07) | Read via its Blizzard mirror S102. |
| S102 | Blizzard News "Black Ops 6 weapons detail" https://news.blizzard.com/en-us/article/24150101/black-ops-6-weapons-detail | [COMMUNITY] (publisher) | ACCESSED 2026-12-07 | Official. 11 attachment types, 5 points (+3 wildcard), optics shared per class, Global Builds, 4 stat bars bottom-right, Details toggle, expanded stats, firing range, fire mods = parts/ammo. |
| S103 | callofduty.com "Modern Warfare III Gunsmith innovations: Aftermarket Parts" https://www.callofduty.com/en/blog/2023/10/call-of-duty-modern-warfare-III-gunsmith-innovations-aftermarket-parts (+ /au/ mirror) | [COMMUNITY] (publisher) | INACCESSIBLE: timeout x2 (2026-12-07); search snippets only | Snippets: conversion kits, optics with glint / hybrid toggle / thermal, 1x optics no ADS penalty. HYPOTHESIS. |
| S104 | TheGamer "Modern Warfare 2 — A Complete Guide To The Gunsmith" https://www.thegamer.com/call-of-duty-modern-warfare-2-gunsmith-stats-attachments-explained/ | [COMMUNITY] | ACCESSED 2026-12-07 | 9 bars, no numbers, tuning (2 sliders each moving 2 stats), weapon levels 1–20. |
| S105 | GGRecon "Modern Warfare 2 Gunsmith 2.0 explained" https://www.ggrecon.com/guides/modern-warfare-2-gunsmith-2/ | [COMMUNITY] | ACCESSED 2026-12-07 | Platforms/receivers, platform vs universal slots, "Modifications" indicator, 7 bars. |
| S106 | Blizzard News "Modern Warfare II Gunsmith First Look" https://news.blizzard.com/en-us/article/23858186/call-of-duty-modern-warfare-ii-gunsmith-first-look | [COMMUNITY] (publisher) | ACCESSED 2026-12-07 | Official. Receiver slot, platform vs global attachments, firing range. No layout detail. |
| S107 | mp1st "Modern Warfare gun attachments and gun perks listed" https://mp1st.com/news/call-of-duty-modern-warfare-gun-attachments-and-gun-perks-listed-heres-what-we-know-for-each-attachment-slot | [COMMUNITY] | ACCESSED 2026-12-07 | Pre-launch MW2019 list: generic types per slot with trade-offs. Final game had more. |
| S108 | Mein-MMO "Gunsmith in CoD Modern Warfare" https://mein-mmo.de/en/cod-mw-gunsmith-details,376949/ | [COMMUNITY] | ACCESSED 2026-12-07 | ~60 options per gun (~30 pistols), 8 positions + perk, pro/con layout, trade-off principle. |
| S109 | Activision blog "Call of Duty: Mobile Gunsmith" (2020-08) https://blog.activision.com/call-of-duty/2020-08/Call-of-Duty-Mobile-Gunsmith | [COMMUNITY] (publisher) | ACCESSED 2026-12-07 | Official. 9 slots incl. ammunition + perk, 5 equipped, blueprints. No phone-UI detail. |
| S110 | Search snippets on stat display: sportskeeda (Warzone green/red), attackofthefanboy (Cold War detailed stats, page 403), Vanguard hover deltas, ggrecon "MW2 players call for better weapon stats" | [COMMUNITY] | PARTIAL (snippets, 2026-12-07) | HYPOTHESIS only. |
| S111 | Search snippets on MW2019 optic types: xfire Warzone attachment pages, mp1st "all optics showcased", mp1st reticle guide | [COMMUNITY] | PARTIAL (snippets, 2026-12-07) | Hybrid / canted hybrid / thermal hybrid / variable zoom / 8x sniper scope. HYPOTHESIS. |
| S112 | Phantom Forces: Fandom wiki item pages (Suppressor, Muffler, Green Laser, Extended Barrel…) https://roblox-phantom-forces.fandom.com ; IMFDB https://imfdb.org/wiki/Phantom_Forces and Talk page | [COMMUNITY] | PARTIAL (snippets); Fandom API HTTP 402, IMFDB HTTP 403 (2026-12-07) | Slots optic/barrel/underbarrel/other(/ammo); unlocks by kills with the gun or credits. Numbers may be stale. |
| S113 | Bad Business: progameguides patch notes https://progameguides.com/roblox/roblox-bad-business-patch-notes/ ; tryhardguides "New Val attachments" | [COMMUNITY] | PARTIAL (snippets, 2026-12-07) | Per-gun attachments, gun-specific optics. Menu layout not found. |
| S114 | DevForum "FPS Game Devlog #19 — Attachments" https://devforum.roblox.com/t/fps-game-devlog-19-attatchments/1101571 | [COMMUNITY] | ACCESSED 2026-12-07 | One Roblox dev's grouping: barrel (muzzle devices), underbarrel (grips, lasers), other (ammo, conversions). No UI. |
| S115 | Roblox Creator Docs — Cross-platform development https://create.roblox.com/docs/projects/cross-platform | [ROBLOX] | ACCESSED 2026-12-07 | Official. Scale + AnchorPoint, ViewportDisplaySize, @PreferredInputTouch, input hints, safe areas, emulators. No numeric touch-target minimum. |
| S116 | ResetEra thread "Infinity Ward — How we designed Gunsmith 2.0" https://www.resetera.com/threads/infinity-ward-how-we-designed-gunsmith-2-0-for-modern-warfare-2.632012/ | [COMMUNITY] | ACCESSED 2026-12-07 (forum only; the linked YouTube video was NOT watched) | Secondhand reactions only. Not used as evidence for layout. |
| S117 | Search snippets on MW3 conversion kits / optics: destructoid (page 403), oneesports, game8 (403) | [COMMUNITY] | PARTIAL (snippets, 2026-12-07) | HYPOTHESIS. |

## Tier 6c — Gap list 2026-12-10 (game-design-researcher)

| # | Source | Origin | Status | Confidence / notes |
|---|---|---|---|---|
| S118 | Roblox Creator Docs — Discovery https://create.roblox.com/docs/discovery.md | [ROBLOX] | ACCESSED 2026-12-10 | Official. Home signals (play-through, first-play bounce, play days, playtime, co-play days); a custom thumbnail is required. |
| S119 | Roblox Creator Docs — Kids and Select https://create.roblox.com/docs/production/publishing/kids-and-select | [ROBLOX] | ACCESSED 2026-12-10 | Official. 16+ trial phase first. Contradiction: fetched page says 100 plays / 50,000 R$ review fee; a search snippet said 500 / 100,000. Re-check on the live page. |
| S120 | Roblox Creator Docs — Player data and purchasing https://create.roblox.com/docs/cloud-services/data-stores/player-data-purchasing | [ROBLOX] | ACCESSED 2026-12-10 | Official. Session locking; a failed load must not be written back. |
| S121 | Roblox Creator Docs — Onboarding https://create.roblox.com/docs/production/game-design/onboarding | [ROBLOX] | ACCESSED 2026-12-10 | Official. First minutes, funnels, quick first reward. |
| S122 | Roblox Creator Docs — Experience events https://create.roblox.com/docs/production/promotion/experience-events · Private servers https://create.roblox.com/docs/production/monetization/private-servers.md | [ROBLOX] | ACCESSED 2026-12-10 | Official. |
| S123 | Zombie Uprising update log https://devforum.roblox.com/t/ussf-zombie-uprising-updates-and-roadmap/564488 | [COMMUNITY] (developer) | ACCESSED 2026-12-10 | Prestige, daily missions, skins, third-person setting, touch button size, map vote. Read through a summary. |
| S124 | Michael's Zombies page https://www.roblox.com/games/8054462345 | [COMMUNITY] | ACCESSED 2026-12-10 | Event maps, private servers with admin commands. Page snapshot looked old. |
| S125 | Wikipedia "Call of Duty: Black Ops III" https://en.wikipedia.org/wiki/Call_of_Duty:_Black_Ops_III | [COMMUNITY] | PARTIAL 2026-12-10 | First 100k characters. Zombies XP, weapon kits, gums, map list. |
| S126 | Search summaries only: Hunty Zombie codes, Those Who Remain perks, friend referral announcement https://devforum.roblox.com/t/announcing-the-new-friend-referral-system-for-your-experiences/3623795 | [COMMUNITY] / [ROBLOX] | PARTIAL 2026-12-10 | HYPOTHESIS. Fandom Zombies page: HTTP 402. |

Also not accessible 2026-12-07: GamesRadar "Modern Warfare gunsmith system" (body truncated in fetch), Sportskeeda "Black Ops 6 Gunsmith explained" (HTTP 405).
