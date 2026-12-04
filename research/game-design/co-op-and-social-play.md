# Co-op and social play

> Status: DRAFT · Last updated: 2026-12-04 · Author/agent: game-design-researcher
> Overall confidence: HYPOTHESIS (design reasoning) with [ROBLOX] doc facts STRONGLY SUPPORTED

## 1. Subject
Shared goals, roles, revives, griefing resistance, scaling by player count, joining friends and late joins.

## 2. Explanation
On Roblox, "Friends play together" and creators are told not to restrict socialising (S62). Co-op works when players need
each other (revives, shared objectives) and when nobody can ruin the run for others.

What exists: last stand + teammate revive (D-024), point penalties on bleed-out (BO3 rule), BO3 player-count scaling for
counts and spawn delay, boss health scales with players (D-040), shared quest (D-046), visible lean (D-048), per-game stats
in the player list (D-050). What does not exist: in-game friend invite, a dead-player spectate camera, pings / quick
callouts, late-join catch-up, any multi-client playtest.

## 3. Evidence
- Roblox: design for group play; "Don't restrict socialization"; space maps so players don't spread too thin —
  [ROBLOX] STRONGLY SUPPORTED — S62.
- Invite prompts: `SocialService:CanSendGameInviteAsync` (pcall) then `PromptGameInvite(player, ExperienceInviteOptions)`;
  `LaunchData` up to 200 chars, read with `Player:GetJoinData()`, may take "a few seconds to appear" — [ROBLOX] STRONGLY
  SUPPORTED — S67.
- Late joiners receive `START_POINTS` (500) whatever the round (`EconomyService.luau :: join`) — [ROBLOX] VERIFIED (code).
- Dead players see "SPECTATE YOUR TEAM" text but no spectate camera code was found (grep "spectat" 2026-12-04 → only
  that label) — [ROBLOX] HYPOTHESIS (search-based; confirm in Studio).
- Friendly-fire griefing is not possible: rockets never hurt players (D-039), Bloater burst hurts players but is caused by
  zombies (D-044) — [ROBLOX] VERIFIED from decisions. Other grief vectors (opening doors early, wasting the box, taking
  power-ups) are shared-economy choices, not exploits — [HYPOTHESIS].
- No 2-client or 4-client playtest has run (next-10 items 7, 20) — [ROBLOX] VERIFIED.
- Valve's co-op design talk (S71) could not be read — INACCESSIBLE.

## 4. Sources and URLs
S62, S67, S71 (inaccessible). Internal: decisions.md D-024, D-039, D-040, D-044, D-046, D-050.

## 5. Relevant code references
- `implementation/server/PlayerStateService.luau` (down, revive, bleed-out, respawn at round end).
- `implementation/server/EconomyService.luau :: join`.
- `implementation/client/Hud/LastStandHud.luau` (dead-state text).

## 6. Verified behaviour
None in multiplayer (no multi-client test yet).

## 7. Assumptions
- A friend who joins at round 15 with 500 Blood and a pistol cannot contribute and may leave — [HYPOTHESIS].
- Dead players waiting a full round with no camera control get bored — [HYPOTHESIS].
- Mobile players cannot type quickly, so non-text callouts matter — [HYPOTHESIS] (mobile share from S68).

## 8. Unknowns
- BO3's rule for late-join points (HAND-OFF to bo3-researcher).
- Max server size chosen for the place (not set in docs).

## 9. Roblox implementation considerations
- Invite button in the pause/menu and on the game-over card (S67), with LaunchData to spawn the friend near the inviter.
- Late-join catch-up: grant Blood scaled to the current round (value from research), starter gun upgrade.
- Spectate camera for Dead players (cycle teammates; client-only).
- Ping / callout wheel (point at a spot: "zombies", "here", "need revive"); text-free for mobile and gamepad.
- Keep everything server-authoritative (CLAUDE.md); invites and pings are presentation plus validated intent.
