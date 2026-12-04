# Map plan — `test-arena` (Content track C2)

> Status: **APPROVED** by owner 2026-12-01 (paper plan; marker overrides in `architecture/map-markers.md` §9) · Stage: **greybox** (built 2026-12-01; greybox itself PROPOSED until owner walk-through and QA route check) · Last updated: 2026-12-04 · Agent: level-designer
> Purpose: a small test map for Phase 4 steps 3–8 (ZoneService + SpawnService, AI chase/melee, round loop, one hitscan gun, one wall-buy, player down/game over).
> Owner approval is required before any greybox (Rojo files) is built.

## 0. Dependencies and gaps (read first)

- **C1 is not done yet.** There is no `research/level-design/` principles doc, and the marker convention (section 7) has not been agreed with `roblox-architect`. This plan uses the convention from the `level-design` skill, marked PROPOSED. The design reasoning below is our own (`[HYPOTHESIS]`), not cited research.
- **Units:** `Config.UNITS_TO_STUDS` is `nil` (D-002, UQ-006). All layout sizes here are in **studs** and are Roblox build choices (`[ROBLOX]` HYPOTHESIS). No BO3 distance has been converted. The BO3 distances that will need conversion are listed in section 8.3.
- **NPC size:** Humanoid R6 is PROVISIONAL (D-005). Widths are chosen with plenty of spare room so they will not need to change if D-005 changes.

## 1. Concept

A disused **salt works** on a grey coast. Players start inside the **Boiling House**, a brick room where brine was once boiled down. One boarded window on its west wall faces a walled-in drying yard outside the map. A barred door on the north wall leads through a short passage into the **Brine Yard**, an open-air walled courtyard built around a large rusted **brine tank**. The tank is the training obstacle: players can circle it with a horde behind them. The theme is original (not based on any Treyarch map). It exists to test systems, not to look good. Display names are placeholders (D-004).

## 2. Size and key numbers

| Item | Value |
|---|---|
| Footprint | about 155 × 130 studs (X 0–155, Z 10–140), 1 floor, floor at Y = 0 |
| Players | 1–4 (`Config.MIN_PLAYERS`/`MAX_PLAYERS`) |
| Target session | short test runs, rounds 1–10 (HYPOTHESIS: enough for the round loop and the door purchase) |
| Zones | 2 (`zone_start`, `zone_yard`) |
| Zombie spawns | 8 (3 window, 4 riser, 1 open) |
| Barricades | 1 window |
| Doors | 1 |
| Player spawns | 4 (one area) |
| Interactable slots | 1 (wall-buy) |
| Est. part count | about 65 (section 9) |

## 3. Zone graph

```mermaid
graph LR
    subgraph zone_start["zone_start - Boiling House (start zone)"]
        PS["Player spawns PS-1..4"]
        WB1["Wall-buy slot WB-1"]
        BAR1["Barricade BAR-1 (west window)"]
        ZA4["ZS-A4 riser"]
    end
    subgraph outside["Drying-yard pocket (no zone volume, players cannot enter)"]
        ZA1["ZS-A1 window"]
        ZA2["ZS-A2 window"]
        ZA3["ZS-A3 window"]
    end
    subgraph zone_yard["zone_yard - Brine Yard"]
        TANK["Brine tank (training loop)"]
        ZB1["ZS-B1 riser"]
        ZB2["ZS-B2 riser"]
        ZB3["ZS-B3 riser"]
        ZB4["ZS-B4 open (east alcove)"]
    end
    ZA1 & ZA2 & ZA3 -->|tear boards, climb in| BAR1
    zone_start <-->|"DOOR-1 (CostKey DOOR_COST_TEST_D1), sets flag door_d1_open"| zone_yard
```

Adjacency is declared, not inferred from geometry (skill rule): `zone_start <-> zone_yard`, two-way, enabled by flag `door_d1_open`. `zone_yard` starts **disabled**.

