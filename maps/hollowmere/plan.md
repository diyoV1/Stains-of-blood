# Map plan — `hollowmere` (second real map)

> Status: paper plan + greybox **PROPOSED** (not owner-reviewed, not playtested) · Stage: **greybox, all 7 zones + horror lighting + detail pass** · Created: 2026-12-04 · Agent: level-designer
> Owner request (2026-12-04): "I want a scary map with a BO3 theme". Read as: the *feel* of a round-based zombies map (dark, foggy, eerie, occult, abandoned buildings, buyable doors, box spots, perks, power, an upgrade room) with an original layout, name and story. No Treyarch map layout, name, landmark, art or audio is used.
> Rebuild: `python -I maps/hollowmere/tools/build_greybox.py` → `lune run tests/tools/validate_map.luau maps/hollowmere/map` → `python -I maps/tools/route_check.py maps/hollowmere/map` → `rojo build maps/hollowmere/game+hollowmere.project.json -o builds/hollowmere.rbxlx` (place file is git-ignored like `zone7.rbxlx`).
> Location: `maps/hollowmere/` (same layout as `maps/chernobyl/`: generator in `tools/`, generated Rojo files in `map/`, `lighting.project.json`, two project files).

## 0. Ground rules and inputs

- **Original design.** Layout, names, story and landmarks are our own. The theme (a hill chapel over an ossuary, a cult, a bell) is a generic gothic-horror setting, not modelled on any one real church or any game map `[HYPOTHESIS]`.
- **Deliberately avoided** (settings other zombies maps in the franchise already used, from general franchise knowledge, not a sourced list): an asylum, a castle with a rocket/dragon, a swamp shack, a theatre, a prison island, a moon base, a Japanese temple/lab, a dig site with giant robots, a 1940s noir city, a Stalingrad ruin. No "Pack-a-Punch"-style machine names, no franchise perk/box names; in-game names come from `architecture/roblox-mapping.md` (Second Wind, Iron Vial, Quickhands, Twin Fang, Reliquary, Blood Forge, Hexball).
- **Units.** All sizes are Roblox build choices in studs, `[ROBLOX]` HYPOTHESIS. No BO3 distance is converted (`Config.UNITS_TO_STUDS` still open, D-002).
- **Movement and body rules** copied from Zone-7 (plan §0 and §13c there): doors / corridors ≥ 10 wide, loop lanes ≥ 16, collidable things a player can reach are ≤ 1.5 or ≥ 6 tall (no player-only ledges, mantle 2–4.5), floor clutter ≤ 1.5 has no collision, nothing collidable hangs between 5 and 6.2 (scaled zombie head, D-032), window pockets get funnel walls, window spawns sit on the window axis.
- **Markers:** `architecture/map-markers.md` (D-011) + D-027 (perk/box/power/upgrade kinds, `RequiresFlag`, comma-list `EnableFlag`, `Hazard`) + the `gum` slot kind added by the Hexball machine commit (`39f1a71`, `GumService`, `Config.GUM_COST`).
- **Art:** D-016 — everything is Roblox primitives, built-in materials, built-in particles and in-game text. No Toolbox, no imports.

## 1. Story and mood

1. **Hollowmere** is a chapel on a fog-bound hill above a drowned valley. Its last monks, who called themselves the *Choir of the Hollow Bell*, dug under the nave into an old bone ossuary and rang their bell to "open the hollow" below.
2. The bell answered. Players come in through the graveyard, force the chapel, cloister and scriptorium, restart the **bell engine** in the tower (power), and go down through the ossuary into the **Hollow Sanctum**, where a pit of red light holds the Blood Forge.
3. Mood: cold black-violet fog and moonlight outside; candle-orange and blood-red inside; the red gets stronger the deeper you go. Silence, drips, a far bell.

Display name: **"Hollowmere"**. Internal id: `hollowmere`. Door flags use the prefix `hlm_`.

## 2. Key numbers

| Item | Value |
|---|---|
| Footprint (play space) | about 320 × 380 studs (X 100–420, Z 0–380), one floor at Y = 0; tower to Y 110 (spire, backdrop) |
| Players | 1–4 |
| Zones | **7** (start + 6) |
| Doors / debris | **8** (2 debris, 6 doors; D8 needs power) |
| Zombie spawns | **30** (20 window, 10 riser) |
| Barricades (windows) | **14** |
| Player spawns | 4 |
| Interact slots | **19**: 7 wall guns, 4 perks, 4 Reliquary, 1 power, 1 Blood Forge, **2 gum (Hexball)** |
| Hazards | 1 (fire, round the bell pit) |
| Parts / lights | **1,254 parts · 50 lights (13 shadowed) · 10 effects** (generator count, section 12) |

