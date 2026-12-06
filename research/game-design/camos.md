# Weapon camos: ladder and mastery (D-105)

## 1. Subject
How recent Call of Duty games structure weapon camo unlocks, and what Stains of Blood takes from them for its own
camo ladder (owner request 2026-12-06: 50+ camos per gun, then Silver → Gold → Ultra → Devil).

## 2. Explanation
Recent CoD titles give every weapon a set of base camos earned by challenges with that weapon, then a short chain of
"mastery" camos where each one has to be earned before the next challenge opens. The mastery camos are the status
items: shiny metals first, then animated "space" and "dark" finishes.

## 3. Evidence
- Black Ops 6 (2024): complete all nine Military camo challenges for a weapon in a mode (Multiplayer, Zombies or Warzone) to unlock its Special camo challenges. Each mode has four mastery camos. In Zombies the Military camos count critical kills. `[COMMUNITY]` HYPOTHESIS for details: PC Gamer, GameSpot, Game8, Dexerto (search snippets only, pages not read in full).
- BO6 Multiplayer mastery chain: Gold (all Military + Special camos, then a per-weapon challenge) → Diamond (Gold on every weapon in the class + a challenge) → Dark Spine (Diamond on 33 weapons) → Dark Matter (Dark Spine on 33 weapons). The Zombies chain is Mystic Gold → Opal → Afterlife → Nebula. `[COMMUNITY]` STRONGLY SUPPORTED (several guides agree).
- Black Ops 4 Zombies: Diamond needs Gold on every gun in the class, Dark Matter needs Gold on all guns. `[COMMUNITY]` (Charlie INTEL, snippet).
- Black Ops III camo unlocks in Zombies: UNKNOWN (not researched; BO3 Zombies is not known to have had a camo ladder).

## 4. Sources and URLs
- https://www.pcgamer.com/games/fps/call-of-duty/black-ops-6-mastery-camo-unlock/
- https://www.gamespot.com/articles/call-of-duty-black-ops-6-all-mastery-camos-and-how-to-unlock-them/1100-6527349/
- https://game8.co/games/Call-of-Duty-Black-Ops-6/archives/470298
- https://www.dexerto.com/call-of-duty/all-black-ops-6-multiplayer-zombies-and-warzone-mastery-camos-2880578/
- https://www.charlieintel.com/news/how-to-unlock-mastery-camos-in-call-of-duty-black-ops-4-zombies-51332/
All five were seen as web-search result snippets on 2026-12-06, not read in full.

## 5. Code references
None (these are design facts, not BO3 script behaviour).

## 6. Verified behaviour
Nothing here is VERIFIED; we have not played these games for this research.

## 7. Assumptions
- `[HYPOTHESIS]` The structure players remember most is base camos first, then mastery camos that each unlock the next. We copy that structure only. Names, looks and counts are ours.
- `[HYPOTHESIS]` Mastery should be per gun (the owner's description) and not gated on other guns as in CoD. Our arsenal is small (about 20 guns), so "Gold on 33 weapons" does not translate.

## 8. Unknowns
- Good challenge counts for our kill rates: the counts are guesses until a playtest gives kills per game per gun.
- Whether Roblox moderation accepts explicit satanic symbols (pentagrams and the like). We have no evidence either way, so Devil uses hellfire, red atoms and trails and no symbols.

## 9. Roblox implementation considerations
- `[ROBLOX]` Camos are built-in materials, colours and reflectance (two-tone = alternating parts), so no texture uploads are needed. Real pattern textures can replace them later through the content pipeline.
- `[ROBLOX]` Animated finishes (shine sweep, galaxy colour drift, Devil heartbeat, orbiting atoms with Trails) run on each client (`CamoFx`) and are never replicated per frame from the server. Particles and lights are made where the gun is built, so other players see them too.
- `[ROBLOX]` Progress saves in DataStore (`SoB_Camo_v1`, the old kill counts are upgraded on load) and only works once the place is published.
