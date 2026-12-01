---
name: level-design
description: Plan and greybox original Stains of Blood maps — map-design research, paper plans with a zone graph, Rojo greybox files, tagged markers for zones, spawns, barricades and interactables, lighting, and playtest iteration. Use when planning, building or changing any map.
---

# Level Design

## Description
How we go from a map idea to a playable, testable greybox: research design principles, plan on paper, build blockout geometry as Rojo text files, place gameplay markers the services can read, light it, then iterate from playtests. All maps are original.

## When to activate
- Starting a new map or the Phase 4 prototype arena.
- Placing or moving zones, spawns, barricades, doors, player spawns or interactable slots.
- Setting up or changing a map's lighting.
- After a playtest or QA route report that requires layout changes.

## Step-by-step workflow
1. **Research** — write or update `research/level-design/<topic>.md` (research-doc template): general principles (zone gating, loops, chokepoints, spawn pressure, readability). Cite sources with origin tags; never base a plan on one specific Treyarch map.
2. **Concept** — create `maps/<map-id>/plan.md` with: theme (original), target players (1–4), target session length, rough size in studs, status PROPOSED.
3. **Zone graph** — list zones, adjacency, what opens each (door/debris/power), and which zone each spawn and barricade belongs to. Draw as a Mermaid graph in the plan.
4. **Flow pass** — mark the critical path, at least one training loop per opened area, chokepoints, dead ends (deliberate or not), and player spawn points.
5. **Paper placement** — tables for: zombie spawns (zone, kind: barricade/riser/other), barricades (zone, linked spawn(s)), doors (zones joined, cost tunable), interactable slots (wall-buy, perk, box, power — original names from `architecture/roblox-mapping.md`).
6. **Owner review** of the paper plan before greyboxing.
7. **Greybox** — build `maps/<map-id>/` as Rojo files (see Technical guidelines). Plain parts, neutral colours, no final art.
8. **Markers** — tag and attribute marker parts using the convention agreed with `roblox-architect` (below); every marker in the plan tables exists in the files and vice versa.
9. **Lighting** — `maps/<map-id>/lighting.model.json` (or a project node) with Lighting/Atmosphere properties and light sources; state intent (readability first, mood second).
10. **Validate** — `rojo build maps/<map-id>/<map-id>.project.json -o <scratch>.rbxl` must succeed (do not commit the output). Hand route/spawn checks to `qa-engineer`.
11. **Iterate** — record playtest findings and changes in `plan.md` under a "Revisions" section.

## Relevant references
- Mechanics feeding placement: `research/zombies/spawning-and-zones.md`, `research/zombies/barricades.md`, `research/ai/zombie-ai.md`, skill `zombies-mechanics`.
- Concept map + naming: `architecture/roblox-mapping.md` (zones and spawns as tagged parts; original display names).
- Services that read markers: `architecture/game-systems.md` (ZoneService, SpawnService, InteractionService).
- Unit conversion: D-002, `Config.UNITS_TO_STUDS` (factor HYPOTHESIS until UQ-006 closes).
- Rojo file formats: https://rojo.space/docs (project files, `.model.json`); Roblox Creator docs: CollectionService, attributes, Lighting, Atmosphere, StreamingEnabled — check current pages before relying on a detail.
- Assets: skill `content-pipeline`.

## Technical guidelines
- **Originality:** original layouts, themes, landmarks and names. No tracing, measuring or "faithful remakes" of any Treyarch map. Generic patterns (a spawn room, a loop around a central obstacle) are fine.
- **Files:** each map is self-contained under `maps/<map-id>/` with its own `<map-id>.project.json` that places the map under `Workspace.Map`; `default.project.json` is not changed without owner approval. Binary `.rbxl/.rbxm/.rbxmx` are gitignored — use text formats only.
- **Marker convention (PROPOSED, confirm with roblox-architect):** CollectionService tags `Zone`, `ZombieSpawn`, `Barricade`, `Door`, `PlayerSpawn`, `InteractSlot`; attributes such as `ZoneId` (string), `Kind` (string), `Links` (comma-separated ids), `CostKey` (Config key, not a number). Markers are anchored, non-colliding, transparent in play unless they are real geometry.
- **Zones** are volumes (one or more parts with the same `ZoneId`); adjacency is declared in the plan and in data, never inferred from geometry alone.
- **Distances** from BO3 research go through `Config.UNITS_TO_STUDS`; state the converted value and its confidence in the plan.
- **Pathfinding:** keep corridors and window approaches wide enough for the agent size chosen in D-005 (UNKNOWN until the benchmark); avoid geometry that traps NPCs; QA checks every spawn reaches every opened zone.
- **Performance:** count parts per map in the plan; prefer fewer, larger parts and meshes; consider StreamingEnabled implications for multiplayer.
- **Lighting:** gameplay readability first — zombies and interactables must be visible at combat range; record the Lighting technology and key properties.

## Expected deliverables
- `research/level-design/*.md` (when new principles are used).
- `maps/<map-id>/plan.md` — concept, zone graph, placement tables, tunables, revisions; status PROPOSED until owner approval.
- `maps/<map-id>/<map-id>.project.json` + `.model.json` greybox and lighting files that build with Rojo.
- Marker list matching the plan; route/spawn check request to `qa-engineer`; rules questions to `roblox-architect`.