## 3. Zone graph

```mermaid
graph LR
    Y["zone_lychyard<br/>Lych Yard (START)"]
    N["zone_nave<br/>Chapel Nave"]
    C["zone_cloister<br/>Cloister"]
    S["zone_scriptorium<br/>Scriptorium"]
    B["zone_belfry<br/>Bell Tower (power)"]
    K["zone_ossuary<br/>Ossuary"]
    R["zone_sanctum<br/>Hollow Sanctum (Blood Forge)"]
    Y <-->|"D1 debris"| C
    Y <-->|"D2 door"| N
    N <-->|"D3 door"| C
    C <-->|"D4 door"| S
    N <-->|"D5 door"| B
    S <-->|"D6 debris"| K
    B <-->|"D7 door"| K
    K <-->|"D8 gate + power_on"| R
```

- All links two-way; every non-start zone is enabled by the flag of any door into it (comma list, D-027).
- **Small ring** Y–N–C right next to spawn; **big ring** N–C–S–K–B. Route choice from the first door on; no forced funnel until D8 `[HYPOTHESIS]`.
- **Critical path** to the Forge: Y → N → B (power) → K → R (D2, D5, D7, D8) or Y → C → S → K, then back round to B for power.

## 4. Top-down layout

1 column = 10 studs (X, starting X 80), 1 row = 20 studs (Z, starting Z 0). Approximate; the coordinate tables are the reference.

```
col   0    5    10   15   20   25   30   35
      |    |    |    |    |    |    |    |
r 0   ..............RRRRRRRRRRRRRRRR.....      R  Hollow Sanctum X 220-380, Z 0-100 (ceiling 40)
r 1   ............r.RRRRRRRRRRRRRRRR.r...      p  bell pit X 280-320, Z 30-70 (red glow, fenced)
r 2   ..............RRRRRRppppRRRRRR.....      r  spawn pockets behind windows
r 3   ..............RRRRRRppppRRRRRR.....
r 4   ....r.....rr..RRRRRRRRRRRRRRRR.....
r 5   ....BBBBBBBB77OOOOOOOOO8OOOOOOOOr..      B  Bell Tower X 120-200, Z 100-160 (power, open to Y 60)
r 6   ..r.BBBBeeBBBBOOaaaaOObbbbOOccccOO..     e  bell engine (loop obstacle); O Ossuary X 200-400, Z 100-200 (ceiling 12)
r 7   ....BBBBBBBB5BOOaaaaOObbbbOOccccOOr.     a/b/c  bone piers (tunnels 18-20 wide)
r 8   ..r.NNNNNNNNNNOOOOOOOOOOOOOO6OOOOO..
r 9   ....NNNNNNNNNNCCCCCCCCCCCCSSSSSSSSSSr    N  Chapel Nave X 120-200, Z 160-300 (ceiling 36)
r10   ....NNNNmmmNNNCCCCCCCCCCCCSSssssssSS     m  choir screen (loop obstacle)
r11   ....NNNNmmmNN3CCCCgggggCCCSSSSSSSSSS     C  Cloister X 200-320, Z 200-340 (open garden + arcade)
r12   ....NNNNmmmNNNCCCCgggggCCC4SSSSSSSSSr    g  garden enclosure (loop obstacle)
r13   ..r.NNNNNNNNNNCCCCgggggCCCSSssssssSS     S  Scriptorium X 320-420, Z 200-320; s shelf stacks
r14   ....NNNNNNNNNNCCCCCCCCCCCCSSSSSSSSSS
r15   ..YYYYY2YYYYY1CCCCCCCCCCCC..........     Y  Lych Yard X 100-200, Z 300-380 (START, open sky)
r16 r.YYhhhhYYYYYYY.....r....r...........      h  mausoleum (loop obstacle)
r17   .YP.....YYYYYYr                          P  player spawns (west side, facing east)
r18   .YP...YYYYYYYYr                          1-8 doors D1-D8
```

## 5. Zones in detail

Sizes are floor area X × Z. Loop lengths at walk speed 16 are `[HYPOTHESIS]`, to be timed by QA.

