# Game audit — Stains of Blood

Owner: `game-design-researcher`. Scores 0–5 against game-design fundamentals. Proposals only; nothing here is APPROVED.
Scale: 0 missing · 1 placeholder / blocked · 2 exists, clear problems · 3 solid on paper, unverified by play · 4 verified
good in play with small gaps · 5 verified strong.

## Update 2026-12-10 (code check + web research, nothing played)

Only rows whose evidence changed. Still capped at 3 without a human full run. Older "missing" claims below are out of date.

| # | Fundamental | Was | Now | Evidence (read in code) | Judgement |
|---|---|---|---|---|---|
| 3 | Session-to-session | 3 | 2 | `ProfileService`, `CosmeticsService`, `CamoService`, `KitService`, `DailyService` set `loaded = true` even when the load failed, then `SetAsync` over the real save | Progress can be wiped by one bad load; fix before publishing |
| 10 | Social | 3 | 3 | Ping (D-123), lobby and party (D-117) built; `LobbyConfig` place ids are 0; late joiners still get start points only (`EconomyService.join`) | Built, not usable live yet |
| 12 | Variety | 3 | 3 | 4 zombie maps, 3 story chapters, 2 PvP modes on 1 map | Much more, still unplayed |
| 15 | Discovery | 0 | 1 | Icon + thumbnails drawn (2026-12-07 store art); not published | A custom thumbnail is required for Home (S118); under-16 reach needs review (S119) |
| 19 | Audio | 1 | 2 | `SoundConfig` filled from the Roblox library, `GameSounds` wired; no music, no hound / power-up / perk / door / trap sound | No longer silent; mood music missing |

Lowest now: Discovery 1/5; then Session-to-session, Audio, Mobile, Performance 2/5.

## Update 2026-12-06 (paper re-score, nothing played)

Only rows whose evidence changed. Still capped at 3 (no human full run). Re-score properly after next-steps #2 / #18.

| # | Fundamental | Was | Now | Why |
|---|---|---|---|---|
| 3 | Session-to-session | 1 | 3 | Saved stats, leaderboard, badges (D-079), XP + 60 ranks (D-098), daily challenges (D-099), camos (D-100); all need a published place (DataStore) |
| 4 | Difficulty and pacing | 2 | 3 | Easy/Normal/Hard (D-094), Foreman mini-boss on R10/R17 (D-093) gives an earlier climax |
| 5 | Onboarding | 1 | 3 | Hints + next-goal line (D-080); round 1 waits for PLAY (D-053) |
| 6 | Readable goals | 2 | 3 | Next-goal line (D-080) |
| 10 | Social | 1 | 3 | Invite button, team scoreboard, teammate outlines (D-078); end-of-game scoreboard (D-101) |
| 12 | Variety | 3 | 3 | Much more (3 zombie maps, PvP x2 modes, Spitter, Hound Night, traps, quests, secrets) but unplayed |
| 13 | Mobile + gamepad | 1 | 2 | Device Simulator pass (D-084), aim assist (D-086); not on a real phone; new HUD since then unchecked |
| 20 | Boss / climax | 2 | 3 | Blood rite final boss (D-092) + Foreman mini-boss (D-093); Foreman model still placeholder |

Unchanged and still the weakest: **Audio 1/5** (0 sound ids), **Discovery 0/5** (not published), **Performance 2/5**
(not re-measured since many systems were added). Biggest risk now: feature count far ahead of playtesting.

## Audit 2026-12-04

**Method.** Read CLAUDE.md, `project-management/` (progress, next-10-steps, decisions D-000…D-051, run reports,
asset-handoff, roadmap), `architecture/fun-pack.md`, and targeted parts of `implementation/` (configs, services by
search). Web research in `research/game-design/` (7 docs). **Nothing was played by me.** Observed = read in docs/code or
on a web page; Assumed = my reasoning. Because no human has played a full run, no row scores above 3.