Expected spawn behaviour (from `research/zombies/spawning-and-zones.md`, [DECOMP] STRONGLY SUPPORTED): before the door opens only `zone_start` spawns are active (ZS-A1..A4). After it opens, a player in either zone makes both zones active (occupied zone + enabled neighbours), so all 8 spawns are used. If no player is in a valid zone, fallback is `zone_start`.

## 4. Top-down layout

Scale: **1 character = 5 studs**. Cell at column `c`, row `r` covers X = 5c to 5c+5, Z = 5r to 5r+5. North is up (−Z). The coordinates in the tables (section 5) are the reference; the drawing is approximate.

```
      0         1         2         3
      0123456789012345678901234567890
  2       #########################
  3       #1....................2.#
  4       #.......................#
  5       #.......................#
  6       #.......................#        zone_yard (Brine Yard)
  7       #........TTTTTT.........###
  8       #........TTTTTT...........#
  9       #........TTTTTT..........4#      <- east alcove (open spawn)
 10       #........TTTTTT...........#
 11       #.......................###
 12       #.......................#
 13       #.......................#
 14       #.......................#
 15       #.....................3.#
 16       #####..##################
 17           #..#                         passage (part of zone_yard)
 18           #..#
 19       #####DD####                      DOOR-1
 20   #####.d.......#
 21   #a..#.........#
 22   #...W.r....P.P#                      zone_start (Boiling House)
 23   #b..W.........#
 24   #...#.........#
 25   #c..#......P.P#
 26   #####.........#
 27       ####G######
  ^ drying-yard pocket (zombies only)
```

Legend:

| Symbol | Meaning |
|---|---|
| `#` | Wall, 16 studs high |
| `.` | Walkable floor |
| `T` | Brine tank, 12 studs high (solid, not climbable) |
| `D` | DOOR-1 (10 studs wide) |
| `W` | Window opening of BAR-1 (10 studs wide) |
| `r` | BAR-1 repair point (player side) |
| `a b c` | ZS-A1, ZS-A2, ZS-A3 — window spawns in the pocket |
| `d` | ZS-A4 — riser in the start room |
| `1 2 3` | ZS-B1, ZS-B2, ZS-B3 — risers in the yard |
| `4` | ZS-B4 — open spawn in the east alcove |
| `P` | Player spawns PS-1..PS-4 |
| `G` | Wall-buy slot WB-1 (on the inside of the south wall) |

### Flow

- **Critical path:** spawn in Boiling House → buy gun at WB-1 (optional) → hold the window → buy DOOR-1 → train around the tank in the Brine Yard.
- **Training loop:** around the brine tank (30 × 20 studs). Lanes around it: north 20, south 25, west 40, east 45 studs wide. A full loop is roughly 140–200 studs depending on the line taken (HYPOTHESIS; QA to check in play).
- **Chokepoints (deliberate):** the window (one way in for window spawns before the door opens) and the 10-stud passage behind DOOR-1.
- **Dead ends (deliberate):** the Boiling House itself (a "hold the room" test) and the east alcove (zombie-only start point; a player can walk in, it is 10 studs deep, so it is a small trap).
- **Roof:** Boiling House and the passage are roofed; the yard is open-air. The pocket and alcove are walled; players cannot reach the pocket.

## 5. Placement tables

Positions are the marker centre at floor level (Y about 0–3). Sizes are X × Z (× Y where it matters), in studs.

### 5.1 Zones (tag `Zone`)

| ZoneId | Display name (placeholder) | Volume part(s) X / Z range | Start zone | Enabled by |
|---|---|---|---|---|
| `zone_start` | Boiling House | V1: X 25–70, Z 100–135 (45 × 35, height 16) | yes | always enabled |
| `zone_yard` | Brine Yard | V1: X 25–140, Z 15–80 (115 × 65, height 16); V2 passage: X 45–55, Z 80–95 (10 × 15) | no | flag `door_d1_open` |

