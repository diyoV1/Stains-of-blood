# Map plan — `chernobyl` (first real map)

> Status: **APPROVED** (paper plan, decision **D-017 APPROVED** by owner 2026-12-02) · Stage: **paper** · Last updated: 2026-12-02 · Agent: level-designer
> Nothing is built yet. Next step: greybox of the prototype slice.
> Location: `maps/chernobyl/` (owner choice, follows repo convention).

## 0. Ground rules and inputs (read first)

- **Original design.** The layout, zone names, landmarks and story are our own. It is not based on any Treyarch/Activision map, and it does not copy any one real plant's floor plan. The patterns used (start area with two exits, a ring of zones, a loop around a big obstacle, a power switch, a final upgrade room) are generic to the round-based survival genre `[HYPOTHESIS]`.
- **Things we deliberately avoid** because other Call of Duty games already used them in a Soviet/Pripyat setting: a fairground Ferris wheel, a giant over-the-horizon radar array, a rocket launch pad, a particle accelerator. `[HYPOTHESIS]` (avoidance list from general franchise knowledge; not a sourced claim).
- **Units.** `Config.UNITS_TO_STUDS` is still `nil` (D-002, UQ-006). Every size here is a Roblox build choice in studs, `[ROBLOX]` HYPOTHESIS. No BO3 distance is converted in this plan.
- **Movement this map is sized for** (`implementation/shared/MovementConfig.luau` and `Config.luau`, D-014, all `[ROBLOX]` HYPOTHESIS):

| Value | Studs / s or studs | What it means for the layout |
|---|---|---|
| Walk 16, sprint 24, crouch 8 | speed | A 160-stud loop takes 10 s at walk |
| Stamina 4 s, drain 1/s, regen delay 1 s, regen 2/s | time | About 96 studs of sprint before a 1 s pause, then 2 s to refill. Straight runs longer than ~100 studs feel long |
| Jump height 5, mantle 2–4.5 | height | Any ledge 2–4.5 tall can be climbed by players. Zombies may not climb it → **no player-only ledges** (camping exploit). Loop obstacles are ≥ 6 tall or ≤ 1.5 tall |
| Zombie walk 7.2, run 15.2, sprint 22.1 | speed (Config ratios × player speed) | A walking player gains only 0.8 studs/s on runners and **loses** 5.9 studs/s to sprinters. Late-round loops must be long and wide so players can weave, not just outrun |
| NPC R6, about 4 wide (D-005 PROVISIONAL) | width | Doors and corridors ≥ 10 wide, loop lanes ≥ 16 wide |

- **Marker convention:** `architecture/map-markers.md` (D-011, APPROVED). Zone, ZombieSpawn, Barricade, Door, PlayerSpawn and InteractSlot `wallbuy` are covered. **Perk, Reliquary, Blood Forge, power switch and hazard markers are not in the convention yet** → questions for `roblox-architect` (section 14).
- **Names** come from `architecture/roblox-mapping.md` (placeholders except "Blood", D-004): Second Wind, Iron Vial, Quickhands, Twin Fang, Reliquary, Blood Forge.
- **Art:** D-016 (APPROVED) — all art in-house in Studio. No Creator Store assets.

## 1. Story and mood (3 lines)

1. Decades after a reactor accident, the sealed **Zone-7 power complex** has started glowing again, and the dead from the evacuated town walk toward the light.
2. Players force the outer checkpoint gate, push through the empty town, the offices and the cooling pond, restart the plant's power from the control room, and reach the reactor core.
3. Mood: cold grey-blue silence broken by cyan-green radioactive glow and red alarm light — the closer you get to the core, the brighter and more dangerous it gets.

(Display name: **"Zone-7"** in game (owner choice, D-017). `chernobyl` is the internal map id only.)

## 2. Key numbers

| Item | Value |
|---|---|
| Footprint (play space) | about 380 × 400 studs (X 40–420, Z 0–400), one main floor at Y = 0, decorative upper catwalks |
| Players | 1–4 |
| Target session | 20–60 min to reach the core (HYPOTHESIS; check in playtests) |
| Zones | **7** (start + 6 unlockable) |
| Doors / debris | **8** |
| Zombie spawns | **29** (18 window, 10 riser, 1 open) |
| Barricades (windows) | **11** |
| Player spawns | 4 |
| Interactable slots | **17** (6 wall-buy, 5 perk, 4 Reliquary, 1 power, 1 Blood Forge) |
| Hazard areas | 5 (3 radiation, 2 fire) |
| Part budget | about 6,000 parts map-wide (section 12) |

## 3. Zone graph

```mermaid
graph LR
    G["zone_checkpoint<br/>Outer Checkpoint Gate<br/>(START)"]
    S["zone_street<br/>Town Street"]
    A["zone_admin<br/>Admin Building"]
    P["zone_pond<br/>Cooling Pond"]
    T["zone_turbine<br/>Turbine Hall"]
    K["zone_control<br/>Control Room (power)"]
    R["zone_core<br/>Reactor Core (Blood Forge)"]

    G <-->|"D1 debris · DOOR_COST_CHB_D1"| S
    G <-->|"D2 door · DOOR_COST_CHB_D2"| A
    S <-->|"D3 door · DOOR_COST_CHB_D3"| A
    S <-->|"D4 fence gate · DOOR_COST_CHB_D4"| P
    A <-->|"D5 service door · DOOR_COST_CHB_D5"| T
    P <-->|"D6 debris · DOOR_COST_CHB_D6"| T
    T <-->|"D7 door · DOOR_COST_CHB_D7"| K
    K <-->|"D8 blast door · DOOR_COST_CHB_D8 + power_on?"| R
```

