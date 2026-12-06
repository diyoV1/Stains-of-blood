# BO3 → Roblox mapping

> Status: **PROPOSED**

## Concepts
| BO3 concept | BO3 mechanism | Roblox equivalent (proposed) | Notes |
|---|---|---|---|
| Level script thread (`round_think`) | GSC threads, `notify`/`waittill` | Service with explicit state machine; signals/BindableEvents or a Signal module | Avoid literal porting of threads |
| `level.zombie_vars[...]` | Global tunables | `Config` ModuleScript | Each value cites research + confidence |
| Zones (`info_volume` + flags) | Map volumes, adjacency, flags | Tagged parts (`Zone`) + attributes; graph in ZoneService | Spatial queries for occupancy |
| Spawn structs (`script_noteworthy` tokens) | Radiant KVPs | Tagged parts (`ZombieSpawn`, attributes `ZoneId`, `Kind`) | Full convention: `map-markers.md` |
| Actor + behaviour tree + ASM | Engine AI | Server AI tick + state machines + Animator | No behaviour-tree engine in Roblox |
| Navmesh, `setgoal` | Engine | `PathfindingService` waypoints + steering | Throttle path recompute |
| Notetracks (`zombie_melee`) | Animation events | `AnimationTrack:GetMarkerReachedSignal` | |
| `self.score` | Server var | Player attribute `Points` (server-written) | |
| Hint strings / use triggers | Engine triggers | `ProximityPrompt` + server validation | |
| Dvars | Engine config | `Config` + optional server attributes for live tuning | |

## Original naming (no Treyarch trademarks in the game)
Rule approved (D-004): code uses neutral IDs (e.g. `perk_health`, `powerup_max_ammo`); display names live in one table. Remaining names are placeholders, to be chosen by Phase 5.

| BO3 thing | Our name (placeholder unless marked DECIDED) |
|---|---|
| Pack-a-Punch | "Blood Forge" |
| Mystery Box | "Reliquary" |
| Juggernog / Quick Revive / Speed Cola / Double Tap | "Iron Vial" / "Second Wind" / "Quickhands" / "Twin Fang" |
| Max Ammo / Insta-Kill / Double Points / Nuke / Carpenter | "Resupply" / "Deathtouch" / "Bounty" / "Purge" / "Rebuild" |
| Points | **"Blood" — DECIDED (D-004)** |
| Wonder weapon (generic) | "Arc Caster" (D-045, our own weapon; ids `arc_caster`) |
| Easter-egg / side quest (generic) | "The Conduit", parts "Storm Cell" (D-046, our own quest) |
| Special zombie types (our own, D-044) | "Sprinter" / "Bloater" / "Ironhide" |
| Kill-streak labels (our own, D-047) | "Bloodlust" / "Carnage" / "Massacre" / "Unstoppable" / "Deadeye" / "Close Call" / "Butchered" |
| Dog round / hellhounds | "Hound Night" / "Cinder Hound" (D-071) |
| Cymbal Monkey (lure grenade) | "Wailing Doll" (D-072, our own look: burlap doll with a brass bell) |
| Fire Sale / Death Machine / Bonus Points | "Open Reliquary" / "Grinder" / "Blood Tithe" (D-070) |
| Electric Cherry / Widow's Wine / Der Wunderfizz | "Static Coil" / "Black Silk" / "Bone Dice" (D-087; ids `perk_shock`, `perk_silk`, `perk_random`) |
| (no BO3 Zombies equivalent) free-for-all PvP | "Deathmatch" mode on map "The Pit" (D-090; map id `ThePit`) |
| Claymore (placeable mine) | "Grave Charge" (D-091; slot Kind `minebuy`, cost key `MINE_COST`) |
| Final boss + boss arena | "THE BLOOD ABBOT" in "the Blood Pit"; the "Blood Heart"; the soul "harvest" and "rite" (D-092, original fiction) |
| Mid-round elite / mini-boss | "The Foreman" on rounds 10 and 17 (D-093) |
| Ranged special zombie | "Spitter" (acid glob + puddle, D-095; our design, not a BO3 enemy) |
| Map wonder weapon + its quest | Hollowmere "The Ossuary" → Bone Lance; Zone-7 "The Reactor" → Isotope Launcher; default "The Conduit" → Arc Caster (D-096) |

## Units
BO3 distances (64-unit melee, 24-unit failsafe, 30-unit goal radius) convert via `Config.UNITS_TO_STUDS` = Roblox reference character height ÷ BO3 player height (D-002). Factor is HYPOTHESIS until BO3 player height is sourced and the reference rig is chosen. Per-value overrides allowed after playtests, each recorded with its reason.
