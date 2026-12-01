# BO3 → Roblox mapping

> Status: **PROPOSED**

## Concepts
| BO3 concept | BO3 mechanism | Roblox equivalent (proposed) | Notes |
|---|---|---|---|
| Level script thread (`round_think`) | GSC threads, `notify`/`waittill` | Service with explicit state machine; signals/BindableEvents or a Signal module | Avoid literal porting of threads |
| `level.zombie_vars[...]` | Global tunables | `Config` ModuleScript | Each value cites research + confidence |
| Zones (`info_volume` + flags) | Map volumes, adjacency, flags | Tagged parts (`Zone`) + attributes; graph in ZoneService | Spatial queries for occupancy |
| Spawn structs (`script_noteworthy` tokens) | Radiant KVPs | Tagged parts (`ZombieSpawn`, attribute `Zone`, `Kind`) | |
| Actor + behaviour tree + ASM | Engine AI | Server AI tick + state machines + Animator | No behaviour-tree engine in Roblox |
| Navmesh, `setgoal` | Engine | `PathfindingService` waypoints + steering | Throttle path recompute |
| Notetracks (`zombie_melee`) | Animation events | `AnimationTrack:GetMarkerReachedSignal` | |
| `self.score` | Server var | Player attribute `Points` (server-written) | |
| Hint strings / use triggers | Engine triggers | `ProximityPrompt` + server validation | |
| Dvars | Engine config | `Config` + optional server attributes for live tuning | |

## Original naming (no Treyarch trademarks in the game)
| BO3 thing | Our name (placeholder — owner to choose) |
|---|---|
| Pack-a-Punch | "Blood Forge" |
| Mystery Box | "Reliquary" |
| Juggernog / Quick Revive / Speed Cola / Double Tap | "Iron Vial" / "Second Wind" / "Quickhands" / "Twin Fang" |
| Max Ammo / Insta-Kill / Double Points / Nuke / Carpenter | "Resupply" / "Deathtouch" / "Bounty" / "Purge" / "Rebuild" |
| Points | "Blood" (fits the game name) |

## Units
BO3 distances (64-unit melee, 24-unit failsafe, 30-unit goal radius) need a conversion factor. UQ-006 — decide once with the owner and record in decisions.md.