- All links two-way. Every non-start zone starts disabled and is enabled by the flag of the first door bought into it (map-markers.md §3.4).
- **Two rings:** G–S–A (small ring near spawn) and S–P–T–A (big ring). Players can open the map in any order on the way to T; this gives route choice and stops one zone from being a forced funnel `[HYPOTHESIS]`.
- **Critical path** (cheapest way to the core): G → S → P → T → K → R, or G → A → T → K → R. Both need 4–5 doors.
- **D8 (core blast door)** should also need the power to be on. Whether a door can require a flag is a rule question for `roblox-architect` (section 14).

## 4. Top-down layout

Scale: **1 column = 10 studs (X), 1 row = 20 studs (Z)**. North is up (−Z). X starts at column 0 = X 0. Row 0 = Z 0–20. Approximate; the coordinate tables in sections 5–7 are the reference.

```
col  0         1         2         3         4
     01234567890123456789012345678901234567890123
r 0  ............RRRRRRRRRRRRRR..................   R  Reactor Core (zone_core)
r 1  ....CCCCCCCCRRRRROOOORRRRR..................   O  reactor shaft (not walkable, cyan glow)
r 2  ....CCCCCCCC8RRRROOOORRRRR..................   C  Control Room (zone_control, power switch)
r 3  ....CCCCCCCCRRRRROOOORRRRR..................
r 4  ....CCC7CCCCRRRRRRRRRRRRRRPPPPPPPPPPPPPPPP..   P  Cooling Pond (zone_pond)
r 5  ....TTTTTTTTTTTTTTTTTTTTTTPPPPPPPPPPPPPPPP..   w  pond water (not walkable)
r 6  ....TTTTXXXXXXXXXXXXXXTTTT6PPPwwwwwwwwPPPP..   T  Turbine Hall (zone_turbine)
r 7  ....TTTTXXXXXXXXXXXXXXTTTTPPPPwwwwwwwwPPPP..   X  turbine casings (loop obstacle)
r 8  ....TTTTTTTTTTTTTTTTTTTTTTPPPPwwwwwwwwPPPP..
r 9  ..........5a....SSSSSSSSSSPPPPwwwwwwwwPPPP..   a  service corridor (part of zone_admin)
r10  ......AAAAAAAAAASSSSSSSSSSPPPPwwwwwwwwPPPP..   S  Town Street (zone_street)
r11  ......AAAAAAAAAASSSSmmSSSS4PPPwwwwwwwwPPPP..   m  wrecked-vehicle median (loop obstacle)
r12  ......AAAKKKKAAA3SSSmmSSSSPPPPwwwwwwwwPPPP..   A  Admin Building (zone_admin)
r13  ......AAAKKKKAAASSSSmmSSSSPPPPPPPPPPPPPPPP..   K  stair/records core (loop obstacle)
r14  ......AAAAAAAAAASSSSmmSSSSPPPPPPPPPPPPPPPP..
r15  ......AAAAAAAAAASSSSSSSSSS..................
r16  ......AAAAAAAAAASSSSSSSSSS..................
r17  ..........G22GGGGGGG11GGGG..................   G  Outer Checkpoint Gate (zone_checkpoint, START)
r18  ..........GGGGGGhhhGGGGGGG..................   h  guard hut (loop obstacle)
r19  ..........GGGGGGGGGGGGGGGG..................   1–8 doors D1–D8
                                                    .  outside play space (spawn pockets, backdrop)
```

Spawn pockets (zombie-only spaces behind barricades, 10–20 studs deep) sit in the `.` area next to each barricade. Backdrop (cooling towers, distant blocks, fences) sits outside the footprint, north and east.

## 5. Zones in detail

Sizes are floor area X × Z in studs. Heights are ceiling heights. Loop lengths are measured on the lane centre line at walk speed 16 (HYPOTHESIS; QA to time in play).

### 5.1 `zone_checkpoint` — Outer Checkpoint Gate (START)

| Item | Plan |
|---|---|
| Box | X 100–260, Z 340–400 · **160 × 60**, open air, perimeter fence 12 tall |
| Look | Concrete apron, two boom barriers, a rusty guard hut, sandbag lines (≤ 1.5 tall, see section 0), a dead bus parked against the south fence, a big "RESTRICTED ZONE" sign |
| Loop | Around the guard hut (20 × 14, 12 tall): lanes 18–22 wide, **about 165 studs ≈ 10 s**. Early-round loop only |
| Chokepoints | D1 (10 wide) and D2 (10 wide) once open |
| Barricades | BAR-G1 west fence gap · BAR-G2 east booth window |
| Spawns | 4 (3 window, 1 riser) |
| Interactables | WB-G1 (tier 1 weapon), PK-1 Second Wind |
| Exits | D1 north → Town Street · D2 north-west → Admin Building |
| Hazards | none (the start must be safe to learn the game) |

### 5.2 `zone_street` — Town Street

| Item | Plan |
|---|---|
| Box | X 160–260, Z 180–340 · **100 × 160**, open air, facades 20–30 tall |
| Look | Cracked asphalt, wrecked cars and a crashed army truck in a median line, a bus shelter, dead trees, shopfronts with broken windows, overhead power lines |
| Loop | Around the median (20 × 80, cars stacked ≥ 6 tall so nobody mantles them): lanes 30–40 wide, **about 240 studs ≈ 15 s**. The main early training loop |
| Chokepoints | D1 south, D3 west, D4 east |
| Barricades | BAR-S1 shopfront window on the east wall near Z 320 |
| Spawns | 4 (2 window, 2 riser from manholes) |
| Interactables | WB-S1 (tier 1), PK-2 Quickhands, BOX-1 Reliquary (first location) |
| Hazards | HZ-R1 radiation pocket at the crashed truck's leaking cask (north end, off the main lane) |

