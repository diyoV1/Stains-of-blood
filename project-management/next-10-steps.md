# Next 10 steps (updated 2026-12-03)

Done since the last list: the Reliquary box (old step 4), the Blood Forge (old step 5), the final boss, 7 more weapons,
rarity prices, the sounds picked for upload (old step 2, half done) and the shoulder peek (D-042). Nothing has been
checked in Studio yet, so step 1 still comes first.

## 1. Play Zone-7 instead of the test arena (owner, now)
- The test arena is only a debug yard. The real map, **Zone-7** (7 zones, 8 doors, power, forge, box), is already built.
- Build: `rojo build maps/chernobyl/game+chernobyl.project.json -o zone7.rbxlx`, open it, press Play.
- Note what feels bad (too big, too dark, dead ends, where you get trapped).

## 2. Studio bug list (owner)
- Peek (Q / E), new guns, rocket blast, katana, box, forge, boss (set `BossConfig.FINAL_ROUND = 2` to test fast).
- Write it in `tests/reports/playtest-2026-12-xx.md` or just send me the list.

## 3. Upload sounds + models (owner, then Claude)
- 45 sounds in `D:\Stains-of-blood-assets\import\sounds\` → Asset Manager → Bulk Import → send me the ids.
- Guns: `content/weapon-import.md`, then save `SoBWeapons.rbxm` so Rojo keeps them.

## 4. Map redo from your feedback (Claude, level-designer)
- Fix what step 1 found in Zone-7, or plan a second original map you actually like (tell me the vibe: city, lab,
  forest, prison...). Paper plan → greybox → your OK.

## 5. Box and forge sounds + polish (Claude)
- Wire the box / forge / boss sound slots once ids exist; box spin light, forge sparks.

## 6. Zombie look + animations (owner + Claude)
- Avatar Setup on `zombie_walker`, walk / attack animations, re-fit hitboxes. Send its Sketchfab link (licence).

## 7. Real boss model (owner + Claude)
- A legal model (CC0 / CC-BY, not ripped from another game) for The Foreman; slam + roar animations.

## 8. Other players see your lean (Claude)
- Replicate the peek as a small body / head tilt for third-person view; optional slower strafe while leaning.

## 9. Settings save + phone / gamepad pass (Claude)
- Settings kept after rejoining (DataStore); peek and all buttons on phone; keybind change in the settings menu.

## 10. 4-player test + performance + credits (owner + Claude)
- 4-client local server, frame rate with 24 zombies; in-game credits screen for the CC-BY assets; content-rating
  questionnaire before publishing.
