# Map plan — `Ashfall` (Ashfall Depot): STORY Chapter 3 finale map

> Status: greybox **built** (D-128, 2026-12-07, owner chose "build a new final map") · not playtested · Agent: main session
> Generator: `tools/build_greybox.py` → `map/` · Marker check: `lune run tests/tools/validate_map.luau maps/ashfall/map` (OK)
> Route check: `python -I maps/tools/route_check.py maps/ashfall/map` → 0 hard failures (pocket-escape WARNs are expected:
> the windows open onto open ground, not closed pockets; 1 pinch warn was fixed by widening the gap between the wrecks).

## Idea
A burned rail depot and its foundry under a red dusk sky. Every town that dug up something it shouldn't have shipped it
here to be burned. The Collector put both halves of the Heart together inside "the Engine". Original setting; no layout,
name or landmark from any Treyarch map. In-house Roblox primitives only (no assets).

## Zones (X east, Z south, walls 16 tall, foundry 24)
| Zone | Area | Holds | Doors in |
|---|---|---|---|
| zone_platform (start) | x 0–80, z 200–260 | wasp_mp wall gun, Revive perk, 4 player spawns | — |
| zone_hall | x 0–80, z 120–200 | box, Reload perk, harrow_smg, knife upgrade, mines | D1, D3, D6 |
| zone_yard | x 80–180, z 200–260 | ridgeback_ar, Fire-rate perk, trap | D2 (debris), D4, D5 (debris) |
| zone_boiler | x 80–140, z 120–200 | **power**, bastion_ar, Health + Stamina perks | D3, D4 |
| zone_signal | x 140–180, z 120–200 | gravel_12, third-gun perk, box | D5, D7 |
| zone_foundry (finale) | x 0–180, z 60–120 | **Forge**, furnace, Shock / Silk / Random perks, 2 wall guns, box | D6 (needs power), D7 |

14 barricaded windows on the outer walls, 39 zombie spawns (28 window + 11 risers). Door costs borrow the Zone-7 keys
(`DOOR_COST_CHB_D1..D7`), box / Forge too, until the map has its own.

## Story hooks (Chapter 3 "The Last Heartbeat")
Power in the boiler house; switches, hold and carry spots are picked from the zones by StoryService; quest theme
"The Furnace" (Ember Cores); 6 lore pieces (bits 24–29).