### 5.3 `zone_admin` — Admin Building

| Item | Plan |
|---|---|
| Box | X 60–160, Z 200–340 · **100 × 140**, indoor, ceiling 18; plus service corridor X 100–120, Z 180–200 (20 × 20) |
| Look | Reception, offices, a records room, a central stair/records core, filing cabinets, toppled desks, propaganda-style posters (our own art, no real slogans) |
| Loop | Around the central core (40 × 40 block): corridors 16 wide, **about 220 studs ≈ 14 s**. Tight indoor loop, harder than the street |
| Chokepoints | D2 (south), D3 (east), D5 (north corridor, 10 wide, 20 long) |
| Barricades | BAR-A1 west window Z 240 · BAR-A2 west window Z 310 |
| Spawns | 4 (3 window, 1 riser through a broken floor) |
| Interactables | WB-A1 (tier 2), PK-3 Twin Fang, BOX-2 Reliquary |
| Hazards | HZ-F1 fire in the records room (a side room off the loop) |

### 5.4 `zone_pond` — Cooling Pond

| Item | Plan |
|---|---|
| Box | X 260–420, Z 80–300 · **160 × 220**, open air; water X 300–380, Z 120–260 (80 × 140) not walkable, steep banks + low rail |
| Look | Long concrete banks, a pump house on the north fence, rusted spray nozzles, a sunken boat, cooling towers on the skyline |
| Loop | Around the water: banks 20–40 wide, **about 480 studs ≈ 30 s**. The big late-round training area |
| Chokepoints | D4 (west), D6 (north-west) |
| Barricades | BAR-P1 pump-house window (north) |
| Spawns | 5 (2 window, 2 riser from the banks, 1 open through an east fence breach) |
| Interactables | WB-P1 (tier 2), PK-5 spare perk slot (reserved), BOX-3 Reliquary |
| Hazards | HZ-R2 radiation pocket on the south-east bank corner. It narrows the loop there to a 16-stud safe lane (risk choice, never a full block) |

### 5.5 `zone_turbine` — Turbine Hall

| Item | Plan |
|---|---|
| Box | X 40–260, Z 100–180 · **220 × 80**, indoor, ceiling 40, catwalks overhead (decoration only in v1) |
| Look | Three huge turbine casings in a row, pipes, an overhead crane, oil drums, broken skylights letting in cold blue moonlight |
| Loop | Around the turbine row (140 × 40): lanes 20 wide north/south, 40 at the ends, **about 440 studs ≈ 27 s** |
| Chokepoints | D5 (south-west corridor), D6 (east), D7 (north-west) |
| Barricades | BAR-T1 west wall · BAR-T2 south wall near X 70 |
| Spawns | 4 (3 window, 1 riser from a floor grate) |
| Interactables | WB-T1 (tier 3), PK-4 Iron Vial, BOX-4 Reliquary |
| Hazards | HZ-F2 oil fire at the east end of the turbine row. It burns only along the casing side; the east lane keeps ≥ 24 studs clear |

### 5.6 `zone_control` — Control Room (power)

| Item | Plan |
|---|---|
| Box | X 40–120, Z 20–100 · **80 × 80**, indoor, ceiling 16 |
| Look | Curved wall of control panels, a central console island, dead CRT screens, a big wall-mounted power lever, red alarm beacons |
| Loop | Around the console island (30 × 12): lanes 16 wide, **about 150 studs ≈ 9 s**. Deliberately short — a dangerous "hold" room, not a training spot |
| Chokepoints | D7 (south), D8 (east) |
| Barricades | BAR-K1 north window |
| Spawns | 3 (2 window, 1 riser from a cable trench) |
| Interactables | PWR-1 power switch, WB-K1 (tier 3) |
| Hazards | none (the power moment should be about the zombies, not the floor) |
| Event | When power turns on: alarms go red across the map, reactor glow brightens (presentation; rules → architect) |

### 5.7 `zone_core` — Reactor Core (final area)

| Item | Plan |
|---|---|
| Box | X 120–260, Z 0–100 · **140 × 100**, indoor, ceiling 50; reactor shaft X 170–210, Z 20–80 (40 × 60) not walkable, fenced at 6 tall |
| Look | The open reactor shaft glowing cyan from below, a ring of grated floor, coolant pipes, catwalks above, a cracked observation window into the turbine hall |
| Loop | Ring around the shaft: lanes 15–35 wide, **about 320 studs ≈ 20 s** |
| Chokepoints | D8 (west, the only way in) |
| Barricades | BAR-R1 east wall · BAR-R2 north wall |
| Spawns | 5 (3 window, 2 riser from coolant channels) |
| Interactables | FORGE-1 Blood Forge (on the ring, facing the shaft) |
| Hazards | HZ-R3 radiation along the shaft fence (a 4-stud strip; stepping close to the edge hurts) |

## 6. Placement tables

Positions are marker centres at floor level (Y 0–3), in studs. "Approx." because exact spots are fixed in the greybox.

### 6.1 Zones (tag `Zone`)