| Zone | Box | Look | Loop obstacle · lanes | Slots |
|---|---|---|---|---|
| `zone_lychyard` **START** | X 100–200, Z 300–380 · 100 × 80, open sky, walls 14 | Walled graveyard: headstones (some leaning), grave mounds, two obelisks, a dead yew, a sealed lychgate in the south wall, a marble mausoleum with a blood sigil on its iron door, a blood trail from the east window to the east door | Mausoleum 26 × 16 × 14 · lanes N 17, W 21, S/E 40+ · loop ≈ 160 | WB-Y1 Wasp MP |
| `zone_nave` | X 120–200, Z 160–300 · 80 × 140, ceiling 36 | Gothic nave: wall pillars, red/amber clerestory glass, organ pipes over the doors, pews, a high altar with candles and a red-neon sigil on the reredos, a floor sigil, a fallen chandelier | Choir screen 30 × 60 × 8 · lanes 19 each side, 32–38 at the ends · loop ≈ 250 | WB-N1 Harrow SMG · PK-1 Second Wind · BOX-1 |
| `zone_cloister` | X 200–320, Z 200–340 · 120 × 140, open sky + arcade roof at 12 | Arcaded court round a raised dead garden: a well glowing red from inside, a winged headless statue, a dead tree, drag marks in blood, ground mist | Garden enclosure 48 × 68 × 7 · lanes 32–35 all round · loop ≈ 330 | WB-C1 Ridgeback AR · WB-C2 Gravel 12 · PK-2 Quickhands · BOX-2 · **GUM-1** |
| `zone_scriptorium` | X 320–420, Z 200–320 · 100 × 120, ceiling 20 | Library hall: two tall shelf stacks, a gallery on the north wall, writing desks, papers, a blood sigil ringed by open books, smeared "writing" | Shelf stacks 2 × (50 × 16 × 9) = figure-eight · lanes 23–30 · loops ≈ 200 / 260 | WB-S1 Hushline PDW · PK-3 Twin Fang · BOX-3 |
| `zone_belfry` (power) | X 120–200, Z 100–160 · 80 × 60, open to Y 60 + spire | Tower base: the bell engine (furnace, flywheel, pistons, flue), the great bell hung at 30–44 lit red from below, stair fragments up the walls | Bell engine 24 × 18 × 8 · lanes 26 / 18 / 20 · loop ≈ 170 | WB-B1 Bastion AR · PK-4 Iron Vial · **PWR-1** |
| `zone_ossuary` | X 200–400, Z 100–200 · 200 × 100, ceiling 12 | Low bone tunnels: three piers faced with skull rows and bone shelves, candle niches, roots hanging from the ceiling, a red sigil before the sanctum gate | 3 piers (40–44 × 58) · 6 tunnels 18–20 wide, many short loops | WB-K1 Quartet · BOX-4 · **GUM-2** |
| `zone_sanctum` (final) | X 220–380, Z 0–100 · 160 × 100, ceiling 40 | Black basalt hall: the bell pit (14 deep, red fire and embers), chains into the pit, a ring sigil round it, hanging bone cages, braziers, a giant red-neon wall sigil over the Forge, tally marks in blood | Pit + railing 45 × 45 · lanes 21–58 · loop ≈ 300 | **FORGE-1** |

## 6. Placement tables (as built)

### 6.1 Zones (tag `Zone`)

| ZoneId | Volume centre / size | IsStartZone | EnableFlag |
|---|---|---|---|
| zone_lychyard | (150, 10, 340) / 100 × 20 × 80 | true | "" |
| zone_nave | (160, 18, 230) / 80 × 36 × 140 | false | hlm_d2_open,hlm_d3_open,hlm_d5_open |
| zone_cloister | (260, 10, 270) / 120 × 20 × 140 | false | hlm_d1_open,hlm_d3_open,hlm_d4_open |
| zone_scriptorium | (370, 10, 260) / 100 × 20 × 120 | false | hlm_d4_open,hlm_d6_open |
| zone_belfry | (160, 15, 130) / 80 × 30 × 60 | false | hlm_d5_open,hlm_d7_open |
| zone_ossuary | (300, 6, 150) / 200 × 12 × 100 | false | hlm_d6_open,hlm_d7_open,hlm_d8_open |
| zone_sanctum | (300, 20, 50) / 160 × 40 × 100 | false | hlm_d8_open |

### 6.2 Zombie spawns (tag `ZombieSpawn`) — 30

