# Mobile and gamepad pass (gap step 25)

## 1. Subject
Can phone, tablet and controller players play every action in Stains of Blood? What does Roblox offer for aim assist?

## 2. Explanation
Checked in Roblox Studio on 2026-12-05 with the Device Simulator: Samsung Galaxy A06 (705 x 338 game view, the
smallest common phone in the list) and iPad 10th generation (1179 x 819). Gamepad bindings were checked by reading
every binding in the code (no controller test).

## 3. Evidence
- [ROBLOX] VERIFIED (Studio output, 2026-12-05): `CoreScripts/ContextActionTouch: Maximum of 7 allowed touch buttons,
  new touch button not created for SoB_Adrenaline.` Exactly 7 of our 16 actions had buttons; FIRE, AIM, RELOAD, JUMP,
  SPRINT, CROUCH, SWAP and others did not show on a phone.
- [ROBLOX] VERIFIED (Studio, 2026-12-05): the 7 buttons were 35 px (below the usual 44 px smallest tap target) with
  cut-off titles ("Swa", "Relo", "Crou"), scattered over the view, one on the round counter.
- [ROBLOX] VERIFIED (Studio): the default mobile jump button does not show with our rig, so phone players could not
  jump or mantle.
- [ROBLOX] VERIFIED (Studio): `ContextActionService:CallFunction` fails in game scripts ("lacking capability
  RobloxScript"), so a custom button cannot run an action through it.
- [ROBLOX] VERIFIED (code reading): gamepad buttons bound to two always-on actions — D-pad up (adrenaline + Wrath),
  D-pad left (bandage + Wailing Doll + peek), D-pad right (medkit + hexball + peek), Select (inventory + scoreboard).
- [ROBLOX] docs (read 2026-12-05): "the majority of Roblox sessions are played on mobile devices"
  (https://create.roblox.com/docs/input/mobile.md). Roblox's newer **Input Action System** (`InputAction`,
  `InputBinding` with a `UIButton` property) binds keys, gamepad buttons and on-screen buttons to one action
  (https://create.roblox.com/docs/input/input-action-system.md).
- Aim assist: no Roblox API found. Searched the engine API index and the creator docs index for "aim" and "assist",
  and the gamepad guide for "aim" (2026-12-05): no match. Roblox does not provide aim assist; a game must write its own.

## 4. Sources and URLs
- https://create.roblox.com/docs/input/mobile.md
- https://create.roblox.com/docs/input/input-action-system.md
- https://create.roblox.com/docs/input/gamepad.md (no aim-assist section)
- https://create.roblox.com/docs/reference/engine/llms.txt, https://create.roblox.com/docs/llms.txt (index searches)

## 5. Code references
`client/Hud/TouchLayout.luau`, `client/MainMenu/KeyBind.luau` (handler registry), `tests/unit/GamepadLayout.spec.luau`,
`client/Hud/TeamHud.luau` (Select tap / hold), `client/Hud/InventoryHud.luau` (D-pad items only while the bag is open).

## 6. Verified behaviour (after the fix, Studio 2026-12-05)
- All 16 touch buttons show on the Galaxy A06 (47 px, full titles) and the iPad (72 px cap), clear of the objective
  line, the item cards and the gun panel.
- A touch-style press reaches the game's handler: FIRE through `KeyBind.call` fired a shot (ammo 6 -> 5); Jump is
  registered.
- No gamepad button is bound to two always-on actions (unit test).

## 7. Assumptions
- Button sizes 13 % of the screen height, 44-72 px: [HYPOTHESIS] comfort values, not tested on a real phone.
- Select tap (< 0.3 s) = bag, hold = scoreboard: [HYPOTHESIS] feel.

## 8. Unknowns
- Real-thumb comfort and reach (needs a real phone).
- How the layout looks in portrait (the game is landscape-only: `ScreenOrientation = LandscapeSensor`).
- A real controller test (Xbox / PlayStation).

## 9. Roblox implementation considerations
- Our own buttons replace Roblox's (max 7). Later we could move all input to the Input Action System; that is a
  larger rewrite of every controller and is not needed now.
- **Aim assist (owner decision):** proposal, BO3-style and client-only (the server still checks every shot):
  (a) *snap on aim*: on gamepad / touch, pressing Aim turns the view toward the nearest visible zombie within
  about 8 degrees over 0.15 s; (b) *slowdown*: look speed drops (about x0.6) while the crosshair is on a zombie.
  Never auto-fires. It needs changes in the camera controller and a setting to turn it off. Not built yet.