| ZoneId | Volume(s) | IsStartZone | Notes |
|---|---|---|---|
| `zone_checkpoint` | X 100–260, Z 340–400, Y 0–20 | true | Fallback zone |
| `zone_street` | X 160–260, Z 180–340, Y 0–30 | false | Enabled by D1 or D3 flag |
| `zone_admin` | X 60–160, Z 200–340, Y 0–18 + X 100–120, Z 180–200 | false | Two parts, same ZoneId |
| `zone_pond` | X 260–420, Z 80–300, Y 0–30 | false | Water inside the volume; that is fine (occupancy only) |
| `zone_turbine` | X 40–260, Z 100–180, Y 0–40 | false | |
| `zone_control` | X 40–120, Z 20–100, Y 0–16 | false | |
| `zone_core` | X 120–260, Z 0–100, Y 0–50 | false | |

Note: a zone is enabled by **one** `EnableFlag` (map-markers.md §3.1), but street, admin, pond and turbine can each be reached by two doors. → Architect question 1 (section 14).

### 6.2 Zombie spawns (tag `ZombieSpawn`)

| SpawnId | ZoneId | Kind | BarricadeId | Approx. position | Note |
|---|---|---|---|---|---|
| ZS-G1 | zone_checkpoint | window | BAR-G1 | X 90, Z 360 | west pocket |
| ZS-G2 | zone_checkpoint | window | BAR-G1 | X 90, Z 375 | west pocket |
| ZS-G3 | zone_checkpoint | window | BAR-G2 | X 270, Z 370 | east pocket |
| ZS-G4 | zone_checkpoint | riser | — | X 125, Z 385 | ≥ 90 studs from player spawns |
| ZS-S1 | zone_street | window | BAR-S1 | X 272, Z 315 | behind shopfront |
| ZS-S2 | zone_street | window | BAR-S1 | X 272, Z 328 | behind shopfront |
| ZS-S3 | zone_street | riser | — | X 180, Z 230 | manhole |
| ZS-S4 | zone_street | riser | — | X 240, Z 200 | manhole |
| ZS-A1 | zone_admin | window | BAR-A1 | X 48, Z 235 | west pocket |
| ZS-A2 | zone_admin | window | BAR-A1 | X 48, Z 248 | west pocket |
| ZS-A3 | zone_admin | window | BAR-A2 | X 48, Z 310 | west pocket |
| ZS-A4 | zone_admin | riser | — | X 140, Z 220 | broken floor |
| ZS-P1 | zone_pond | window | BAR-P1 | X 330, Z 68 | behind pump house |
| ZS-P2 | zone_pond | window | BAR-P1 | X 350, Z 68 | behind pump house |
| ZS-P3 | zone_pond | riser | — | X 285, Z 270 | west bank |
| ZS-P4 | zone_pond | riser | — | X 400, Z 110 | east bank |
| ZS-P5 | zone_pond | open | — | X 430, Z 200 | east fence breach, walks in, no boards |
| ZS-T1 | zone_turbine | window | BAR-T1 | X 28, Z 130 | west pocket |
| ZS-T2 | zone_turbine | window | BAR-T1 | X 28, Z 150 | west pocket |
| ZS-T3 | zone_turbine | window | BAR-T2 | X 70, Z 192 | pocket between hall and admin |
| ZS-T4 | zone_turbine | riser | — | X 160, Z 110 | floor grate |
| ZS-K1 | zone_control | window | BAR-K1 | X 70, Z 8 | north pocket |
| ZS-K2 | zone_control | window | BAR-K1 | X 90, Z 8 | north pocket |
| ZS-K3 | zone_control | riser | — | X 50, Z 90 | cable trench |
| ZS-R1 | zone_core | window | BAR-R1 | X 272, Z 30 | east pocket |
| ZS-R2 | zone_core | window | BAR-R1 | X 272, Z 50 | east pocket |
| ZS-R3 | zone_core | window | BAR-R2 | X 150, Z -12 | north pocket |
| ZS-R4 | zone_core | riser | — | X 135, Z 85 | coolant channel |
| ZS-R5 | zone_core | riser | — | X 245, Z 85 | coolant channel |

Count: **29** — window 18 (G1–G3, S1–S2, A1–A3, P1–P2, T1–T3, K1–K2, R1–R3), riser 10 (G4, S3, S4, A4, P3, P4, T4, K3, R4, R5), open 1 (P5).

### 6.3 Barricades (tag `Barricade`)

| BarricadeId | ZoneId | Opening (approx.) | Spawns | Note |
|---|---|---|---|---|
| BAR-G1 | zone_checkpoint | west fence, X 100, Z 360–370 | ZS-G1, ZS-G2 | fence gap boarded with planks |
| BAR-G2 | zone_checkpoint | east booth window, X 260, Z 365–375 | ZS-G3 | |
| BAR-S1 | zone_street | east shopfront, X 260, Z 315–325 | ZS-S1, ZS-S2 | |
| BAR-A1 | zone_admin | west window, X 60, Z 235–245 | ZS-A1, ZS-A2 | |
| BAR-A2 | zone_admin | west window, X 60, Z 305–315 | ZS-A3 | |
| BAR-P1 | zone_pond | pump-house window, X 335–345, Z 80 | ZS-P1, ZS-P2 | |
| BAR-T1 | zone_turbine | west wall, X 40, Z 135–145 | ZS-T1, ZS-T2 | |
| BAR-T2 | zone_turbine | south wall, X 65–75, Z 180 | ZS-T3 | |
| BAR-K1 | zone_control | north window, X 75–85, Z 20 | ZS-K1, ZS-K2 | |
| BAR-R1 | zone_core | east wall, X 260, Z 35–45 | ZS-R1, ZS-R2 | |
| BAR-R2 | zone_core | north wall, X 145–155, Z 0 | ZS-R3 | |

