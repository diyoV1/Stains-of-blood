# Map markers — convention

> Status: **APPROVED** by owner 2026-12-01 (D-011, D-012, D-013) · Last updated: 2026-12-01 · Agent: roblox-architect
> Scope: how a map tells the server where zones, spawns, barricades, doors, player spawns and interactables are. Applies to every map; first user is `maps/test-arena/plan.md` (APPROVED 2026-12-01).
> Depends on: `architecture/game-systems.md` (D-003), `research/zombies/spawning-and-zones.md`, `research/zombies/barricades.md`.
> Rulings on the test-arena plan's open questions are in section 9.

## 1. Summary of decisions

1. Markers are **Instances tagged with CollectionService** under `Workspace.Map`. One tag per marker type. Tags outside `Workspace.Map` are ignored (warning).
2. All data lives in **attributes on the markers** (text in the Rojo map files). There is **no separate map data file**. Zone adjacency is declared on the **Door** that creates it (plus a reserved `ZoneLink` tag for links without a door).
3. Markers are **read once at server start** by a single reader module, `MapMarkers`, which validates them and hands typed tables to the services. Services never call `CollectionService` themselves. The map is static: no markers are added or removed at runtime.
4. Markers are **visible while editing in Studio** and **hidden by the server at start** (unless the debug switch is on). Invisible markers are never collidable, touchable or queryable, so they can't block bullets or players.
5. Costs are never numbers on markers: a marker carries a `CostKey`, the name of a `Config` entry.

## 2. Common rules for all marker parts

| Property | Authored value (Studio / Rojo) | At runtime (set by `MapMarkers`) |
|---|---|---|
| `Anchored` | true | true |
| `CanCollide` | false | false |
| `CanTouch` | false | false |
| `CanQuery` | false | false — invisible volumes must not catch weapon raycasts or prompts |
| `Transparency` | 0.7, colour per tag (section 4) | 1 (or left at 0.7 when `Config.DEBUG_SHOW_MARKERS` is true) |
| `CastShadow` | false | false |

Exception: markers that are **also real geometry** (the `Door` part, the barricade board parts) keep their own physical properties; `MapMarkers` does not hide them.

Zone occupancy does not use physics queries. `ZoneService` tests each player's `HumanoidRootPart` position against each zone part with `part.CFrame:PointToObjectSpace(pos)` and half the `Size` (pure maths, players × zone parts per second). This is why markers can have `CanQuery = false`. Zone parts must be **Blocks** (rotated is allowed); other shapes are a validation error.

## 3. Tags and attributes

Types: `string`, `bool`, `number` (Roblox attribute types). **R** = required, **O** = optional (default shown). Ids are lowercase `snake_case` or the plan's `XX-n` labels; they must be unique per tag across the map.

### 3.1 `Zone` (Part, Block) — a volume of a zone

| Attribute | Type | R/O | Meaning |
|---|---|---|---|
| `ZoneId` | string | R | Zone this volume belongs to. Several parts may share one `ZoneId` (e.g. room + passage). |
| `IsStartZone` | bool | O (false) | Exactly one zone in the map must be the start zone (also the spawn fallback zone, spawning-and-zones.md, [DECOMP] STRONGLY SUPPORTED). |
| `EnableFlag` | string | O ("") | Zone starts disabled and becomes enabled when this flag is set. Empty = always enabled. |

All parts of one zone must have the same `IsStartZone` and `EnableFlag` (validation error otherwise).

### 3.2 `ZombieSpawn` (Part, small, e.g. 2 × 1 × 2; front face = facing on spawn)

| Attribute | Type | R/O | Meaning |
|---|---|---|---|
| `SpawnId` | string | R | Unique id. |
| `ZoneId` | string | R | Zone that owns the spawn (it is used only while that zone is active). The part may stand outside any zone volume. |
| `Kind` | string | R | `window` / `riser` / `open`. All three feed one active spawn list (spawning-and-zones.md, [DECOMP] STRONGLY SUPPORTED). |
| `BarricadeId` | string | R if `Kind = "window"`, else must be absent | The barricade this spawn's zombies must break through. |

