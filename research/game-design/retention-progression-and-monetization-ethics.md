# Retention through fun, progression and fair monetization

> Status: DRAFT · Last updated: 2026-12-04 · Author/agent: game-design-researcher
> Overall confidence: HYPOTHESIS for proposals; [ROBLOX] policy facts STRONGLY SUPPORTED (doc snippets cross-checked) or as labelled

## 1. Subject
Why players come back (mastery, variety, goals, social play), what long-term progression fits a round-based shooter,
and which monetization is allowed by our ethics rule and Roblox policy.

## 2. Explanation
Self-determination research on games links enjoyment and continued play to three needs: **competence** (getting better),
**autonomy** (meaningful choices), **relatedness** (playing with others) (S73). These map well to a Zombies game: mastery of
movement and routes, build choices (guns, perks, box, forge), and co-op. Roblox adds: give short-, mid- and long-term goals
and show them clearly (S60, S62).

Ethics (project `game-feel` skill): no FOMO timers, no streak guilt, no loss-aversion tricks, no pay-to-win, no paid
random rewards. Our in-game box is paid with earned Blood only; it must never be bought with Robux.

## 3. Evidence
- SDT/PENS: autonomy, competence and relatedness need satisfaction predicted enjoyment and future play (Ryan, Rigby,
  Przybylski 2006) — [COMMUNITY] HYPOTHESIS (search snippets only; paper not read) — S73.
- Roblox: short-, mid-, long-term goals shown prominently; "moments of joy"; starter items/currency — [ROBLOX] STRONGLY
  SUPPORTED — S60.
- Roblox monetization tips: multiple price points, starter pack, consumables, clear storefront — [ROBLOX] STRONGLY
  SUPPORTED — S62. (Consumables and starter packs are only acceptable for us if they are cosmetic.)
- Paid random items: rules cover items bought with Robux directly or with in-game currency bought with Robux; odds must be
  disclosed before purchase; `PolicyService` must block ineligible users (`ArePaidRandomItemsRestricted`) — [ROBLOX]
  PARTIAL (search snippets of the official page, not fully read) — S66.
- A competitor's store page lists a battle pass with "cases" and "income boosts", and Premium/group members get +10 %
  cash and +1,500 starting points (Zombie Uprising, observed 2026-12-04) — [COMMUNITY] VERIFIED observation — S76. Under our
  ethics rule these are examples to **avoid** (paid gameplay power, random cases).
- Current persistence in our game: settings only (D-049) — [ROBLOX] VERIFIED.

## 4. Sources and URLs
S60, S62, S66 https://create.roblox.com/docs/production/monetization/paid-random-items, S73, S76.

## 5. Relevant code references
- `implementation/server/StatsService.luau` (per-game stats, reset on GameStarted).
- `implementation/server/SettingsService.luau` (DataStore pattern that a stats/profile store can reuse).

## 6. Verified behaviour
- No monetization code exists (grep 2026-12-04: no MarketplaceService / GamePass / BadgeService).

## 7. Assumptions
- Lifetime stats, badges and earned cosmetics are enough loop-3 glue for a small co-op game — [HYPOTHESIS].
- Earned weapon camos (by kills/headshots per gun) are a proven genre pattern for mastery goals — [HYPOTHESIS] (no
  source read for it in this pass).

## 8. Unknowns
- Exact current paid-random-items wording (S66 not fully read) — re-read before any shop design.

## 9. Roblox implementation considerations
Ethical progression set (proposals, design → `roblox-architect`):
1. Saved lifetime stats + personal bests (highest round per map, boss kills, quest completions).
2. Badges for milestones (first door, round 10, round 20, boss kill, quest done). Badges are free to award.
3. Cosmetic unlocks earned by play only: weapon finishes by kills/headshots per gun, calling cards, kill effects.
4. Monetization (later, owner choice): cosmetic-only items, private servers, optional supporter cosmetic. **Never**:
   Blood boosts, extra start points, perks, guns, revives, Robux box spins, random paid cases, or timed FOMO offers.