Window spawns sit on the window axis 10 studs behind the wall's outer face (±3.5 sideways when two share a window).

| Zone | Window spawns (barricade) | Risers (x, z) |
|---|---|---|
| Lych Yard | ZS-Y1 (BAR-Y1) · ZS-Y2, ZS-Y3 (BAR-Y2, the window the spawn faces) | ZS-Y4 (184, 370) |
| Nave | ZS-N1, ZS-N2 (BAR-N1) · ZS-N3 (BAR-N2) | ZS-N4 (135, 228) |
| Cloister | ZS-C1 (BAR-C1) · ZS-C2, ZS-C3 (BAR-C2) | ZS-C4 (225, 225), ZS-C5 (296, 230) |
| Scriptorium | ZS-S1, ZS-S2 (BAR-S1) · ZS-S3 (BAR-S2) | ZS-S4 (370, 260) — on the book sigil |
| Bell Tower | ZS-B1 (BAR-B1) · ZS-B2 (BAR-B2) | ZS-B3 (190, 112) |
| Ossuary | ZS-K1, ZS-K2 (BAR-K1) · ZS-K3 (BAR-K2) | ZS-K4 (269, 190), ZS-K5 (331, 111) |
| Sanctum | ZS-R1, ZS-R2 (BAR-R1) · ZS-R3 (BAR-R2) | ZS-R4 (232, 60), ZS-R5 (368, 62) |

### 6.3 Barricades (tag `Barricade`) — 14, all 10 wide × 8 tall, 6 boards, 3 attack spots (same model as Zone-7)

| Id | Zone | Wall / centre | Pocket (zombie-only, 18 deep × 28 wide, funnel walls) |
|---|---|---|---|
| BAR-Y1 | lychyard | west wall X 100, Z 335 | X 81–99 |
| BAR-Y2 | lychyard | east wall X 200, Z 360 (onboarding window) | X 201–219 |
| BAR-N1 / N2 | nave | west wall X 120, Z 275 / 195 | X 100–118 |
| BAR-C1 / C2 | cloister | south wall Z 340, X 250 / 300 | Z 341–359 |
| BAR-S1 / S2 | scriptorium | east wall X 420, Z 230 / 290 | X 422–440 |
| BAR-B1 | belfry | west wall X 120, Z 130 | X 100–118 |
| BAR-B2 | belfry | north wall Z 100, X 140 | Z 80–98 |
| BAR-K1 / K2 | ossuary | east wall X 400, Z 125 / 175 | X 402–420 |
| BAR-R1 | sanctum | west wall X 220, Z 45 | X 200–218 |
| BAR-R2 | sanctum | east wall X 380, Z 40 | X 382–400 |

### 6.4 Doors (tag `Door`) — costs are tunables

| Id | Kind | Zones | Position | Cost key used now | Value now | Proposed own key |
|---|---|---|---|---|---|---|
| D1 | debris (coffin cart) | lychyard ↔ cloister | X 200, Z 312–322 | `DOOR_COST_CHB_D1` | 750 | `DOOR_COST_HLM_D1` 750 |
| D2 | door (oak, chapel front) | lychyard ↔ nave | Z 300, X 155–165 | `DOOR_COST_CHB_D2` | 750 | `DOOR_COST_HLM_D2` 750 |
| D3 | door | nave ↔ cloister | X 200, Z 245–255 | `DOOR_COST_CHB_D3` | 1000 | `DOOR_COST_HLM_D3` 1000 |
| D4 | door | cloister ↔ scriptorium | X 320, Z 260–270 | `DOOR_COST_CHB_D4` | 1000 | `DOOR_COST_HLM_D4` 1000 |
| D5 | door (iron) | nave ↔ belfry | Z 160, X 180–190 | `DOOR_COST_CHB_D5` | 1250 | `DOOR_COST_HLM_D5` 1250 |
| D6 | debris (stone + bone fall) | scriptorium ↔ ossuary | Z 200, X 360–370 | `DOOR_COST_CHB_D6` | 1250 | `DOOR_COST_HLM_D6` 1250 |
| D7 | door (iron) | belfry ↔ ossuary | X 200, Z 125–135 | `DOOR_COST_CHB_D7` | 1500 | `DOOR_COST_HLM_D7` 1500 |
| D8 | gate, `RequiresFlag power_on` | ossuary ↔ sanctum | Z 100, X 293–307 (14 wide) | `DOOR_COST_CHB_D8` | 2000 | `DOOR_COST_HLM_D8` 2000 |