| # | Fundamental | Score | Reason (one line) | Evidence (observed) | Judgement (assumed) |
|---|---|---|---|---|---|
| 1 | Core loop — moment-to-moment (shoot, move, earn) | 3/5 | Deep feel work coded, but silent and never felt by a human in a full run | D-014/018/019/020/038/051; asset-handoff.md has 0 uploads; all SoundConfig ids empty | Shooting without sound loses much of its punch; likely the single biggest feel gap |
| 2 | Core loop — round-to-round (spend Blood, build up) | 3/5 | Full BO3-style economy and buy set exists; unplaytested on Zone-7 | D-023, D-025, D-028, D-041, D-043; D-035 "NOT playtested" | Rich on paper; balance of prices vs income unknown |
| 3 | Core loop — session-to-session | 1/5 | Only settings persist; stats reset each game | D-049, D-050 ("saved lifetime stats … later") | No reason to return tomorrow except the game itself |
| 4 | Difficulty curve and pacing | 2/5 | BO3 curve copied as-is; final boss only at R25; no within-round relax; no data | RoundConfig; BossConfig.FINAL_ROUND 25; D-044; no playtest reports | R1–4 may be slow and R15–25 a grind; est. 35–50 min solo to the boss (HYPOTHESIS, core-loop doc) |
| 5 | Onboarding / first 5 minutes | 1/5 | No hints or objectives; round can start behind the menu | No tutorial code (search); next-10 item 8; Config `DEBUG_AUTOSTART_ROUND = true` | New Roblox players don't know Zombies conventions (repair, wall guns, doors, power) |
| 6 | Readable goals ("what do I do next?") | 2/5 | Prices on prompts, minimap, quest line; no next-goal cue | HUD v2 (D-036), FunHud quest line (fun-pack §4) | Fine for BO3 veterans, unclear for others |
| 7 | Feedback / juice | 3/5 | Hit markers, popups, ragdolls, blood, hit-stop, combos coded; audio missing | D-020, D-038, D-047; fun-pack "combo popups NOT checked" | Visual juice is strong on paper; audio half absent |
| 8 | Threat readability / fair deaths | 2/5 | Boss slam telegraphed, variants highlighted; zombies make no sound; stuck zombies reported | D-040, D-044; next-10 item 13 (stuck for 12 s) | Hits from behind with no audio cue will feel unfair |
| 9 | Co-op: shared goals, revives, scaling | 3/5 | Revive, bleed-out, scaling, shared quest exist; never tested with 2+ clients | D-024, D-040, D-046; next-10 items 7, 20 | Good BO3 base; untested |
| 10 | Social: joining friends, late join, dead time | 1/5 | No invite flow; late joiners get 500 Blood at any round; no spectate camera found | EconomyService `join`; LastStandHud dead text only | Friends joining late can't help; dead players idle |
| 11 | Fail states and comebacks | 3/5 | Last stand, solo Second Wind, power-ups, Purge; game over restarts at R1 | D-024, D-028, D-043, D-022 | Reasonable; long runs lost to one mistake may sting (no checkpoint) |
| 12 | Variety / replayability | 3/5 | 16 weapons + wonder weapon, box, specials, power-ups, quest, boss; one real map | D-034, D-039, D-044, D-045, D-046 | Strong for one map; one map limits replay |
| 13 | Roblox: mobile + gamepad | 1/5 | Touch buttons "best effort, UNVERIFIED"; gamepad pass pending; ~80 % of Roblox DAU on mobile (2024) | WeaponController / MovementController comments; next-10 item 16; S68 | Biggest audience reach risk |
| 14 | Roblox: performance | 2/5 | Benchmark client 35.8 avg / 14.8 min FPS (T6 FAIL); 4-player untested | progress.md 2026-12-01; next-10 item 20 | Phones will be worse |
| 15 | Roblox: discovery and first impression | 0/5 | Not published; no icon, thumbnails, description | next-10 item 12 (publish private place) | Expected at this stage; blocks D1 data |
| 16 | Content-maturity compliance | 3/5 | Moderate target with heavy blood off; questionnaire not done | D-038, FxSettings; S65 | On track if questionnaire is honest |
| 17 | Retention ethics (no dark patterns) | 5/5 | No timers, streak guilt or paid power anywhere | No MarketplaceService/GamePass/BadgeService (search); game-feel ethics rule | Keep it that way when adding progression |
| 18 | Fair monetization readiness | — (not scored) | No monetization exists yet | Search 2026-12-04 | Not needed before fun is proven |
| 19 | Audio and atmosphere | 1/5 | Lighting and fog done; zero sounds or music live | D-035 lighting; asset-handoff empty; SoundConfig `GAME_OVER = ""` | Horror mood depends heavily on audio |
| 20 | Boss / climax moment | 2/5 | Boss rules built; placeholder model; reachable only at R25 | D-040; run-report 2026-12-02b (model rejected); next-10 item 11 | Few players will see it; looks like a big zombie |

**Fundamentals scored:** 19 (row 18 not scored). **Lowest:** Discovery 0/5 (expected pre-publish); lowest actionable now:
Session-to-session, Onboarding, Social, Mobile, Audio (1/5 each).

**Biggest unknown:** no human has played a full run on Zone-7 or with 2+ players. The next audit should be re-scored from a
measured playtest (time to first kill, time per round, round reached, death causes, session length).
