---
name: content-pipeline
description: Track and bring content into Stains of Blood safely — per-map asset lists, the project asset registry, origin and licence checks, original-content rules, text-only Rojo formats, naming, budgets and the greybox-to-art stages. Use when adding, replacing or auditing any model, mesh, texture, sound, decal or lighting asset.
---

# Content Pipeline

## Description
The rules and records that keep every piece of map and game content original, licensed, traceable and within performance budgets, from greybox placeholder to final art.

## When to activate
- Adding, replacing or removing any asset (model, mesh, texture, decal, sound, animation, font).
- Moving a map from one stage to the next (paper → greybox → lit → art).
- Before a release or public test: full content audit.
- Any question about where an asset came from or whether it may be used.

## Step-by-step workflow
1. **Need** — add a row to `maps/<map-id>/assets.md` (or `content/asset-registry.md` for shared assets) with status `NEEDED`: id, type, purpose, map/zone, placeholder used.
2. **Source** — pick one origin: `IN-HOUSE` (made by the owner/project), `ROBLOX` (Roblox-provided built-in material/asset), `THIRD-PARTY` (Creator Store or external, with licence). Third-party needs owner approval before use.
3. **Check** — for third-party: record creator, link, licence, and inspect models for scripts (remove or reject any unexpected script). Reject anything resembling BO3/Treyarch content or other copyrighted IP.
4. **Register** — update the row: origin, licence, Roblox asset id (if uploaded), file path (if in repo), status `APPROVED-FOR-USE` (owner) or `REJECTED` with reason.
5. **Integrate** — reference the asset from the map's Rojo files; binary sources stay outside git (see Technical guidelines).
6. **Budget** — update the map's counts (parts, unique meshes, texture count, sound count) in `plan.md`.
7. **Audit** — on stage change or before release, check every asset used in the map has an approved row, and every row is still used.

## Relevant references
- Rules: `CLAUDE.md` rules 5 and 6 (no proprietary content, original naming); risk R4 in `project-management/roadmap.md`.
- Naming map: `architecture/roblox-mapping.md`.
- Git guards: `.gitignore` (binary Roblox files and BO3 file types ignored), `.githooks/pre-commit` (blocks game files, secrets, files > 5 MB).
- Roblox Creator docs: asset upload/moderation, Creator Store, Mesh/Texture/Sound import — check current pages before relying on a detail.
- Level layout and markers: skill `level-design`.

## Technical guidelines
- **No proprietary content:** never import, trace, re-create from or upload BO3/Activision/Treyarch models, textures, sounds, animations or map geometry — extracted or otherwise. Same for any other game's IP.
- **Originality of style:** our own theme and look; avoid distinctive Treyarch visual signatures (branded machines, logos, iconic map landmarks).
- **Text-first repo:** maps and content placement live as Rojo `.project.json` / `.model.json`. `.rbxl/.rbxlx/.rbxm/.rbxmx` are gitignored (except `implementation/**/assets/*.rbxm`); uploaded assets are referenced by `rbxassetid://` ids recorded in the registry.
- **Large source files** (Blender, audio masters) do not go in git; record where the owner keeps them.
- **Naming:** `<map-id>_<kind>_<name>` for map assets (e.g. `arena01_prop_crate`), `shared_<kind>_<name>` for shared ones; display names come from the naming table, never from Treyarch.
- **Stages:** `paper` (plan only) → `greybox` (parts, neutral colours) → `lit` (lighting pass) → `art` (final meshes/materials). A map may not skip greybox; art never starts before owner approval of the greybox.
- **Budgets:** set per-map targets for parts, unique meshes, textures and sounds in `plan.md`; final numbers come from playtests and benchmark D-005 (UNKNOWN until then).
- **Third-party models with scripts** are a security risk: strip or reject; never run unknown scripts.

## Expected deliverables
- `maps/<map-id>/assets.md` per map and `content/asset-registry.md` for shared assets: id · type · purpose · origin · licence · asset id/path · status · notes.
- Updated budget counts in the map plan.
- Audit note in `project-management/progress.md` at each stage change.