The pocket (X 5–20, Z 105–130) and the alcove (X 140–150, Z 40–55) have **no zone volume**: players are never meant to stand there, and spawns there belong to a zone through their `ZoneId` attribute.

### 5.2 Zombie spawns (tag `ZombieSpawn`)

| SpawnId | ZoneId | Kind | Position X, Z | Linked barricade | Notes |
|---|---|---|---|---|---|
| ZS-A1 | `zone_start` | `window` | 7.5, 107.5 | BAR-1 | in pocket |
| ZS-A2 | `zone_start` | `window` | 7.5, 117.5 | BAR-1 | in pocket, straight in line with the window |
| ZS-A3 | `zone_start` | `window` | 7.5, 127.5 | BAR-1 | in pocket |
| ZS-A4 | `zone_start` | `riser` | 32.5, 102.5 | — | NW corner of start room, about 27 studs from the nearest player spawn. Lets the one-zone step test both spawn kinds |
| ZS-B1 | `zone_yard` | `riser` | 27.5, 17.5 | — | NW corner of yard |
| ZS-B2 | `zone_yard` | `riser` | 132.5, 17.5 | — | NE corner of yard |
| ZS-B3 | `zone_yard` | `riser` | 132.5, 77.5 | — | SE corner of yard |
| ZS-B4 | `zone_yard` | `open` | 147.5, 47.5 | — | inside east alcove, walks in through a 15-stud opening (no boards) |

Kinds: `window` = must go through its barricade; `riser` = appears in the playable space and skips barricades (BO3 `riser_location` / find-flesh behaviour, [DECOMP] STRONGLY SUPPORTED, barricades.md); `open` = spawns out of view and walks in through an unboarded gap. All three feed one active spawn list (spawning-and-zones.md). Rise animation and timing are out of scope here (AI step).

### 5.3 Barricade (tag `Barricade`)

| BarricadeId | ZoneId (player side) | Opening | Linked spawns | Repair point | Attack spots |
|---|---|---|---|---|---|
| BAR-1 | `zone_start` | west wall of Boiling House at X 20–25, Z 110–120; 10 wide × 8 high, sill at 0 | ZS-A1, ZS-A2, ZS-A3 | X 30, Z 115 (5 studs inside the wall) | up to 3 slots on the pocket side, at X 17, Z 111 / 115 / 119 (count is a tunable, see 8.1) |

- Boards: count from tunable `BARRICADE_BOARD_COUNT` (6 is HYPOTHESIS, UQ-020). The greybox will hold 6 board parts; fewer can be hidden.
- Sill at 0 studs so R6 Humanoids can walk through without a mantle or jump (HYPOTHESIS; a real sill and climb animation come later).
- Players must not leave through the window. This needs a player-only blocker (question for `roblox-architect`, section 10).
- At least 25 studs of open floor in front of the window, so the repair zone and reach-through area can be resized once units are converted.

### 5.4 Door (tag `Door`)

| DoorId | Kind | Position / size | Zones joined | CostKey | Flag set on open |
|---|---|---|---|---|---|
| DOOR-1 | `door` (barred iron door; could be `debris` instead, same logic) | north wall of Boiling House, X 45–55, Z 95–100; 10 wide × 12 high | `zone_start` <-> `zone_yard` | `DOOR_COST_TEST_D1` | `door_d1_open` |

### 5.5 Player spawns (tag `PlayerSpawn`)

| SpawnId | ZoneId | Position X, Z | Facing |
|---|---|---|---|
| PS-1 | `zone_start` | 57.5, 112.5 | west (towards the window) |
| PS-2 | `zone_start` | 67.5, 112.5 | west |
| PS-3 | `zone_start` | 57.5, 127.5 | west |
| PS-4 | `zone_start` | 67.5, 127.5 | west |

Spaced 10–15 studs apart so 4 R6 characters never overlap. Nearest zombie spawn (ZS-A4) is about 27 studs away; the window is about 35 studs away.

