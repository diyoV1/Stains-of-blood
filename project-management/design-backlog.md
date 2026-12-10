# Design backlog — Stains of Blood

Owner: `game-design-researcher`. **Proposals only** until the owner picks them (no item here is APPROVED). Ranked by player
impact vs effort. Impact H/M/L = how much it changes a real player's experience; Effort S/M/L = rough build size.
Items already in `project-management/next-10-steps.md` are marked **(in next-steps #n)**; this backlog only ranks them, it
does not change that file. Last updated: 2026-12-10 (audit update of the same date in `game-audit.md`).

## Current ranking (2026-12-10) — PROPOSED, owner picks

| Rank | Item | Impact | Effort | Audit row | Evidence | Suggested owner |
|---|---|---|---|---|---|---|
| 1 | **Save safety**: a failed load must never overwrite the save; then session locking / `UpdateAsync` | H | S–M | 3 | `implementation/server/ProfileService.luau` load / save (same in Cosmetics, Camo, Kit, Daily); S120 | roblox-architect → luau-developer |
| 2 | **First full playtest** in Studio (all maps, story 1–3), bug list | H | S | all | No playtest report in `tests/reports/` | owner + qa-engineer |
| 3 | **Publish + ids** (lobby place, passes, badges) and the maturity questionnaire | H | S | 15 | `LobbyConfig`, `CosmeticsConfig.PASS_IDS`, `ProfileConfig.BADGES` all 0; S119 | owner |
| 4 | **2–4 player test** (revive, ping, lobby, PvP hits) | H | S | 9, 10 | D-102, D-117, D-123 unverified | owner + qa-engineer |
| 5 | **Phone, controller and performance pass** | H | M | 13, 14 | Client 35.8 FPS avg in the only benchmark (2026-12-01) | qa-engineer → luau-developer |
| 6 | **First-minute tutorial + analytics funnel** | H | M | 5 | `GuideConfig` has 6 text hints; no AnalyticsService; S118, S121 | roblox-architect |
| 7 | **Music + missing sounds** (menu, round, boss, cutscene, hounds, power-ups) | H | S–M | 19 | `SoundConfig` / `GameSounds` have no music slot | asset-uploader flow |
| 8 | **Late-join points + story checkpoints** | M | S–M | 10, 11 | `EconomyService.join`; `StoryService` GameStarted → `beginChapter` | roblox-architect |
| 9 | **Small leftovers**: boss / daily sigils, titles and emblems in matches, PvP rewards | M | S | 3 | `CosmeticsService.award` "boss" / "daily" never called; no `Cos_` use in `client/Hud` | luau-developer |
| 10 | **Real zombie animations + boss model** | M | M | 7, 20 | `ZombiePresentationLogic.ANIMATION_IDS` (stock R6); `BossConfig` comments | content-pipeline |

Later ideas: team PvP mode + second PvP map, weekly challenge run with its own leaderboard, private servers, game events,
friend-invite rewards, vote-kick and AFK handling, dual pistols, colour-blind / subtitle settings.
Avoid: income boosts, paid random rewards, login-streak guilt.

## Old ranking (2026-12-04) — many rows are now done, kept for history

| Rank | Item | Impact | Effort | Fundamental (audit row) | Evidence | Suggested owner |
|---|---|---|---|---|---|---|
| 1 | **Make the game audible**: upload the 45 picked sounds, wire guns, zombie groans/attack cues, round start/end stingers, box/forge/boss/power-up sounds | H | S (owner upload) + S (wiring) | 1, 7, 8, 19 | asset-handoff.md empty; SoundConfig ids empty | Owner (upload) → luau-developer **(in next-steps #9, #18)** |
| 2 | **First measured playtest**: solo + 2 clients on Zone-7; record time to first kill / purchase / door, time per round, round reached, death causes, "felt bad" notes | H | S | all (unlocks re-scoring) | No `tests/reports/playtest-*`; fun-pack unchecked items | qa-engineer (plan) + owner **(in next-steps #6, #7)** |
| 3 | **Round 1 only after PLAY** (+ debug autostart off for real play) | H | S | 5 | next-10 item 8; Config `DEBUG_AUTOSTART_ROUND = true` | roblox-architect → luau-developer **(in next-steps #14)** |
| 4 | **Mobile + gamepad pass**: Device Emulator then a real phone; touch layout, button sizes, prompts, menus; Low graphics default on phones; consider light aim help on touch/gamepad (research first) | H | M | 13, 14 | ~80 % mobile DAU 2024 (S68); touch layout UNVERIFIED; next-10 #16 | qa-engineer + ui-ux-design flow → luau-developer **(partly in next-steps #16)** |
| 5 | **Contextual onboarding hints + next-goal line**: once-per-player world/HUD hints (repair, wall gun, door, box, power, revive), "Next: …" line under the round | H | M | 5, 6 | S60, S61; no hint code | roblox-architect (design) + level-designer (start-room teaching space) |
| 6 | **Shorter run option / earlier climax**: final round choice at start (e.g. 10 / 15 / 25) or a mid-boss earlier, so one sitting reaches a climax | H | M | 4, 20, 3 | Est. 35–50 min solo to R25 (HYPOTHESIS); BossConfig 25 | roblox-architect; values via game-feel flow (no feel-tuning skill exists yet) |
| 7 | **4-player performance + FPS fix**: find the cause of 14.8 min FPS; test 4 players × 24 zombies | H | M | 14 | Benchmark T6 FAIL; next-10 #20 | qa-engineer → roblox-architect **(in next-steps #20)** |
| 8 | **Publish a private test place + maturity questionnaire** (Moderate) — unlocks DataStore, analytics, real multiplayer | H | S | 15, 16 | next-10 #12, #20; S65 | Owner **(in next-steps #12)** |
| 9 | **Join-friends kit**: invite button (SocialService, LaunchData spawns friend near inviter), late-join Blood catch-up scaled to round, spectate camera for Dead players | H | M | 10, 9 | S67; EconomyService `join` gives 500 at any round; no spectate code | roblox-architect; bo3-researcher (late-join rule) |
| 10 | **Ethical progression v1**: saved lifetime stats + personal bests, milestone badges, earned-only cosmetic weapon finishes | H | M | 3, 17 | D-050 note; S60/S73 | roblox-architect (DataStore design reusing D-049 pattern) |
| 11 | **Fix stuck zombies** (stuck 12 s in test arena) and check Zone-7 routes | M | S | 8, 4 | next-10 #13; D-035 pathing notes | luau-developer / level-designer **(in next-steps #13)** |
| 12 | **Onboarding funnel analytics**: Joined → PLAY → first kill → first purchase → R3 → first door → R5 → R10 | M | S | 5 | S64 (server-only, published places) | roblox-architect → luau-developer |
| 13 | **Pacing beats**: round-start quiet beat + music cue, last-zombie stinger; review R1–4 speed and R15–25 grind with playtest data | M | S–M | 4, 19 | S70 (L4D build-up/peak/relax) | game-feel flow; bo3-researcher (BO3 round music timing, optional) |
| 14 | **Boss model + earlier boss sighting** (legal CC0/CC-BY model; consider a weaker early appearance) | M | M | 20 | run-report 2026-12-02b; next-10 #11 | Owner (model) → content-pipeline / asset-uploader **(in next-steps #11)** |
| 15 | **Ping / callout wheel** (no typing; mobile + gamepad friendly) | M | M | 9, 10 | Mobile share S68; no ping code | roblox-architect + ui-ux-design |
| 16 | **Difficulty modes** (Normal / Hard) as a transparent alternative to hidden adaptation | M | M | 4, 12 | Competitor modes (S77, snippet only) | roblox-architect |
| 17 | **Credits screen** for CC-BY assets (licence requirement before publishing) | L (player) / H (legal) | S | 16 | next-10 #17 | luau-developer **(in next-steps #17)** |
| 18 | **Second map** after Zone-7 feedback | M | L | 12 | next-10 #19 | level-designer **(in next-steps #19)** |
| 19 | **Fair monetization plan** (later): cosmetic-only items, private servers; explicitly no Blood boosts, extra start points, paid box spins, cases or FOMO offers | L now | S (doc) | 18, 17 | S66, S76 (competitor income boosts = avoid) | game-design-researcher (doc) → owner |

## Notes
- Ranks 1–3 are cheap and unblock everything else; most of ranks 4–10 need ranks 2 and 8 first (data, publishing).
- Values (round counts, hint timings, catch-up Blood) are recommendations only; tuning goes through the `game-feel` skill
  flow. Dedicated `feel-tuning` / `weapon-balancing` skills do not exist yet.