**Why borrowed keys:** cost keys must be numeric entries in `implementation/shared/Config.luau` (MarkerSchema checks it) and this task may not edit `implementation/`. The map therefore uses the Zone-7 keys, which already have the progression wanted here. The generator looks for `DOOR_COST_HLM_D1..D8`, `BOX_COST_HLM`, `UPGRADE_COST_HLM` in Config and switches to them by itself on the next run once `luau-developer` adds them (values in the last column, `[HYPOTHESIS]`, not BO3 values). Until then, changing a Zone-7 price also changes Hollowmere.

### 6.5 Player spawns (tag `PlayerSpawn`)

PS-1..PS-4 at X 114, Z 350 / 358 / 366 / 374 (Order 1–4), each turned to look at the middle between D1 and BAR-Y2 (section 13). SpawnLocation at (114, 362).

### 6.6 Interact slots (tag `InteractSlot`) — 19

| Slot | Zone | Kind | Item | Cost key | Price now | Position / facing |
|---|---|---|---|---|---|---|
| WB-Y1 | lychyard | wallbuy | `wasp_mp` (common) | `WALLBUY_COST_RARITY` | 500 | east wall between D1 and BAR-Y2 (198.5, 340), faces west |
| WB-N1 | nave | wallbuy | `harrow_smg` (uncommon) | `WALLBUY_COST_RARITY` | 1000 | west wall (122.5, 228) |
| WB-C1 | cloister | wallbuy | `ridgeback_ar` (uncommon) | `WALLBUY_COST_RARITY` | 1000 | west wall (202.5, 282) |
| WB-C2 | cloister | wallbuy | `gravel_12` (uncommon) | `WALLBUY_COST_RARITY` | 1000 | north wall (240, 202.5) |
| WB-S1 | scriptorium | wallbuy | `hushline_pdw` (rare) | `WALLBUY_COST_RARITY` | 1500 | south wall (370, 317.5) |
| WB-B1 | belfry | wallbuy | `bastion_ar` (rare) | `WALLBUY_COST_RARITY` | 1500 | west wall (122.5, 152) |
| WB-K1 | ossuary | wallbuy | `quartet_sg` (epic) | `WALLBUY_COST_RARITY` | 2500 | pier B south face (300, 180.5) |
| PK-1 | nave | perk | `perk_revive` | `PERK_COST_REVIVE` | 1500 (500 solo) | east wall (196.5, 268) |
| PK-2 | cloister | perk | `perk_reload` | `PERK_COST_RELOAD` | 3000 | east wall (316.5, 300) |
| PK-3 | scriptorium | perk | `perk_firerate` | `PERK_COST_FIRERATE` | 2000 | north wall (400, 203.5), under the gallery |
| PK-4 | belfry | perk | `perk_health` | `PERK_COST_HEALTH` | 2500 | south wall (135, 156.5) |
| BOX-1..4 | nave / cloister / scriptorium / ossuary | box (Reliquary) | — | `BOX_COST_CHB` | 950 | beside the altar · garden south face · scriptorium west wall · ossuary north wall |
| PWR-1 | belfry | power (bell engine) | — | `POWER_COST` | 0 | north wall (185, 102.5) |
| FORGE-1 | sanctum | upgrade (Blood Forge) | — | `UPGRADE_COST_CHB` | 5000 | north wall under the wall sigil (300, 4) |
| **GUM-1** | cloister | **gum** (Hexball machine) | — | `GUM_COST` | 500 / 1000 / 2000 per round | north wall (290, 203.5), faces south |
| **GUM-2** | ossuary | **gum** (Hexball machine) | — | `GUM_COST` | same | north wall (360, 103.5), faces south |

Wall-gun prices come from the rarity tier (D-039; `InteractionService` uses `WeaponConfig.priceOf`, the cost key is only a fallback). Gum slots: the parallel session's commit `39f1a71` added `gum` to `MarkerSchema` and `GUM_COST` to Config while this map was built, so GUM-1/GUM-2 are **real `InteractSlot` markers with `Kind = "gum"`, `CostKey = "GUM_COST"`**, size 4 × 7 × 3 like the perk slots (`GumService` builds the machine on the anchor). The generator keeps a fallback: if the schema had no `gum` kind it would write the same two parts **untagged** under `Markers/PendingSlots` and promote them on the next run.

### 6.7 Hazard (tag `Hazard`)