### 5.6 Interactable slots (tag `InteractSlot`)

| SlotId | ZoneId | Kind | Position X, Z | Faces | Item | CostKey |
|---|---|---|---|---|---|---|
| WB-1 | `zone_start` | `wallbuy` | 42.5, 134 (inside of south wall) | north | `harrow_smg` (D-025; was `weapon_hitscan_test`) | `WALLBUY_COST_TEST_WB1` |
| WB-2 | `zone_yard` | `wallbuy` | 82.5, 15.5 (inside of yard north wall) | south | `bastion_ar` (D-025) | `WALLBUY_COST_TEST_WB2` (1200) |
| WB-3 | `zone_yard` | `wallbuy` | 110, 79.5 (inside of yard south-east wall) | north | `warden_dmr` (D-025) | `WALLBUY_COST_TEST_WB3` (1500) |
| WB-4 | `zone_yard` | `wallbuy` | 95, 15.5 (inside of yard north wall) | south | `gravel_12` (run item 4) | `WALLBUY_COST_TEST_WB4` (1250) |
| WB-5 | `zone_yard` | `wallbuy` | 105, 15.5 (inside of yard north wall) | south | `bulwark_lmg` (run item 4) | `WALLBUY_COST_TEST_WB5` (2500) |
| WB-6 | `zone_yard` | `wallbuy` | 115, 15.5 (inside of yard north wall) | south | `thresher_rx` (run item 4) | `WALLBUY_COST_TEST_WB6` (4000) |
| WB-7 | `zone_yard` | `wallbuy` | 32.5, 15.5 (inside of yard north wall) | south | `wasp_mp` (D-039) | `WALLBUY_COST_RARITY (tier price)` |
| WB-8 | `zone_yard` | `wallbuy` | 42.5, 15.5 (inside of yard north wall) | south | `ridgeback_ar` (D-039) | `WALLBUY_COST_RARITY (tier price)` |
| WB-9 | `zone_yard` | `wallbuy` | 52.5, 15.5 (inside of yard north wall) | south | `hushline_pdw` (D-039) | `WALLBUY_COST_RARITY (tier price)` |
| WB-10 | `zone_yard` | `wallbuy` | 62.5, 15.5 (inside of yard north wall) | south | `quartet_sg` (D-039) | `WALLBUY_COST_RARITY (tier price)` |
| WB-11 | `zone_yard` | `wallbuy` | 72.5, 15.5 (inside of yard north wall) | south | `sunder_rl` (D-039) | `WALLBUY_COST_RARITY (tier price)` |
| WB-12 | `zone_yard` | `wallbuy` | 127.5, 15.5 (inside of yard north wall) | south | `nightcleaver` (D-039) | `WALLBUY_COST_RARITY (tier price)` |
| WB-13 | `zone_yard` | `wallbuy` | 137.5, 15.5 (inside of yard north wall) | south | `lumen_lance` (D-039) | `WALLBUY_COST_TEST_WB6 (4000, legendary debug slot)` |
| BOX-T1 | `zone_yard` | `box` | 28.5, 47.5 (yard west side, floor) | — | Reliquary (D-041) | `BOX_COST_TEST` (950) |
| FORGE-T1 | `zone_yard` | `upgrade` | 90, 77 (yard south side, floor) | — | Blood Forge (D-041, no power switch here: always on) | `UPGRADE_COST_TEST` (5000) |

Box and upgrade slots added 2026-12-02 (D-041); no power slot (the forge is always on here).

## 6. Corridor and opening widths (NPC size)

| Opening | Width (studs) | Why |
|---|---|---|
| Passage behind DOOR-1 | 10 | R6 is about 4 studs wide and 5 tall ([ROBLOX], standard R6 proportions; check in Studio). 10 studs lets 2 zombies pass side by side and leaves room for pathfinding agent radius (Roblox default `AgentRadius` 2; check current docs) |
| DOOR-1 | 10 | same as passage |
| BAR-1 window | 10 (8 high) | room for up to 3 attack spots side by side |
| East alcove opening | 15 | open spawn, no choke wanted |
| Narrowest lane round tank | 20 | training loop must not jam |