All openings 10 wide × 8 high, sill at 0 (same as test-arena, so R6 zombies walk through). Each needs ≥ 25 studs of clear floor on the player side for repair and reach-through (test-arena rule). No hazard within 20 studs of a repair point.

### 6.4 Doors (tag `Door`)

| DoorId | Kind | Joins (ZoneA ↔ ZoneB) | Opening (approx.) | CostKey | Placeholder cost | Flag |
|---|---|---|---|---|---|---|
| D1 | debris (rubble + boom barrier) | zone_checkpoint ↔ zone_street | X 200–220, Z 340 | `DOOR_COST_CHB_D1` | 750 | `chb_d1_open` |
| D2 | door (chain-locked gate) | zone_checkpoint ↔ zone_admin | X 110–130, Z 340 | `DOOR_COST_CHB_D2` | 750 | `chb_d2_open` |
| D3 | door (side entrance) | zone_street ↔ zone_admin | X 160, Z 250–260 | `DOOR_COST_CHB_D3` | 1000 | `chb_d3_open` |
| D4 | door (fence gate) | zone_street ↔ zone_pond | X 260, Z 225–235 | `DOOR_COST_CHB_D4` | 1000 | `chb_d4_open` |
| D5 | door (service door) | zone_admin ↔ zone_turbine | X 100–120, Z 180 | `DOOR_COST_CHB_D5` | 1250 | `chb_d5_open` |
| D6 | debris (collapsed pipe rack) | zone_pond ↔ zone_turbine | X 260, Z 135–145 | `DOOR_COST_CHB_D6` | 1250 | `chb_d6_open` |
| D7 | door (steel door) | zone_turbine ↔ zone_control | X 70–80, Z 100 | `DOOR_COST_CHB_D7` | 1500 | `chb_d7_open` |
| D8 | door (blast door) | zone_control ↔ zone_core | X 120, Z 45–55 | `DOOR_COST_CHB_D8` | 2000 (+ power on?) | `chb_d8_open` |

All openings 10 wide × 12 high, D8 14 wide (it is the climax). Costs are **our placeholders** `[HYPOTHESIS]`, in the same style as D-013; they are not BO3 values. `roblox-architect` owns the final values in `Config`.

### 6.5 Player spawns (tag `PlayerSpawn`)

| SpawnId | ZoneId | Order | Approx. position | Facing |
|---|---|---|---|---|
| PS-1 | zone_checkpoint | 1 | X 220, Z 390 | north |
| PS-2 | zone_checkpoint | 2 | X 232, Z 390 | north |
| PS-3 | zone_checkpoint | 3 | X 244, Z 390 | north |
| PS-4 | zone_checkpoint | 4 | X 232, Z 380 | north |

Nearest zombie spawn: ZS-G3 (about 40 studs, behind boards); nearest riser ZS-G4 (about 95 studs).

### 6.6 Interactable slots (tag `InteractSlot`)

| SlotId | ZoneId | Kind | ItemId (neutral, D-004) | CostKey | Approx. position |
|---|---|---|---|---|---|
| WB-G1 | zone_checkpoint | wallbuy | TBD tier 1 (weapon roster not designed) | `WALLBUY_COST_CHB_G1` | guard hut south wall |
| WB-S1 | zone_street | wallbuy | TBD tier 1 | `WALLBUY_COST_CHB_S1` | bus shelter |
| WB-A1 | zone_admin | wallbuy | TBD tier 2 | `WALLBUY_COST_CHB_A1` | reception wall |
| WB-P1 | zone_pond | wallbuy | TBD tier 2 | `WALLBUY_COST_CHB_P1` | pump house south wall |
| WB-T1 | zone_turbine | wallbuy | TBD tier 3 | `WALLBUY_COST_CHB_T1` | west end wall |
| WB-K1 | zone_control | wallbuy | TBD tier 3 | `WALLBUY_COST_CHB_K1` | beside D7 |
| PK-1 | zone_checkpoint | perk* | `perk_revive` (Second Wind) | perk cost key (architect) | by the guard hut |
| PK-2 | zone_street | perk* | `perk_reload` (Quickhands) | " | shop doorway |
| PK-3 | zone_admin | perk* | `perk_firerate` (Twin Fang) | " | records corridor |
| PK-4 | zone_turbine | perk* | `perk_health` (Iron Vial) | " | south lane, mid-hall |
| PK-5 | zone_pond | perk* | reserved (future perk) | " | north bank |
| BOX-1 | zone_street | box* | Reliquary (first location) | box cost key | west sidewalk |
| BOX-2 | zone_admin | box* | Reliquary | " | north office |
| BOX-3 | zone_pond | box* | Reliquary | " | east bank |
| BOX-4 | zone_turbine | box* | Reliquary | " | under the crane |
| PWR-1 | zone_control | power* | — | — | north wall lever |
| FORGE-1 | zone_core | upgrade* | Blood Forge | upgrade cost key | ring, south side |

\* Kinds marked with a star are not in `map-markers.md` yet (only `wallbuy` is). Each slot keeps ≥ 8 studs clear in front and is not on a loop's racing line, so buying does not block a lane.

## 7. Hazards (gameplay rules as tunables)

Hazards are **our own design**, not BO3 facts. All values are `[HYPOTHESIS]` / `[ROBLOX]` proposals for `roblox-architect` to accept or change. Damage is a fraction of the player's max health so it does not depend on a health value that is not chosen yet.