| Id | Kind | Zone | Block | Note |
|---|---|---|---|---|
| HZ-F1 | fire | zone_sanctum | centre (300, 4, 50), 52 × 8 × 52 | Covers pit + railing; the inside is the pit, so it acts as a 3.5-stud burning strip outside the rail. Lanes outside stay ≥ 21. Nearest repair point (BAR-R1) is 46 away. Damage rules: `HazardConfig` (Zone-7 values) |

## 7. Colour script

| Colour | RGB | Used for | Never for |
|---|---|---|---|
| Fog black-violet (base) | ambient 22, 18, 20 · fog 70, 60, 64 | Everything by default | — |
| Moonlight | 120, 140, 175 | Yard flood, clerestory shafts, cloister / scriptorium sky light | Buyables |
| Candle / ember orange | 255, 110–176, 40–96 | Candles, grave lanterns (red), furnace, braziers | Buyables |
| **Blood / sigil red** | 255, 28, 36 (glow) · 92–130, 6–10, 8–12 (dried / wet blood) | Occult sigils, the pit, the well, the bell up-light, D8, the fire hazard | Buyables |
| Interactable warm white | 255, 235, 200 | Small lights over every wall gun, perk, box, gum machine, power lever, Forge, and the three start lessons | Danger |

Rule kept from Zone-7: **red / orange means danger or the cult; warm white means "you can buy this".** The red grows along the critical path: yard almost colourless → nave and cloister get red sigil and well glow → tower red bell → ossuary red gate → sanctum drenched in red.

## 8. Lighting

### 8.1 Global (`lighting.project.json`)

| Property | Value | Why |
|---|---|---|
| Technology | Future | Shadowed local lights indoors |
| ClockTime / Brightness | 0 (midnight) / 0.6 | Dark sky, weak moon |
| Ambient / OutdoorAmbient | 22, 18, 20 / 42, 38, 44 | Darker than Zone-7 (30, 38, 52) for horror; local lights carry readability |
| EnvironmentDiffuse / Specular | 0.2 / 0.5 | Wet stone glints under candles |
| ExposureCompensation | 0.15 | **First knob to turn** if playtests say "too dark" |
| Atmosphere | Density 0.5, Offset 0.12, Color 70, 60, 64, Decay 40, 30, 34, Haze 3, Glare 0 | Thick violet-grey fog; hides map edges and makes the spire a silhouette |
| Bloom | 1 / 30 / threshold 1.2 | Red Neon sigils and candles bloom |
| ColorCorrection | Saturation −0.35, Contrast 0.18, Brightness −0.02, Tint 235, 220, 215 | Drained, slightly sick colour; reds still read because they are bright |

### 8.2 Per zone (budget = lights / shadowed; checked by the generator, it fails on overrun)

| Zone | Built | Budget | Key lights |
|---|---|---|---|
| Lych Yard | 6 / 2 | 8 / 2 | moon flood on a pole (shadowed), warm lamps on D1 and BAR-Y2, two red grave lanterns, WB-Y1 buy light |
| Nave | 9 / 2 | 10 / 2 | two altar candle lights, red floor-sigil glow, two clerestory moon shafts, a dying lamp inside D2, 3 buy lights |
| Cloister | 9 / 2 | 10 / 2 | sky moon over the garden, red well glow (shadowed), two arcade lanterns (two more hang dead), 5 buy lights |
| Scriptorium | 7 / 2 | 8 / 2 | two hanging reading lamps, moon shaft, red ember over D6, 3 buy lights |
| Bell Tower | 5 / 2 | 8 / 2 | furnace mouth of the bell engine, red up-light on the bell, 3 buy lights |
| Ossuary | 8 / 1 | 10 / 1 | four candle niches, red sigil glow at D8, 3 buy lights |
| Sanctum | 6 / 2 | 8 / 2 | pit glow (strong, shadowed) + pit beam, wall-sigil glow, two braziers, Forge buy light |
| **Total** | **50 / 13** | **62 / 13** | |

Broken lights: dead arcade lanterns, a fallen lantern, a fallen chandelier and fallen candle stands carry **no** light instance.

### 8.3 Flicker wishes (client presentation script → `luau-developer`; greybox lights are static)

Every lamp part that should flicker carries a string attribute **`Flicker`** on the part (the light is its child). Proposed patterns (no gameplay effect; never more than 0.3 s dark, no fast strobing — photosensitivity):