All widths are HYPOTHESIS until the R6 benchmark (D-005) is final and QA has watched 24 zombies use them.

## 7. Marker convention — PROPOSED, pending `roblox-architect`

From the `level-design` skill. All marker parts: `Anchored = true`, `CanCollide = false`, `CanQuery = true`, `CanTouch = false`, `Transparency = 1` in play (visible in Studio via a debug toggle), unless the part is also real geometry (door panel, boards).

| Tag (CollectionService) | Attributes | Example |
|---|---|---|
| `Zone` | `ZoneId` (string), `IsStartZone` (bool), `EnableFlag` (string, empty = always enabled) | V1 of `zone_yard`: `ZoneId="zone_yard"`, `IsStartZone=false`, `EnableFlag="door_d1_open"` |
| `ZombieSpawn` | `SpawnId` (string), `ZoneId` (string), `Kind` (`window` / `riser` / `open`), `BarricadeId` (string, only for `window`) | ZS-A1: `Kind="window"`, `BarricadeId="BAR-1"` |
| `Barricade` | `BarricadeId`, `ZoneId`, `Links` (comma-separated spawn ids). Children: `Board1..BoardN` (parts), `RepairPoint` (Attachment), `AttackSpot1..N` (Attachments) | BAR-1: `Links="ZS-A1,ZS-A2,ZS-A3"` |
| `Door` | `DoorId`, `Kind` (`door` / `debris`), `Links` (the two ZoneIds), `CostKey` (Config key name, never a number), `Flag` | DOOR-1: `Links="zone_start,zone_yard"`, `CostKey="DOOR_COST_TEST_D1"`, `Flag="door_d1_open"` |
| `PlayerSpawn` | `SpawnId`, `ZoneId`, `Order` (1–4) | PS-1: `Order=1` |
| `InteractSlot` | `SlotId`, `ZoneId`, `Kind` (`wallbuy`), `ItemId`, `CostKey` | WB-1: `ItemId="weapon_hitscan_test"` |

Adjacency is declared on the `Door` (`Links` + `Flag`). Zones that touch with no door would need an extra declaration (e.g. an `Adjacent` attribute) — not needed in this map. Where the map lives: `Workspace.Map` from `maps/test-arena/test-arena.project.json` (skill rule; `default.project.json` not changed).

## 8. Tunables

### 8.1 Gameplay tunables (Config keys; values owned by `roblox-architect`)

| Key | Used by | Proposed value | Status |
|---|---|---|---|
| `DOOR_COST_TEST_D1` | DOOR-1 | none | **UNKNOWN** — BO3 door/debris costs are not researched yet (barricades.md excludes doors); needs a value from research or a declared test value |
| `WALLBUY_COST_TEST_WB1` | WB-1 | none | **UNKNOWN** — weapon research is TBD (game-systems.md) |
| `BARRICADE_BOARD_COUNT` | BAR-1 | 6 | HYPOTHESIS ([COMMUNITY], UQ-020) |
| `BARRICADE_ATTACK_SPOTS` | BAR-1 | 1–3 (greybox provides 3 attachments) | UNKNOWN (UQ-020) |

### 8.2 Build tunables (greybox geometry, studs, [ROBLOX] HYPOTHESIS)

| Name | Value |
|---|---|
| Wall height | 16 |
| Wall thickness | 5 (one grid cell; can thin to 2 in greybox) |
| Passage / door width | 10 |
| Window width × height, sill | 10 × 8, sill 0 |
| Tank size (X × Z × Y) | 30 × 20 × 12 |
| Player spawn spacing | 10–15 |

### 8.3 BO3 distances that will need `Config.UNITS_TO_STUDS` (not converted — factor is nil)

