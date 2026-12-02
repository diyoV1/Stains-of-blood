# UI overhaul v2 (run item 5) — AUTO-DECIDED (owner to review; skill step 3 "owner approval" replaced by the run approval)

Style: dark ash/blood panels, bone text, hot red/orange **fire** accents, cyan-green **radiation** accents
(`HudConfig.COLOR_RAD`, `COLOR_FIRE`). Original — no copied menu layouts, fonts, tallies or icons.

## In-game HUD (PC 16:9)

```
+------------------------------------------------------------------------------+
| [MINIMAP]                                   ROUND STATE LINE      [PERK BADGES]|
|                                                                              |
|                          ROUND BANNER (burn in/out)                          |
|                                                                              |
|                               +  (crosshair, hit marker X / headshot red)    |
|                               +120 (points popups)                           |
|                                                                              |
|                                                                              |
|                       ====stamina (fades when full)====                      |
| [HEALTH + POINTS]           [+][+]  adrenaline pips (cyan-green)  [GUN PANEL] |
|                                                   HARROW SMG | ASHGROVE ARMS  |
|                                                   32 / 192   silhouette       |
+------------------------------------------------------------------------------+
```
Phone: same anchors, panels × `TOUCH_SCALE` 0.8, pips and stamina keep their scale sizes.

## Downed / dead
Grey-red local colour grade (ColorCorrection −0.75 saturation), pulsing dark-red wash, "YOU ARE DOWN - 23",
ember bleed-out bar draining left, hint ("HOLD ON - A TEAMMATE CAN REVIVE YOU" / "SECOND WIND - GETTING BACK UP").
Dead: "YOU DIED - BACK NEXT ROUND" + spectate hint.

## Game over (`GameOverScreen`)
Ash-black fade, blood→fire burn gradient rising from the bottom, title "THE ZONE TAKES YOU" with a moving hot gradient,
"YOU SURVIVED N ROUNDS", Blood left, "A NEW NIGHT BEGINS IN 12".

## Main menu
Existing 3D backdrop (burning barrels, embers, fog, drifting camera) + new leaking radiation cask (cyan-green neon,
pulsing light, rising motes). Settings panel rows: Volume · Graphics (Low/Medium/High) · Blood & FX (Off/Reduced/Full) ·
Sensitivity (0.5–2) · Field of view (70/80/90/100) · Sprint (Hold/Toggle/Auto) · Kill hit-stop (On/Off) · UI size · Back.
All are buttons (mouse, touch, gamepad selection). Settings are not saved between sessions yet (needs a data step).

## Not done / to test in Studio
Device Emulator pass (PC, phone, tablet), gamepad navigation of the 10-row panel, settings persistence, fire-sweep
transition between rounds (banner only today), real fire/smoke flipbook textures (assets pending).