| Pattern | Meaning | Lamps |
|---|---|---|
| `candle` | slow warm wobble of Brightness ±15 %, random 0.1–0.4 s steps | GraveLantern_0/1, AltarCandles_0/1, ArcadeLantern_0, Engine_Furnace, NicheCandles_0–3, Brazier_Glow_0/1 |
| `dying` | steady, with a rare (every 6–15 s) 2–4 blink dropout of ≤ 0.15 s each | DoorLamp_D2_Inside, ArcadeLantern_1, ReadingLamp_1 |
| `pulse` | slow red breathing, period 3–5 s, 60–100 % | Sigil_Glow_Nave, Well_Glow, Ember_D6, Bell_Uplight, Sigil_Glow_D8, Pit_Glow, WallSigil_Glow |

Further wishes (rules → `roblox-architect`): on **power on** the bell up-light jumps to full and the `SFX_Bell_Toll` cue plays; the `pulse` lights could speed up on special rounds; the red sigils could brighten by round (escalation).

### 8.4 Sound placeholders (no audio)

`map/Sounds.model.json`: 12 invisible, non-colliding 1-stud parts named `SFX_*` with attributes `SoundCue` (string), `Radius`, `Volume`, `Loop`. No `Sound` instance and no asset id (sounds deferred by the owner; any real sound needs an asset-register row). Cues: wind_graveyard_loop, iron_gate_creak_random, organ_drone_low_loop, choir_whisper_loop, deep_breathing_well_loop, pages_turning_random, bell_toll_distant_round_start, engine_idle_after_power_loop, water_drips_loop, bone_rattle_random, reversed_choir_pit_loop, slow_heartbeat_loop. A future ambience script would read these; the attribute names are a proposal for `roblox-architect`.

## 9. Detail kit (all part-built, in-house)

Headstones (non-colliding), grave mounds, obelisks (9 tall), dead trees, lychgate, mausoleum; pews (low, non-colliding), choir rail + finials, altar cloth, candle clusters (wax + neon flame), organ pipes, clerestory glass, fallen chandelier; arcade columns + roofs, well ring, winged statue; book spines, gallery, desks, papers, ritual books; the bell, headframe, rope, engine flywheel / pistons / flue / furnace, tower stair fragments, power panel + lever; skull rows, bone shelves, bone heaps, roots; pit, chains, bone cages, braziers, tally marks; blood smears, trails, hand prints; **occult sigils** (`sigil_floor` / `sigil_wall` in the generator: ring + upward triangle + inner "bell mouth" ring + three tines — our own symbol) on the nave floor, reredos, mausoleum door, bell, scriptorium floor, ossuary floor, sanctum floor (ring + tines only, so nothing floats over the pit) and the sanctum wall. Backdrop: spire to Y 110, leaning stone crosses, ruined boundary walls, dead trees in the fog. Effects: ground mist (3 emitters), well and pit embers, pit fires (3), braziers (2) — all built-in, no texture ids.

## 10. Loops and chokepoints

| Zone | Main loop | Lane width | Chokepoints |
|---|---|---|---|
| Lych Yard | mausoleum | 17–40 | D1, D2 |
| Nave | choir screen | 19 (sides), 32–38 (ends) | D2, D3, D5 |
| Cloister | garden | 32–35 | D1, D3, D4 |
| Scriptorium | two shelf stacks (figure eight) | 23–30 | D4, D6 |
| Bell Tower | bell engine | 18–26 | D5, D7 |
| Ossuary | 3 piers, 6 tunnels | 18–20 | D6, D7, D8 |
| Sanctum | pit | 21+ | D8 (one door in: deliberately risky) |

Loops grow along the path. Ossuary tunnels are the tightest space on the map (12 ceiling, 18-wide tunnels) — the scare zone; it has 3 ways in/out (D6, D7, D8) so it never becomes a dead end.

## 11. Performance budget

| Zone | Parts (generator, incl. markers + barricades) | Target max |
|---|---|---|
| Shared (ground, backdrop) | 14 | 300 |
| Lych Yard | 191 | 500 |
| Nave | 251 | 600 |
| Cloister | 139 | 500 |
| Scriptorium | 136 | 500 |
| Bell Tower | 121 | 400 |
| Ossuary | 220 | 500 |
| Sanctum | 182 | 500 |
| **Total** | **1,254** | **≈ 3,800** |