| BO3 value | Meaning | Source / confidence | Layout check once converted |
|---|---|---|---|
| 94.21 u radius, 94.21 u height | window repair trigger | barricades.md §3.3, [DECOMP] STRONGLY SUPPORTED | must fit in the 25+ studs clear in front of BAR-1 |
| 109.8 u | reach-through attack range | barricades.md §3.2, [DECOMP] STRONGLY SUPPORTED | must not reach player spawns (about 35 studs from the window) |
| 51 u | reach-through victim must be this close to the repair point | barricades.md §3.2, [DECOMP] STRONGLY SUPPORTED | — |
| 500 u | zombie search distance for a barrier | barricades.md §5, [DECOMP] STRONGLY SUPPORTED | pocket spawns must be within it of BAR-1 (they are 10–15 studs away) |
| 24 u | failsafe "has not moved" distance | spawning-and-zones.md, [DECOMP] STRONGLY SUPPORTED | — |
| 64 u melee, 30 u goal radius | zombie attack / path goal | roblox-mapping.md (Units) | passage and lane widths |
| z < −1000 | failsafe below-world check | spawning-and-zones.md | Roblox uses `FallenPartsDestroyHeight` instead; architect to decide |

## 9. Part-count estimate

| Group | Parts |
|---|---|
| Floors (yard, passage, room, pocket, alcove) | 5 |
| Walls (yard 6 segments, alcove 3, passage 2, room 9 incl. door/window headers, pocket 3) | 23 |
| Roof (room + passage) | 2 |
| Brine tank | 1–2 |
| Door panel (geometry + `Door` marker) | 1 |
| Barricade: frame marker + 6 boards + player blocker | 8 |
| Zone volumes | 3 |
| Zombie spawn markers | 8 |
| Player spawn markers | 4 |
| Wall-buy slot | 1 |
| Light sources (in-room lamps) | 3–4 |
| **Total** | **about 60–65** |

Small enough that StreamingEnabled does not matter for this map (HYPOTHESIS); whole map fits on one Studio screen.

## 9a. Greybox as built (2026-12-01)

Files (Rojo 7.7.1, text only):

| File | Contents |
|---|---|
| `test-arena.project.json` | Map alone: `Workspace.Map` (from `map/`) + `Lighting` (from `lighting.project.json`) |
| `game+test-arena.project.json` | `default.project.json` tree (nested via `$path`) + the same `Workspace.Map` and `Lighting`. `default.project.json` is unchanged. |
| `lighting.project.json` | Lighting + Atmosphere (nested project whose root is the `Lighting` service) |
| `map/Geometry.model.json` | Floor, 22 walls, 2 roofs, brine tank |
| `map/Lights.model.json` | 4 lamp parts with `PointLight`s |
| `map/Markers/Zones.model.json`, `ZombieSpawns.model.json`, `PlayerSpawns.model.json`, `InteractSlots.model.json`, `DOOR-1.model.json` | Tagged markers |
| `map/Markers/BAR-1/` | `Barricade` Model (`init.meta.json`): `Frame` (PrimaryPart, with `RepairPoint` + `AttackSpot1..3`), `Board1..6`, `PlayerBlocker` (+ `PathfindingModifier` `Label = "Barricade"`) |

Part count, actual vs estimate (§9):

| Group | Estimate | Actual | Note |
|---|---|---|---|
| Floors | 5 | 1 | one 155 × 130 slab under everything (fewer parts; walls enclose it) |
| Walls | 23 | 22 | incl. door header and window header |
| Roof | 2 | 2 | |
| Brine tank | 1–2 | 1 | |
| Door panel | 1 | 1 | |
| Barricade (frame + 6 boards + blocker) | 8 | 8 | |
| Zone volumes | 3 | 3 | |
| Zombie spawns | 8 | 8 | |
| Player spawns | 4 | 4 | |
| Wall-buy slot | 1 | 1 | |
| Lamps | 3–4 | 4 | 3 in the room, 1 in the passage |
| **Total `Part`s** | **60–65** | **55** | plus 4 PointLights, 4 Attachments, 1 PathfindingModifier, 1 Model, 8 Folders |