### 7.1 Areas

| HazardId | Kind | ZoneId | Area (approx.) | Why it is there |
|---|---|---|---|---|
| HZ-R1 | radiation | zone_street | 16 × 16 around the crashed truck, X 225–241, Z 190–206 | teaches radiation early, off the main lane |
| HZ-R2 | radiation | zone_pond | south-east bank corner, 24 × 20 | risk shortcut on the big loop; a 16-stud safe lane stays open |
| HZ-R3 | radiation | zone_core | 4-stud strip along the shaft fence | "don't hug the core" |
| HZ-F1 | fire | zone_admin | records room, 20 × 16 (side room) | light source + no-go pocket indoors |
| HZ-F2 | fire | zone_turbine | 30 × 8 strip along the east casing | narrows a lane, east lane keeps ≥ 24 clear |

Placement rules (`[HYPOTHESIS]`): never on the critical path, never covering a door, barricade repair point, player spawn or interactable; never closer than 20 studs to a repair point; always leave a safe lane ≥ 16 studs.

### 7.2 Tunables (proposed Config keys)

| Key | Proposed value | Meaning |
|---|---|---|
| `HAZARD_TICK` | 0.5 s | How often damage applies while inside |
| `HAZARD_ENTRY_GRACE` | 0.5 s | Time inside before the first tick (brushing the edge is free) |
| `RAD_DAMAGE_FRACTION` | 0.04 per tick (8 % max health / s) | Radiation damage |
| `RAD_LINGER` | 1.5 s | Radiation keeps ticking this long after leaving ("contamination") |
| `FIRE_DAMAGE_FRACTION` | 0.08 per tick (16 % max health / s) | Fire damage — faster, no linger |
| `FIRE_LINGER` | 0 s | No burn after leaving |
| `HAZARD_CAN_DOWN` | false | Hazards cannot put a player into last stand; they stop at `HAZARD_MIN_HEALTH_FRACTION` |
| `HAZARD_MIN_HEALTH_FRACTION` | 0.1 | Floor hazards cannot push health below |
| `HAZARD_AFFECTS_ZOMBIES` | false | Zombies walk through hazards unharmed (avoids free-kill farming) |
| `HAZARD_SLOWS_ZOMBIES` | false | Option for later |

Presentation (client only): radiation = cyan-green particles + clicking cue + screen-edge tint while inside; fire = orange particles + heat shimmer. Server decides damage (server-authoritative; position checks like zone occupancy, map-markers.md §2).

## 8. Colour script

| Colour | RGB (approx.) | Used for | Never used for |
|---|---|---|---|
| Cold grey-blue (base) | ambient 30, 38, 52 · moon fill 140, 160, 190 | Everything by default: darkness, concrete, fog | — |
| Radiation cyan-green | 70, 255, 180 | Radiation pockets, leaking casks, warning stripes near them | Interactables, doors |
| Reactor cyan | 0, 220, 255 | Reactor shaft, core glow, power-on screens | Fire |
| Alarm red | 255, 40, 30 | Alarm beacons, power-on event, "danger" moments, D8 frame | Interactables |
| Fire orange | 255, 120, 30 | Fire areas, burning drums | Interactables |
| Interactable warm white | 255, 235, 200 | Small lights over wall-buys, perks, Reliquary, Forge | Hazards |

Rule: **cyan-green and red/orange mean danger.** Things you can buy use warm white so players never mistake a perk light for a hazard `[HYPOTHESIS]`. Perk machine colours are a later art question (they must avoid pure red and toxic green).

The colour gets "hotter" along the critical path: checkpoint and street almost pure grey-blue → admin and pond get first green/orange accents → turbine hall has fire and cyan leaks → control room red alarms → core is drenched in cyan with red alarm sweeps.

## 9. Lighting plan

### 9.1 Global (`Lighting` service, one per map, file `lighting.project.json` in the greybox)

Roblox `Lighting` is **global**: it cannot differ per zone by itself. Per-zone mood comes from (a) local lights placed in each zone and (b) an optional client script that blends `ColorCorrection` when the local player enters a zone. (b) is code → `luau-developer`, after architect approval. `[ROBLOX]`

| Property | Proposed | Why |
|---|---|---|
| `Technology` | Future | Local lights can cast shadows; needed for indoor mood. Falls back on low-end devices `[ROBLOX]` (check current docs) |
| `ClockTime` | 0.5 (night, moon up) | Dark map, moonlight through skylights |
| `Brightness` | 1 | |
| `Ambient` | 30, 38, 52 | Indoor darkness stays readable |
| `OutdoorAmbient` | 55, 65, 85 | Outdoor zones a bit brighter than indoors |
| `EnvironmentDiffuseScale` / `SpecularScale` | 0.3 / 0.6 | Wet concrete and metal shine under lights |
| `GlobalShadows` | true | |
| `ExposureCompensation` | 0.2 | Tune in playtest |
| **Atmosphere** | Density 0.38, Offset 0.15, Color 110, 125, 145, Decay 55, 65, 85, Glare 0, Haze 2.2 | Grey-blue fog hides the map edge and backdrop seams. With an Atmosphere present, `FogStart`/`FogEnd` are ignored `[ROBLOX]` (check docs) |
| **Bloom** | Intensity 0.7, Size 24, Threshold 1.5 | Only bright Neon (reactor, alarms, radiation) blooms |
| **ColorCorrection** (base) | Saturation −0.25, Contrast 0.12, Brightness 0, TintColor 215, 225, 240 | Washed-out cold look; hazard colours stay strong because they are bright |
| **SunRays** | off | Night |
| **Sky** | in-house: plain dark sky, no skybox textures at first | D-016 |

