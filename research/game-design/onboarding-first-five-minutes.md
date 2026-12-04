# Onboarding: the first five minutes

> Status: DRAFT · Last updated: 2026-12-04 · Author/agent: game-design-researcher
> Overall confidence: STRONGLY SUPPORTED for Roblox guidance ([ROBLOX] official docs read); HYPOTHESIS for our gaps

## 1. Subject
First-time user experience (FTUE): time to first fun, teaching through play, readable goals, and how Stains of Blood's
first minutes look today.

## 2. Explanation
Roblox defines onboarding as the first few minutes and measures it with Day-1 retention and a player funnel. Its three
principles: teach the essentials, get to the fun quickly, leave players wanting more (S60). It recommends world-space
visual cues, just-in-time (contextual) tutorials and timed hints over long up-front tutorials (S61).

Our first minutes today (from code and docs, not observed with a new player): main menu with PLAY/SETTINGS → spawn with
a pistol and 500 Blood → round 1 (6 walkers solo). Prompts show prices (doors, wall guns, perks, box). There is no hint
system, no objective line, no "what next" cue. With `DEBUG_AUTOSTART_ROUND` on, the round starts while the player is still
in the menu and can down them behind it (next-10-steps item 8).

## 3. Evidence
- "Teach the essentials", "Get to the fun quickly", "Leave players wanting more"; explain the core loop "what to do and
  why"; end onboarding with a designed "moment of joy" — [ROBLOX] STRONGLY SUPPORTED — S60.
- Techniques: visual elements in the world (arrows, particles, trails) are more prominent than text; contextual
  tutorials "triggered by normal play, such as entering a new map zone or picking up a new weapon"; timed hints shown once,
  only to struggling players; do not front-load instructions — [ROBLOX] STRONGLY SUPPORTED — S61.
- Players should understand the appeal within "the first few minutes"; tutorials short, contextual, interactive —
  [ROBLOX] STRONGLY SUPPORTED — S62.
- Funnel events (`AnalyticsService:LogOnboardingFunnelStepEvent`) are server-only, published places only, and unlock a
  Funnel page to find drop-off steps — [ROBLOX] STRONGLY SUPPORTED — S64.
- No tutorial / hint / onboarding code in `implementation/` (grep 2026-12-04: matches only "hint" labels in the downed
  screen) — [ROBLOX] VERIFIED by search.
- Round can start behind the menu when the debug flag is on — [ROBLOX] VERIFIED (next-10-steps item 8, Config line 375
  `DEBUG_AUTOSTART_ROUND = true`).

## 4. Sources and URLs
S60 https://create.roblox.com/docs/production/game-design/onboarding · S61
https://create.roblox.com/docs/production/game-design/onboarding-techniques · S62
https://create.roblox.com/docs/get-started/strategies · S64 https://create.roblox.com/docs/production/analytics/funnel-events

## 5. Relevant code references
- `implementation/server/RoundService.luau` (auto start on first join), `implementation/shared/RoundConfig.luau` (AUTO_START, START_DELAY 5).
- `implementation/server/EconomyService.luau :: join` (START_POINTS).
- `implementation/client/Hud/LastStandHud.luau` (only "hint" text in the game).

## 6. Verified behaviour
- No onboarding system exists (code search). Not observed with a real new player.

## 7. Assumptions
- New Roblox players do not know BO3 conventions (repair windows for points, wall guns, doors open new areas, box,
  power) — [HYPOTHESIS]; the genre is niche to them.
- Round 1 with 6 walkers and 500 Blood is a gentle start; the risk is boredom/confusion, not difficulty — [HYPOTHESIS].

## 8. Unknowns
- Actual time to first kill, first purchase, first door (needs playtest + funnel).

## 9. Roblox implementation considerations
Proposed (design → `roblox-architect`, UI → `ui-ux-design`, start-room layout → `level-designer`):
1. Round 1 starts only after the player presses PLAY (already next-10 item 14).
2. Contextual hints, once per player (saved flag with the D-049 settings store): first window being torn ("Hold F to
   repair: +10 Blood"), first time with ≥ 500 Blood near a wall gun, first time with enough Blood for a door, first box,
   power off at the forge, teammate downed ("Hold F to revive").
3. Objective line under the round number: "Next: open a door (750)" style, derived from cheapest useful purchase.
4. A "moment of joy" around round 3–5: first special zombie or guaranteed first power-up — tunable, frequency only.
5. Onboarding funnel events: Joined → Pressed PLAY → First kill → First purchase → Round 3 → First door → Round 5 →
   Round 10.