Build choices (all [ROBLOX] HYPOTHESIS, change after playtest):

- Floor top at Y = 0, walls Y 0–16, roofs Y 16–17, tank Y 0–12, door Y 0–12 with a header above it, window opening Y 0–8 with a header above it.
- Marker parts follow `map-markers.md` §2 (Anchored, CanCollide/CanTouch/CanQuery false, CastShadow false, Transparency 0.7, tag colour). `DOOR-1` and the boards are real geometry and keep normal properties (boards `CanCollide = false`).
- `PlayerBlocker`: CanCollide true, `CollisionGroup = "PlayerBlocker"`, Transparency 1, and also `CanQuery = false` / `CanTouch = false` so players can shoot zombies through the window (map-markers.md does not state these two; question for the architect below).
- Spawn markers 2 × 1 × 2 at Y 0–1. Front faces: window spawns face east (the window), ZS-B4 faces west, risers face the room/yard centre, player spawns face west, WB-1 faces north (front face at Z = 134, part Z 134–135 against the wall).
- `RepairPoint` at (30, 3, 115); `AttackSpot1..3` at X 17, Y 3, Z 115 / 111 / 119 (priority 1 = centre). The frame is axis-aligned, so attachment offsets equal world offsets.
- Boards: 6 planks 0.4 × 0.8 × 11 on the pocket side of the opening (X 20.8–21.2), Y centres 0.8 to 7.3.
- The doorway cell (X 45–55, Z 95–100) is in no zone volume, as in §5.1. A player standing in the open doorway is briefly in no zone.

Rojo notes (verified by building and decoding the `.rbxlx`): `Tags` as a property array (`"Tags": ["Zone"]`) and the `attributes` field both serialize; `PrimaryPart` is set with Rojo 7.5+ ref linking (`"id"` at the root of `Frame.model.json` + attribute `Rojo_Target_PrimaryPart` on the Model). Side effect: the attribute `Rojo_Target_PrimaryPart = "bar1_frame"` stays on the `BAR-1` Model at runtime. A child-level `"id"` inside one model file did **not** resolve in 7.7.1, so the frame has its own file.

## 9b. Stuck-zombie pass (2026-12-04, next-10-steps #13)