### 9.2 Per zone

Light budget per zone: lights total / lights with `Shadows = true`. Readability first: zombies must be visible at 40 studs everywhere a player fights.

| Zone | Mood | Key lights | Budget | ColorCorrection blend (client, optional) |
|---|---|---|---|---|
| Checkpoint | Cold, quiet, safe-ish | 2 floodlights on poles (SpotLight, cold white), 1 warm hut lamp | 6 / 2 | base |
| Street | Empty, cold | 3 broken street lamps (one flickers), moon, green PointLight on HZ-R1 | 8 / 2 | base, slightly bluer |
| Admin | Claustrophobic, dark | ceiling SurfaceLights (half dead), orange fire light from HZ-F1, exit-sign glow | 10 / 2 | Contrast +0.05 |
| Pond | Open, misty | moon, 2 pump-house lamps, cyan-green glow on HZ-R2, distant tower beacons (red, no shadows) | 8 / 1 | Saturation −0.3, more haze feel |
| Turbine | Huge, industrial | moon shafts through skylights (SpotLights), orange from HZ-F2, cyan leaks on pipes | 10 / 3 | Contrast +0.08 |
| Control | Tense, red | 3 rotating red alarm beacons (after power), panel SurfaceLights cyan, 1 shadowed key light | 8 / 2 | TintColor warmer after power |
| Core | Climax, glowing | strong cyan PointLight/SurfaceLight from the shaft, red alarm sweeps, warm white on FORGE-1 | 10 / 2 | Saturation +0.1, Bloom feels strongest here |

**Map total: about 60 lights, at most 14 with shadows.** `[HYPOTHESIS]` — measure frame time on the owner's machines (Linux/Vinegar and Windows) and a phone, then adjust.

### 9.3 Flicker and alarms

- Flicker (street lamp, admin ceiling) and rotating alarm beacons are **client-side presentation scripts** (no gameplay effect) → `luau-developer`. Greybox lights are static.
- Alarms turn on when power turns on (and optionally on special rounds). The trigger is a game rule → `roblox-architect`.
- Flicker must not drop a fight area to darkness for more than 0.3 s (readability, and to avoid harsh strobing; keep flicker slow and irregular, never rapid full on/off). `[HYPOTHESIS]`

## 10. Detail plan (kit pieces)

All in-house in Studio per **D-016** (parts, unions/CSG, built-in materials, built-in particles, owner-made meshes count as in-house). No Creator Store. "Hard" = may need the owner (or a future artist) to make a mesh in Blender; until then it uses a part-built stand-in.

| Kit piece | Used in | Build method | Effort |
|---|---|---|---|
| Pipe straight / elbow / T / valve wheel | turbine, core, pond, control | cylinders + parts, reusable models | easy |
| Catwalk section (grate floor, rails) + stair | turbine, core | parts, `DiamondPlate`/`Metal` material, transparency for grate look | easy |
| Control panel (desk, buttons, screen) | control, core | parts + Neon for lit buttons | easy |
| Oil drum / toxic barrel (2 colour variants) | everywhere | cylinder + rim parts | easy |
| Chain-link / concrete fence, gate, barbed wire | checkpoint, pond | parts; chain-link as a transparent texture is a later art step | easy |
| Debris piles (concrete, rebar, planks) | doors D1/D6, everywhere | rotated parts, unions sparingly | easy |
| Sandbags, boom barrier, guard hut | checkpoint | parts | easy |
| Warning signs (radiation, high voltage, "restricted") | everywhere | part + **in-house decal** (needs images → asset registry rows) | medium |
| Street lamp, power pole + wires | street, checkpoint | parts, beams for wires | easy |
| Wrecked car / army truck / bus | street, checkpoint | part-built low-poly | **hard** (looks blocky; a Blender mesh later) |
| Turbine casing | turbine | large cylinders + unions | medium |
| Overhead crane | turbine | parts | medium |
| Reactor shaft + glowing core | core | cylinder, Neon, particles | medium |
| Cooling tower (backdrop) | skyline north/east | stacked tapered cylinder rings now; **hyperboloid mesh later** | **hard** for a good silhouette |
| Office furniture (desk, cabinet, chair) | admin | parts | easy |
| Perk machines, Reliquary chest, Blood Forge, power lever | slots | parts now; distinctive original designs later | medium–hard (branding-critical, must be original) |
| Dead trees, grass tufts | street, pond | parts / terrain | easy |

Sounds (alarms, Geiger clicks, fire, ambience) are not covered by D-016. They must be in-house or Roblox-provided with a licence row in the asset registry before use → owner question (section 15).

No asset rows are added yet because nothing is built. At greybox time, an `assets.md` next to this plan and the project-wide asset registry get a row per piece (origin: made in-house; licence: own work).

## 11. Kiting loops and chokepoints (summary)

| Zone | Main loop | Length | Lane width | Chokepoints |
|---|---|---|---|---|
| Checkpoint | guard hut | ~165 | 18–22 | D1, D2 |
| Street | vehicle median | ~240 | 30–40 | D1, D3, D4 |
| Admin | central core | ~220 | 16 | D2, D3, D5 corridor (20 long) |
| Pond | water | ~480 | 20–40 (16 at HZ-R2) | D4, D6 |
| Turbine | turbine row | ~440 | 20 / 40 | D5, D6, D7 |
| Control | console island | ~150 | 16 | D7, D8 |
| Core | reactor shaft | ~320 | 15–35 | D8 |

