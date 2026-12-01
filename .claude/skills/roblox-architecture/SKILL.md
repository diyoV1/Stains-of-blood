---
name: roblox-architecture
description: Translate a documented BO3 mechanic into a modular, server-authoritative Roblox design with explicit module boundaries, data ownership, performance budget and trade-offs. Use when writing, reviewing or changing any design doc in architecture/.
---

# Roblox Architecture

## Description
The procedure and rules for turning research into a `system-spec.md` the owner can understand and approve, mapping BO3 behaviour onto Roblox without assuming the engines are alike.

## When to activate
- A research doc for the mechanic exists and is "ready for design".
- An implementation reveals a design gap.
- Reviewing proposed changes to `architecture/game-systems.md`, `networking.md` or `roblox-mapping.md`.

## Step-by-step workflow
1. Read the research doc; list values by confidence. UNKNOWN/HYPOTHESIS values become named tunables.
2. Copy `templates/system-spec.md` to `architecture/<system>.md`.
3. Write the 5-point translation: BO3 implementation → gameplay purpose → Roblox differences → proposal → limitations/trade-offs.
4. Assign ownership: server = rules, state, damage, points, spawning, AI decisions; client = input, camera, viewmodel, VFX/SFX, HUD.
5. Define modules (side, responsibility, public API) and dependency order — no cycles; place them in the existing service list in `game-systems.md`.
6. Define remotes with a full validation table (`roblox-networking` skill).
7. Budget performance: NPC count, path recomputes per second, network messages per second.
8. Give ≥1 alternative and why it was rejected.
9. Set `Status: PROPOSED`; add a PENDING row to `project-management/decisions.md`.

## Relevant references
- Project drafts: `architecture/game-systems.md` (service list, prototype order), `architecture/networking.md`, `architecture/roblox-mapping.md` (concept + naming map).
- Rojo layout: `default.project.json` (implementation/server → ServerScriptService, client → StarterPlayer.StarterPlayerScripts, shared → ReplicatedStorage.Shared).
- Roblox Creator docs: https://create.roblox.com/docs (PathfindingService, network ownership, CollectionService, attributes, script contexts). Check current pages before relying on an API detail.
- Rojo: https://rojo.space

## Technical guidelines
- Design Roblox-native services/state machines; do not port GSC threads and `notify` literally.
- Keep pure logic modules (formulas, state transitions) free of Roblox services so they run under Lune tests.
- Map markers (zones, spawns, barricades) are tagged parts with attributes — the Roblox analogue of Radiant KVPs.
- NPCs: server network ownership; central fixed-rate AI tick; throttle `PathfindingService` recomputes; decide Humanoid vs lightweight rig only after the benchmark (D-005).
- Use original names from `roblox-mapping.md` — never Treyarch trademarks.
- Don't hide UNKNOWN values as magic numbers.

## Expected deliverables
- `architecture/<system>.md` with all template sections, status PROPOSED.
- Decision row (PENDING) in `project-management/decisions.md`.
- Caller summary: system · dependencies · remotes · UNKNOWN tunables · owner decisions needed.