Report: zombies "stuck for 12 s" in round 1 (that is `ZombieAIService`'s despawn after `ZOMBIE_STUCK_DESPAWN_SECONDS`).
Round 1 only uses `zone_start` spawns: ZS-A1..A3 behind BAR-1 and the riser ZS-A4. Traced with the new offline tool
`python -I maps/tools/route_check.py maps/test-arena/map` (method in its header; geometric model, [ROBLOX] HYPOTHESIS):

| Finding | Evidence | Fix |
|---|---|---|
| A window zombie that drops to chase while still in the pocket cannot path out (the barricade's PathfindingModifier costs `math.huge`), steers straight at the player and gets pinned in the square pocket's corners beside the window. It drops to chase when its scripted entry times out after 20 s, which happens to the 4th+ zombie waiting for a free attack spot (the wait does not refresh the entry timer) | pocket-escape check: 67 % of start/target pairs got out before, 100 % after | two funnel walls `Funnel_BAR-1_1/2` from the window jambs (X 20, Z 110 / 120) to the pocket's back corners, 25° off the wall normal; attack spots keep ≥ 2.4 studs clear |
| ZS-A1 / ZS-A3 stood 2.5 studs from the pocket walls (a 1.18-scaled zombie is ~4.7 across) | spawn-clearance check, borderline | ZS-A1..A3 moved onto the window band at X 10, Z 110 / 115 / 120 |
| ZS-A4 riser 2.5 studs from the north wall | same | moved to X 35, Z 105 |
| **Not a map fault, most likely the round-1 case:** a zombie that has come through the window walks to the RepairPoint and only leaves its entry within 2.5 studs of it; it does not melee in that stage. The repair prompt is on the same RepairPoint, so a player repairing there blocks it → no progress → despawned after 12 s | `ZombieAIService.tickEntry` (read, not run) | handed to `roblox-architect` / `luau-developer`: finish the entry when a player is in melee range or the zombie is past the wall plane; refresh the entry timer while queued |

Two parts added (the funnels). `lune run tests/tools/validate_map.luau maps/test-arena/map` passes. Place file rebuilt:
`rojo build maps/test-arena/game+test-arena.project.json -o builds/test-arena.rbxlx`. Needs an owner playtest of round 1.

## 10. Questions for other agents

- **roblox-architect:** (1) confirm or change the marker tags/attributes in section 7; (2) how players are kept out of the window while zombies can pass (collision groups?); (3) should zombies path *to* attack spots and only through the window once all boards are gone (BO3 blocks nav until then, barricades.md §3.2); (4) door cost and wall-buy cost values or declared test values; (5) player spawns as plain marker parts placed by PlayerStateService vs Roblox `SpawnLocation`; (6) adjacency declared on `Door` vs a separate map data file.
- **qa-engineer (after greybox):** every spawn reaches every opened zone; window spawns reach BAR-1 and climb in; ZS-B4 leaves the alcove; loop around the tank works with 24 zombies; no stuck spots at corners, door frame or window; players cannot get on the tank, over walls or into the pocket; ZS-A4 riser does not feel unfair at round 1.
- **luau-developer:** will get the Rojo files and marker list after owner approval of this plan and the architect's convention.

## 11. What the owner should check

1. Theme and names (salt works, Boiling House, Brine Yard) are fine as test placeholders.
2. The layout is small and simple enough for steps 3–8, and one window + one door + one wall-buy is enough.
3. The riser (ZS-A4) inside the start room: keep it (tests both spawn kinds before the door opens) or remove it.
4. The door and wall-buy costs have no value yet — agree that the architect proposes test values (or that research comes first).
5. Sill height 0 on the window (no climbing for now) is acceptable for a test map.
6. Agree that C1 (marker convention with the architect) is settled before the greybox is built.

## Revisions

| Date | Change | Reason |
|---|---|---|
| 2026-12-01 | First paper plan | Roadmap C2 |
| 2026-12-01 | Paper plan APPROVED by owner. Open items in §0, §7, §8.1 and §10 answered by `roblox-architect` in [`architecture/map-markers.md`](../../architecture/map-markers.md) §9 (PROPOSED): marker attribute changes (door `ZoneA`/`ZoneB` instead of `Links`, no `Links` on `Barricade`, `CanQuery = false`, `PlayerBlocker` child, `OneWay`), collision-group player blocker at the window, window zombies wait at attack spots until all boards are open, player spawns via `PlayerSpawn` markers with `CharacterAutoLoads = false`, test placeholder values (door 750, wall-buy 500, attack spots 3). The plan body above is not rewritten; where it differs, `map-markers.md` wins. | Owner approval; C1 marker convention |
| 2026-12-01 | Greybox built (Stage paper → greybox): Rojo files under `maps/test-arena/`, markers per `map-markers.md` (18 tagged instances: Zone 3, ZombieSpawn 8, PlayerSpawn 4, Barricade 1, Door 1, InteractSlot 1), 55 parts vs about 60–65 estimated (one floor slab instead of 5). See §9a. | Owner go-ahead for greybox; D-011/D-013 |
| 2026-12-04 | Stuck-zombie pass (§9b): pocket funnel walls, window spawns ZS-A1..A3 moved onto the window band, riser ZS-A4 moved off the wall; code-side cause (entry "through" stage vs a player at the RepairPoint) handed on. | next-10-steps #13 |