Design intent `[HYPOTHESIS]`: loops grow along the path (short early, long late), because late-round sprinting zombies (22.1) are faster than a walking player (16). Dead ends: control room and core are "one door in" rooms — deliberately risky. Loop obstacles are ≥ 6 tall (no mantling over them, D-014 mantle max 4.5) and all low cover is ≤ 1.5 tall so zombies can follow anywhere a player goes.

## 12. Performance budget

| Zone | Parts (target max) | Lights / shadowed |
|---|---|---|
| Checkpoint | 500 | 6 / 2 |
| Street | 900 | 8 / 2 |
| Admin | 900 | 10 / 2 |
| Pond | 700 | 8 / 1 |
| Turbine | 1,000 | 10 / 3 |
| Control | 500 | 8 / 2 |
| Core | 800 | 10 / 2 |
| Backdrop + pockets | 500 | 0 / 0 |
| **Total** | **≈ 5,800** | **≈ 60 / 14** |

`[HYPOTHESIS]` targets, to be measured (frame time, memory, server heartbeat with 24 zombies, D-005). Rules: prefer few large parts; reuse kit models; unions only where they cut part count; `CastShadow = false` on small clutter; particles capped per emitter.

**StreamingEnabled** `[ROBLOX]` (check current Creator docs before setting values):
- Turn it **on** (helps phones). The map is small (diagonal ~550 studs), so a target radius near that keeps most of it loaded on PC while letting low-memory devices drop the far side.
- Door, barricade, interactable and power-switch models should stream as whole units (`ModelStreamingMode` Atomic or Persistent) so a half-loaded door is never seen.
- Markers are read on the **server** (map-markers.md), so streaming does not affect zones or spawns. Client-side effects (hazard visuals, flicker, zone tint) must handle their parts not being loaded yet → note for `luau-developer`.

## 13. Prototype slice (build first)

**Start area + 2 zones: `zone_checkpoint` + `zone_street` + `zone_admin`, doors D1, D2, D3.**

Why this slice:
- It forms the small ring (checkpoint → street → admin → checkpoint), so route choice and two-door zone enabling get tested early.
- It has 12 spawns (windows and risers), 5 barricades, 3 doors, 3 wall-buys, 3 perk slots and 2 Reliquary slots.
- It contains one radiation pocket (HZ-R1) and one fire area (HZ-F1), so hazards can be tested before the bigger zones exist.
- About 2,300 parts and 24 lights — small enough to build and tune fast.

Slice counts: zones 3 · spawns 12 (window 8, riser 4) · barricades 5 · doors 3 (D4 and D5 present as locked, non-buyable walls) · player spawns 4 · interactables 8 (WB-G1, WB-S1, WB-A1, PK-1, PK-2, PK-3, BOX-1, BOX-2) · hazards 2.

Not in the slice: power, Blood Forge, pond, turbine, control, core.

## 14. Questions for `roblox-architect` (rules)

1. **Zones with two entrance doors:** street, admin, pond and turbine can be reached through two different doors, but a `Zone` has one `EnableFlag`. Proposal: allow a list of flags (any one enables), or a shared zone flag set by either door.
2. **Door that needs power:** can a `Door` require a flag (e.g. `power_on`) in addition to Blood? Proposal: optional `RequiresFlag` attribute.
3. **New `InteractSlot` kinds:** `perk`, `box` (Reliquary, with a "first location" attribute), `power`, `upgrade` (Blood Forge). Attributes and cost keys?
4. **Do perks need power?** If yes, PK-1 in the start zone is useless until the control room — fine for the full map, but the prototype slice has no power (needs a debug flag or "power on" default).
5. **Hazard marker:** new tag `Hazard` (Block parts, attributes `HazardId`, `Kind` = radiation/fire, `ZoneId`)? Which service owns hazard damage? Accept or change the tunables in 7.2 (especially `HAZARD_CAN_DOWN`).
6. **Power-on event:** what does it do besides perks/D8 (alarms on, extra spawns, a special round)? Presentation hooks for lighting.
7. **Cost key naming:** `DOOR_COST_CHB_D1` etc. — per-map prefix OK, or a per-map Config table?

**Architect answers (D-027, PROVISIONAL):** see `architecture/map-markers.md` "Revisions — D-027": 1 comma-list EnableFlag · 2 Door `RequiresFlag` · 3 slot kinds perk/box/power/upgrade · 4 perks do not need power yet · 5 `Hazard` tag + HazardService, §7.2 tunables accepted · 6 power sets `power_on` + GameState.PowerOn · 7 per-map cost-key prefix OK.

## 15. Owner answers (2026-12-02, D-017)

1. **File location:** `maps/chernobyl/`; greybox Rojo files live here too.
2. **Display name:** fictional **"Zone-7"** in game; `chernobyl` stays the internal id.
3. **Sounds:** deferred, decide later (not covered by D-016).
4. **Door costs:** placeholder costs in 6.4 accepted for the prototype.
5. **Prototype slice:** checkpoint + street + admin, greybox first.

## 16. QA checks to request after greybox

Spawn-to-player reachability for all 29 spawns · every door opening passable by 24 R6 zombies · loop timing at walk/sprint vs zombie run/sprint · no player-only ledges (2–4.5 studs) · hazard safe lanes ≥ 16 · no stuck spots around median cars, turbine casings and the reactor fence · out-of-bounds over fences and the pond rail · sightline exploits (shooting from spots zombies cannot reach).

## Revisions

- 2026-12-02 — first paper plan (level-designer). PROPOSED, D-017 PENDING.