The spawn → barricade link is declared **only here** (the plan's `Links` attribute on `Barricade` is dropped: one source of truth).

### 3.3 `Barricade` (Model; its PrimaryPart is the window frame marker)

| Attribute | Type | R/O | Meaning |
|---|---|---|---|
| `BarricadeId` | string | R | Unique id. |
| `ZoneId` | string | R | Zone on the player side. |

Required children (by name):

| Child | Class | Meaning |
|---|---|---|
| `Board1` … `BoardN` | Part | Board geometry, `CanCollide = false` (boards are visual; blocking is done by `PlayerBlocker` and by the zombie state machine, section 9.1). The map must provide at least `Config.BARRICADE_BOARD_COUNT` boards; extras are hidden. |
| `PlayerBlocker` | Part | Fills the opening; `CanCollide = true`, `CollisionGroup = "PlayerBlocker"`, `Transparency = 1`, never hidden or removed. |
| `RepairPoint` | Attachment (in the frame part) | Player-side point: centre of the repair zone, reach-through victim check point (barricades.md §3.2/3.3) and the zombie's target after climbing in. |
| `AttackSpot1` … `AttackSpotN` | Attachment | Zombie-side spots, in priority order (1 = centre). At least `Config.BARRICADE_ATTACK_SPOTS` must exist; the first that many are used. |

Runtime state attribute written by the server only: `BoardsIntact` (number) on the Model, for client presentation.

### 3.4 `Door` (Part or Model; the geometry that disappears when bought)

| Attribute | Type | R/O | Meaning |
|---|---|---|---|
| `DoorId` | string | R | Unique id. |
| `Kind` | string | O ("door") | `door` / `debris` — presentation only; same logic. |
| `ZoneA`, `ZoneB` | string | R | The two zones this door connects. |
| `Flag` | string | R | Flag set when the door is bought. Enables the adjacency and any zone whose `EnableFlag` equals it. |
| `OneWay` | bool | O (false) | If true, the link is A → B only (BO3 supports one-way links: `add_adjacent_zone(a, b, flag, one_way)`, spawning-and-zones.md, [DECOMP] STRONGLY SUPPORTED). |
| `CostKey` | string | R | Name of a `Config` key. Must exist in `Config` (validation error otherwise). |

The plan's comma-separated `Links` is replaced by `ZoneA`/`ZoneB`: two plain strings are easier to validate and cannot be mis-split. Runtime attribute (server-written): `IsOpen` (bool).

### 3.5 `ZoneLink` (Part, reserved — not used in test-arena)

Same `ZoneA`, `ZoneB`, `OneWay` attributes, plus `Flag` (string, "" = always linked). For zones that touch without a door. Defined now so later maps do not invent a second mechanism.

### 3.6 `PlayerSpawn` (Part, 2 × 1 × 2; front face = facing)

| Attribute | Type | R/O | Meaning |
|---|---|---|---|
| `SpawnId` | string | R | Unique id. |
| `ZoneId` | string | R | Must be the start zone for game-start spawns. |
| `Order` | number | R | 1…N, unique; player slot `i` uses `Order = i`. At least `Config.MAX_PLAYERS` spawns must exist. |

### 3.7 `InteractSlot` (Part; front face = side the player stands on)

| Attribute | Type | R/O | Meaning |
|---|---|---|---|
| `SlotId` | string | R | Unique id. |
| `ZoneId` | string | R | Zone the slot is in. |
| `Kind` | string | R | `wallbuy` for now (perk/box/upgrade/power added when those systems are designed). |
| `ItemId` | string | R for `wallbuy` | Neutral item id (D-004), e.g. `weapon_hitscan_test`. |
| `CostKey` | string | R | Name of a `Config` key. |

The `ProximityPrompt` is **created at runtime** by `InteractionService` and parented to the slot part; it is not authored in the map.

## 4. Studio colours (authoring aid only)

`Zone` blue · `ZombieSpawn` red · `Barricade` frame orange · `PlayerSpawn` green · `InteractSlot` yellow · `ZoneLink` purple. Doors and boards use normal greybox colours.

## 5. Who reads what

```
Workspace.Map ──(CollectionService tags, read once)──> MapMarkers (server)
                                                         │  validates via MarkerSchema (pure)
      ┌──────────────┬───────────────┬──────────────────┼────────────────────┐
  ZoneService   SpawnService   InteractionService   PlayerStateService   barricade owner*
  Zone,Door,    (gets active   Door, InteractSlot,  PlayerSpawn          Barricade
  ZoneLink,     spawn list     Barricade.RepairPoint
  ZombieSpawn   from ZoneService)
```
\* `game-systems.md` (APPROVED) has no barricade service yet; barricades.md proposes `BarricadeService`. Owner decision needed (section 10).

- **`MarkerSchema`** (shared, pure Luau, no Roblox APIs): takes plain tables `{ tag, name, attributes, childNames, className }` and returns either typed records or a list of errors. Unit-testable with Lune. Checks: required attributes and types, allowed `Kind` values, unique ids, every `ZoneId`/`ZoneA`/`ZoneB`/`BarricadeId` refers to something that exists, exactly one start zone, `CostKey` exists in `Config`, enough boards/attack spots/player spawns, consistent zone-level attributes.
- **`MapMarkers`** (server): collects tagged instances under `Workspace.Map`, converts them to plain tables, calls `MarkerSchema`, **errors and stops server start-up** on any validation error (a broken map must fail loudly, not half-work), hides markers (section 2), and exposes read-only getters: `getZones()`, `getZombieSpawns()`, `getBarricades()`, `getDoors()`, `getZoneLinks()`, `getPlayerSpawns()`, `getInteractSlots()`. It holds no game state.
- **`ZoneService`** builds the graph from `Zone` + `Door` + `ZoneLink`, owns the flag set, recomputes the active zone set every 1 s and serves the active `ZombieSpawn` list (spawning-and-zones.md).
- **`SpawnService`** never reads markers directly; it asks `ZoneService` for the active list.
- **`InteractionService`** creates prompts for doors, wall-buys and barricade repair, and calls `ZoneService.setFlag(door.Flag)` after a validated door purchase.
- **`PlayerStateService`** places characters at `PlayerSpawn` markers (section 9.3).

Init order: `MapMarkers` → `ZoneService` → (`SpawnService`, `InteractionService`, `PlayerStateService`, barricade owner).

## 6. BO3 → Roblox translation

1. **How BO3 does it.** Radiant places zone `info_volume`s, spawn structs with `script_noteworthy` tokens (`spawn_location`, `riser_location`, …), `exterior_goal` structs targeting zbarrier entities, and door/debris entities; adjacency is added by script per map with `add_adjacent_zone(a, b, flag, one_way)` (spawning-and-zones.md, barricades.md, [DECOMP] STRONGLY SUPPORTED).
2. **Purpose.** Separate map authoring from game logic, so the same shared scripts run any map.
3. **Roblox differences.** No volume or struct primitives and no per-map level script by default; CollectionService tags and instance attributes are the native way to mark instances with data, and they sync as text through Rojo. Pathfinding has no nav-link cutting.
4. **Proposal.** Tags + attributes as above, one validating reader, adjacency on the door that unlocks it.
5. **Trade-offs.** Data is spread over many instances instead of one table: harder to see the whole graph at a glance (mitigated by the validator and the map's paper plan). Static loading means no streamed or procedurally added map parts (not needed now).

## 7. Rejected alternatives

| Alternative | Why rejected |
|---|---|
| Separate map data file (e.g. `MapData.luau` with zones, adjacency, costs) | Two sources of truth that drift from the geometry; ids typed twice. |
| Adjacency as an `Adjacent` list on `Zone` parts | Duplicated across volumes of one zone, and the flag that enables a link belongs to the door anyway. |
| Each service reading CollectionService itself | Validation would be repeated or skipped; init order bugs. |
| Hiding markers by moving them to `ServerStorage` | Positions/CFrames would need copying; simpler to keep them in place, invisible and non-interactive. |
| Zone occupancy with `GetPartBoundsInBox` / Touched | Needs `CanQuery`/`CanTouch` on invisible volumes (they would then catch raycasts); the point-in-box test is cheaper for ≤ 4 players. |
| Roblox `SpawnLocation` for player spawns | See section 9.3. |

## 8. Performance budget

Load: once, O(number of markers) (~25 in test-arena). Zone update: ≤ 4 players × zone parts per second. No per-frame work. No remotes are introduced by this spec (Remotes: 0); buying and repairing use `ProximityPrompt` events handled in `InteractionService`, whose validation table is specified with that service.

## 9. Rulings on `maps/test-arena/plan.md` §10

### 9.1 Keeping players out of the window while zombies pass — **collision groups** · [ROBLOX] HYPOTHESIS

- Three collision groups, registered by the server at start: `Players` (all character parts), `Zombies` (all zombie parts, set by `NPCService`), `PlayerBlocker`. Set `PlayerBlocker`–`Zombies` **not collidable**; everything else keeps the default (collidable). Groups are registered with `RegisterCollisionGroup` / `CollisionGroupSetCollidable` and assigned via `BasePart.CollisionGroup` ([Collisions](https://create.roblox.com/docs/workspace/collisions); current docs show these on `workspace`, developer to use the non-deprecated form).
- The `PlayerBlocker` part fills the whole opening and is never removed, so players can never leave through the window, boards or no boards. Players and zombies still collide with each other (BO3 zombies body-block; not changed here).
- Pathfinding: the Creator docs on pathfinding do not mention collision groups ([Pathfinding](https://create.roblox.com/docs/characters/pathfinding)), so we **must not rely on** whether the navmesh ignores the blocker. Instead the window is never part of a computed path (section 9.2): the blocker gets a child `PathfindingModifier` with `Label = "Barricade"` and every zombie path is created with `Costs = { Barricade = math.huge }` (docs: a modifier with cost `math.huge` is non-traversable). Result is the same whatever the navmesh does with the blocker.
- Rejected: (a) turning the blocker's `CanCollide` off while a zombie climbs — a player could slip out in that moment; (b) a raised sill players cannot jump but zombies mantle — needs a climb animation and a jump-height tuning we don't have yet (plan keeps sill 0); (c) teleporting players back if they cross — visible rubber-banding and an exploit surface.

### 9.2 Do zombies wait at the boards until all are torn? — **Yes**

- BO3: a window zombie tears while any board is not open/opening and enters only when every board is open/opening and it is at its tear spot; the window blocks navigation until then and repair re-blocks it (barricades.md §3.2, [DECOMP] STRONGLY SUPPORTED). Zombies from `find_flesh`/riser spawns skip windows (same doc, STRONGLY SUPPORTED).
- Roblox ([ROBLOX] HYPOTHESIS): a zombie from a `window` spawn has a scripted sequence, not a pathfinding goal through the window: `Approach` (path to a free `AttackSpot`, waits nearby if none is free) → `Breaching` (tears boards on the barricade's timing) → `Entering` (when `BoardsIntact == 0`: a straight `Humanoid:MoveTo` from the attack spot to `RepairPoint`; it passes the `PlayerBlocker` thanks to its collision group) → normal chase. If boards are repaired before it starts `Entering`, it stays in `Breaching`. `riser` and `open` zombies start in chase. Chase paths never use the window (cost `math.huge`, 9.1), so zombies inside never try to leave through it.
- Tear time per board is UNKNOWN (UQ-021): needs a named tunable with a placeholder, to be set in the AI/barricade spec, not here.

### 9.3 Player spawn method — **marker parts placed by PlayerStateService**

- `Players.CharacterAutoLoads = false`. `PlayerStateService` loads each character itself (`Player:LoadCharacter`, or `LoadCharacterAsync` if current docs prefer it — the docs' sample uses the latter; developer to check) and pivots it to the `PlayerSpawn` with `Order` = the player's slot (1–4, first free), facing the marker's front face. Used at game start and wherever the respawn rule (last-stand.md, later step) brings a player back.
- Why: our rules decide **when** a player exists (Alive / Downed / Spectating). Auto-loading would respawn dead players on Roblox's timer, which fights the game-over and spectate logic. [ROBLOX] HYPOTHESIS.
- Rejected: Roblox `SpawnLocation` — engine-chosen spawn among locations, auto-respawn timing and a spawn force field we don't want; we'd have to fight all three. ([Players](https://create.roblox.com/docs/reference/engine/classes/Players#CharacterAutoLoads).)

### 9.4 Marker tags (plan §7) and adjacency (plan §10 q6)

Confirmed with the changes in section 3: `ZoneA`/`ZoneB` replace door `Links`; `Barricade.Links` dropped (link lives on the spawn); `CanQuery = false` on markers; `PlayerBlocker` child added; `OneWay` and `ZoneLink` added. Adjacency is declared on the `Door` (attributes), not in a separate data file.

### 9.5 Test values for plan §8.1 tunables — **test placeholders, not research values**

To be added to `Config.luau` by `luau-developer` (the architect does not edit Config). Each comment must say `[ROBLOX] HYPOTHESIS — TEST PLACEHOLDER, not a BO3 value`.

| Key | Test value | Basis | Replace when |
|---|---|---|---|
| `DOOR_COST_TEST_D1` | 750 | Test placeholder: affordable after a few early rounds so the door step can be tested in one short session. BO3 door costs are not researched (barricades.md excludes doors) — **UNKNOWN**. | Door/debris research lands, or QA finds it too slow/fast to reach. |
| `WALLBUY_COST_TEST_WB1` | 500 | Test placeholder: cheaper than the door so "buy gun, then door" is the natural order. BO3 weapon costs **UNKNOWN** (weapons research TBD). | Weapon research lands. |
| `BARRICADE_ATTACK_SPOTS` | 3 | Test placeholder matching the 3 attachments in the greybox and the 3 window spawns, so spot claiming and waiting are exercised. BO3 mechanism (one zombie per spot, count from the asset) is [DECOMP] STRONGLY SUPPORTED; the stock count is **UNKNOWN** (UQ-020). | UQ-020 answered. |
| `BARRICADE_BOARD_COUNT` | 6 | Unchanged: [COMMUNITY] HYPOTHESIS, UQ-020 (barricades.md §3.1). | UQ-020 answered. |
| `DEBUG_SHOW_MARKERS` | false | [ROBLOX] developer switch (section 2). | — |

### 9.6 Plan §0 gaps

- C1 (marker convention) is settled by this spec once the owner approves it; the greybox can be built against it now since only attribute names changed.
- Units and NPC size: no change; both stay open (D-002/UQ-006, D-005). No BO3 distance is converted in this spec.

## 10. Decisions needed from the owner

1. Approve this marker convention (tags, attributes, adjacency on doors, single `MapMarkers` reader that stops start-up on a bad map).
2. Approve two modules not in `game-systems.md`: `MapMarkers` + pure `MarkerSchema`, and a barricade owner — either a new `BarricadeService` (as barricades.md proposes) or folding barricades into `InteractionService` + `ZombieAIService`. Architect's recommendation: a separate `BarricadeService` (board state + repair loop in one place).
3. Accept the test placeholder costs (750 door, 500 wall-buy) and 3 attack spots.

## Clarifications (2026-12-01, from the test-arena greybox build)
- **PlayerBlocker** is `CanQuery = false` and `CanTouch = false`: it blocks player movement only; bullets and raycasts pass through so players can shoot through the window. [ROBLOX] design.
- **Boards** stay `CanQuery = true` (default) for now — whether boards stop bullets in BO3 is UNKNOWN; revisit with weapons research (UQ-009). Tunable later by setting the property on board parts, not in code.
- **MarkerSchema ignores any attribute whose name starts with `Rojo_`** (e.g. `Rojo_Target_PrimaryPart` left by Rojo 7.5+ ref linking).
- Unregistered CollisionGroup names on parts at edit time: behaviour UNKNOWN — luau-developer verifies in Studio when registering groups at server start.

## Revisions — D-027 (2026-12-02, answers to the Zone-7 plan §14; PROVISIONAL, owner said "no questions needed")
1. **Zones with two entrance doors:** `EnableFlag` may be a comma list, e.g. `"chb_d1_open,chb_d3_open"`; the zone is enabled when ANY listed flag is set (`ZoneGraph.isEnabled`). Every volume of the zone must carry the identical string.
2. **Door that needs another flag:** optional Door attribute `RequiresFlag` (string, default `""`). `InteractionService` refuses the purchase until `ZoneService.hasFlag(RequiresFlag)`; the prompt shows "(needs power)" for `power_on`.
3. **New `InteractSlot` kinds:** `perk` (ItemId = perk id, CostKey = price), `box` (Reliquary, CostKey; no service yet), `power` (CostKey required by the schema — point it at a 0-valued key), `upgrade` (Blood Forge, CostKey; no service yet). `perk` requires `ItemId` like `wallbuy`.
4. **Perks and power:** perks do NOT need power for now (`PerkConfig.REQUIRE_POWER = false`), so the prototype slice works without the control room. Revisit once BO3 power rules are researched.
5. **Hazards:** new tag `Hazard` (Block Part, attributes `HazardId`, `Kind` = `radiation` | `fire`, `ZoneId`), hidden like other markers. Damage owner: `HazardService`. Plan §7.2 tunables accepted as-is (HAZARD_CAN_DOWN = false).
6. **Power on:** the `power` slot prompt (free, 0.5 s hold) sets zone flag `power_on` and `ReplicatedStorage.GameState.PowerOn = true` (lighting / alarm presentation hooks). Nothing else yet (no extra spawns or special round). A new game turns it off.
7. **Cost keys:** per-map prefix in `Config` (`DOOR_COST_CHB_D1`, `WALLBUY_COST_CHB_G1`, ...) accepted.
