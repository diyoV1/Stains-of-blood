# Roblox platform factors for a wave-survival shooter

> Status: DRAFT · Last updated: 2026-12-04 · Author/agent: game-design-researcher
> Overall confidence: STRONGLY SUPPORTED for listed [ROBLOX] facts; HYPOTHESIS for implications

## 1. Subject
Devices, content maturity, discovery, analytics and session factors that shape design priorities on Roblox.

## 2. Explanation
Most Roblox players are on phones; content maturity labels decide who can even find the game; an unrated game is
restricted; analytics (D1, session time, funnels) only exist for published places. A game that is great on PC with a
mouse but awkward on touch will lose most of its potential audience.

## 3. Evidence
- 2024 average DAU device split: mobile 80 %, PC 17 %, console 3 % (82.9 M DAU) — [ROBLOX] STRONGLY SUPPORTED
  (PocketGamer.biz, 2025-04-23, citing Roblox's annual report; primary report not read) — S68.
- Q2 2025 DAU 111.8 M (+41 % YoY) — [ROBLOX] PARTIAL (search snippet of the press release) — S69.
- Maturity: Minimal/Mild → eligible for Roblox Kids (5–8) and Select (9–15); **Moderate → Select (9–15) and standard
  Roblox (16+)**; Restricted → age-verified 18+ only; a game with no ratings has restricted playability for all players —
  [ROBLOX] STRONGLY SUPPORTED — S65 (official page read 2026-12-04).
- The content-maturity page does not map exact blood/violence levels to labels; Roblox bans "realistic depictions of
  extreme gore" — [ROBLOX] STRONGLY SUPPORTED — S65. Label descriptors (Moderate: "light realistic blood") come from
  search snippets of localised pages — PARTIAL.
- Our target is Moderate with heavy blood disabled (D-038) — [ROBLOX] VERIFIED (decisions.md). Questionnaire not done
  (next-10 item 20).
- Funnel events are server-only, published places only, up to ten funnels — [ROBLOX] STRONGLY SUPPORTED — S64.
- Our touch buttons exist but are "best effort, UNVERIFIED layout" (`WeaponController.luau` line ~956,
  `MovementController.luau` line ~659); gamepad pass not done (next-10 item 16) — [ROBLOX] VERIFIED (code comments).
- NPC benchmark M1 (solo, 24 NPCs): client FPS 35.8 avg / 14.8 min, threshold T6 FAIL, cause unknown — [ROBLOX] VERIFIED
  (progress.md 2026-12-01). 4-player performance untested.

## 4. Sources and URLs
S64, S65 https://create.roblox.com/docs/production/promotion/content-maturity, S68
https://www.pocketgamer.biz/80-of-roblox-users-are-on-mobile-contributing-46-of-robux-revenue/, S69.

## 5. Relevant code references
- `implementation/client/Weapon/WeaponController.luau` (touch fire/ADS), `implementation/client/Movement/MovementController.luau`
  (touch buttons), `implementation/shared/FxSettings.luau` (HEAVY_BLOOD_ALLOWED = false).

## 6. Verified behaviour
- Benchmark FPS numbers above (owner run). Nothing verified on a phone or controller.

## 7. Assumptions
- Phones are lower-end than the owner's PC, so the 14.8 FPS minimum on PC is a red flag for phones — [HYPOTHESIS].
- A first-person shooter on touch needs bigger targets and possibly light aim help — [HYPOTHESIS]; no Roblox source read.

## 8. Unknowns
- Device split for this genre specifically; real performance on a mid-range phone.

## 9. Roblox implementation considerations
- Treat phone play as a first-class target: Studio Device Emulator pass, then a real phone; graphics Low preset defaults
  on mobile.
- Publish a private place early to unlock DataStore, analytics and multi-player tests (next-10 item 12).
- Do the Maturity & Compliance Questionnaire honestly before any public release; keep heavy blood off to stay Moderate.
- First impression assets (icon, thumbnails, description, name) only after the owner approves art; original art only
  (CLAUDE.md rules 5–6).
