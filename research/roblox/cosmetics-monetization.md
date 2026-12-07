# Selling cosmetics on Roblox (passes vs developer products) and the IP rule

> Status: DRAFT · Last updated: 2026-12-07 · Author/agent: main session
> Overall confidence: VERIFIED for the Roblox API behaviour quoted (official docs, read 2026-12-07); design choices HYPOTHESIS

## 1. Subject
How Stains of Blood should sell its MYTHIC cosmetics for Robux (D-118, owner prices 400–1000 R$) and what Roblox's IP
policy means for "anime-inspired" skins. Not a BO3 mechanic.

## 2. Explanation
Roblox has two ways to sell inside an experience [ROBLOX]:
- **Passes** — "a one-time Robux fee to access special privileges ... such as an in-game avatar item" (S97). Roblox
  records ownership; the game checks it with `MarketplaceService:UserOwnsGamePassAsync` (live access) or
  `GetPassOwnershipAsync` (`Owned` = bought, `Active` = bought or in a free trial) (S97).
- **Developer products** — for things bought "multiple times, such as potions ... or in-game currency" (S97). The game
  must grant them in `ProcessReceipt` (or `BindReceiptHandler`) and keep its own purchase history; a receipt can be
  delivered twice (two servers at once, or grant saved but not recorded) (S96, S98).

A MYTHIC skin is a one-time, permanent item → **a pass per MYTHIC item** fits, and avoids the receipt edge cases.

## 3. Evidence
- S96 MarketplaceService: `ProcessReceipt` guarantees, retries, "might run on two different servers at the same
  time", `BindReceiptHandler` alternative; `PromptProductPurchaseFinished` must not be used to grant [VERIFIED].
- S97 Passes guide: one-time fee; **free trials** (from 2026-12-02, off by default per pass): during a trial
  `UserOwnsGamePassAsync` is true; `PromptGamePassPurchaseFinished` fires with success when a trial starts; trial end
  fires nothing; "apply pass benefits from a live ownership check, and don't save them" [VERIFIED].
- S98 Developer products guide: price 1 R$ – 1 billion R$ (our 400–1000 R$ is fine); cross-game developer product
  sales disabled from 2026-05-30; Roblox does not record per-user dev-product history [VERIFIED].
- S99 Intellectual Property Guidelines: "Roblox prohibits the unauthorized use of intellectual property, and removes
  ... content that violates this policy"; repeat or egregious infringers can be suspended or terminated; crediting the
  creator or not monetizing does not make a copy OK [VERIFIED].

## 4. Sources and URLs
S96–S99 in `research/sources/source-registry.md`.

## 5. Code references
None (Roblox API only).

## 6. Verified behaviour
- Pass ownership is held by Roblox; checking it live each time is cheap ("Roblox caches the result internally") (S97).
- A free trial looks like ownership until the session ends (S97).
- Copying named anime weapons is IP infringement risk regardless of credit (S99).

## 7. Assumptions
- [HYPOTHESIS] Players will not need to trade MYTHIC items (passes cannot be traded; S97 recommends dev products for
  tradeable items). We have no trading.

## 8. Unknowns
- UNKNOWN: whether the owner wants free trials on the MYTHIC passes (off by default; our code supports them anyway).
- UNKNOWN: gifting behaviour with trials ("still being confirmed", S97).

## 9. Roblox implementation considerations
- One pass per MYTHIC item; pass ids live in `CosmeticsConfig` (0 = not created yet → shows "SOON", no prompt).
- Ownership of a pass item = `UserOwnsGamePassAsync` checked on join, on equip and when the LOCKER opens; **never
  saved** in the profile (so trials and refunds work). Earned items (kills, rank, sigils) ARE saved.
- On `PromptGamePassPurchaseFinished` (server) re-check with the live call before letting the player equip.
- The owner (D-111) sees everything unlocked for testing, as with camos.
- Names, shapes and colours stay original (S99, CLAUDE.md rules 5–6).