Lights 50 / 13 shadowed (budget 62 / 13). Effects 10 (`ParticleEmitter` + `Fire`). Decorative parts have `CastShadow = false`; collision is off on everything decorative. `[HYPOTHESIS]` targets, measure in Studio (Linux/Vinegar, Windows, phone). StreamingEnabled notes from the Zone-7 plan §12 apply unchanged.

## 12. Checks run (2026-12-04)

| Check | Result |
|---|---|
| `lune run tests/tools/validate_map.luau maps/hollowmere/map` | **OK** — 7 zones, 30 spawns, 14 barricades, 8 doors, 4 player spawns, 19 slots, 1 hazard |
| `python -I maps/tools/route_check.py maps/hollowmere/map` | **0 hard failures** — spawn clearance 34/34, head snags 0, unreachable spawns 0, pinch points 0, blocked window lanes 0, low collidable clutter 0, pocket escape 99–100 % at every window |
| Ledge scan (collidable, bottom < 1, top 1.6–6) | 0 |
| Start-view sightlines (generator asserts) | mausoleum and yew block no line from any PS to D1, WB-Y1 or BAR-Y2 |
| `rojo build maps/hollowmere/game+hollowmere.project.json -o builds/hollowmere.rbxlx` | built; all 14 barricade `PrimaryPart` references resolved |

Not done: no human playtest, no Studio frame-time measurement, no check that every light reads at 40 studs.

## 13. Onboarding: the start room teaches by layout (Zone-7 §13c method)

All four player spawns stand on the west side of the yard and look east at the middle between **D1** (left) and **BAR-Y2** (right). One screen holds:

| Lesson | What the player sees |
|---|---|
| Repair a window | BAR-Y2 on the right (~86 studs), under a warm lamp, with a bloody hand print beside it; half the round-1 spawns (ZS-Y2, ZS-Y3) climb in there |
| Buy a wall gun | WB-Y1 (Wasp MP, 500) between the two, warm buy light |
| A door opens the map | D1 on the left: a toppled coffin cart under a warm lamp and a "CLOISTER" sign; a blood trail runs from the window past the wall gun to it |
| Second exit | D2 "CHAPEL NAVE" on the left edge of the view (north wall) |

## 14. Questions for `roblox-architect`

1. Add the map's own cost keys (`DOOR_COST_HLM_D1..D8`, `BOX_COST_HLM`, `UPGRADE_COST_HLM`, values in 6.4/6.6) to Config? The generator switches automatically.
2. Accept the `Flicker` part attribute (`candle` / `dying` / `pulse`) as the convention for a client flicker script (also usable on Zone-7's lamps)?
3. Accept the `SFX_*` placeholder parts with `SoundCue` / `Radius` / `Volume` / `Loop` attributes as the ambience convention?
4. Power-on presentation hooks for this map: bell up-light to full, bell toll, sigils brighten.
5. Map selection: the game currently loads whichever map the Rojo project contains (`game+<map>.project.json`). An in-game map choice is a separate design.

## 15. QA checks to request (`qa-engineer`)

Spawn-to-player reachability for all 30 spawns in Studio pathfinding · 24 scaled zombies through each door and the ossuary tunnels at once · loop timing per zone vs run/sprint zombies · out-of-bounds: arcade roof edges (12), garden top (7), choir screen (8), engine (8), gallery (12), lychgate posts · sightline exploits (shooting from spots zombies cannot reach) · fire-hazard strip vs the sanctum lanes · readability: zombies visible at 40 studs in every fight space with the dark lighting · hexball machines GUM-1/GUM-2 appear and do not block the cloister / ossuary lanes.

## 16. What to playtest first (owner)

1. Spawn: do you see the window, the wall gun and the door on the first screen? Is it too dark (raise `ExposureCompensation` in `lighting.project.json` first)?
2. Round 1–3 in the yard: zombies from BAR-Y2 and BAR-Y1 climb in and never stand stuck for 12 s.
3. Open D2 → nave → D5 → bell tower → pull the bell engine lever (PWR-1) → D7 → ossuary → D8 opens only after power → sanctum Forge.
4. The ossuary tunnels at round 8+: tense but not unfair? Any zombie stuck at a pier corner?
5. Hexball machines (GUM-1 cloister, GUM-2 ossuary) build and sell.
6. Frame rate in the sanctum (pit fires + embers + 2 shadowed lights).

## Revisions

- 2026-12-04 — paper plan + full greybox + horror lighting + detail pass (level-designer, owner request "a scary map with a BO3 theme"; pre-approved run, no questions). PROPOSED. Not playtested.
