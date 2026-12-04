---
name: asset-uploader
description: Take an audio or 3D asset from source to game end to end — find a licensed candidate (Creator Store via the Roblox Studio MCP, or CC0/CC-BY files online), download it outside the repo, upload it with the Roblox Open Cloud Assets API using the ROBLOX_API_KEY environment variable, poll the operation and moderation, write the asset id into the matching config, record it in the asset register, test it in Studio via MCP and log the result. Use whenever a sound or model needs a real Roblox asset id.
---

# Asset Uploader

## Description
The hands-on pipeline that turns a needed sound or model into a working `rbxassetid://` in the game: source → download →
upload (Open Cloud) → moderation → config → register → Studio test → handoff log. The rules for *what* may be used
(origin, licence, originality, budgets) live in the `content-pipeline` skill; this skill is *how* to get it in.

## When to activate
- A `SoundConfig` slot, weapon, character or prop config still has an empty or placeholder id.
- A row in `content/asset-register.md` is `DOWNLOADED` but has no asset id yet.
- The owner asks to find, upload or replace a sound or model.
- An earlier upload is still `MODERATION PENDING` and needs a re-check.

## Step-by-step workflow
1. **Plan the batch (quota first).** Audio uploads through Open Cloud are capped at **10 per month (not ID-verified) and
   100 per month (ID-verified)** [ROBLOX] (Open Cloud "Assets" usage guide, read 2026-12-03). Note: the Creator Hub
   "Audio assets" page cited in the register gives 100 / 2,000 for Studio imports. Use the stricter Open Cloud number for
   this pipeline. Before uploading, list the candidate keys, rank them (gameplay-critical first: weapon fire, zombie
   attack/hit, round start/end stings, then reloads, ambience, UI) and pick at most the remaining quota. Count this month's
   uploads in the handoff file (step 9). Reuse one asset for several keys where it sounds acceptable. Models have no
   monthly cap in that guide, but each call is ≤ 20 MB.
2. **Find candidates.** **Weapon models: Sketchfab only** (owner rule 2026-12-04: other sites' and Creator Store guns are
   not good enough). Sketchfab downloads need the owner's login, so the owner downloads the file into
   `import\weapons\<weapon_id>\` and gives the page link; we then check it and import it. For sounds and other models, use one of two sources:
   - **Creator Store** via the Roblox Studio MCP tools (load them with ToolSearch, e.g. `+roblox` or `+studio`; names vary
     by plugin version). Search, then inspect the result: creator, whether it is Roblox-made or a user upload, and any
     scripts inside a model (strip or reject them). A Creator Store asset already has an id, so **skip steps 3–5** and go
     to step 6.
   - **Free licensed files online**: CC0 preferred, CC-BY allowed with a credit line. Read the licence **on the asset's own
     page**, and check the archive's own licence file as well. Reject CC-BY-NC, CC-BY-SA/GPL, "personal use only",
     unclear licences, ripped game assets (anything from a commercial game, file names like `Mon_*`, `T_*`), and anything
     with real gun brand names or logos (rename files that use real firearm model names; remove logo textures).
3. **Download** into `C:\Users\Sonia\Desktop\Stains-of-blood-assets\` (outside the repo, never committed): `sounds/<source>_<author>_<pack>/`,
   `models/weapons/…`, `models/characters/…`, and the original archive in `_dl/`. Each download goes into its own new,
   empty folder; treat its contents as untrusted (no running scripts from it; open `.blend` files with auto-run off).
   Write `licences/<folder-name>.txt` with URL, author, licence, credit text and the date checked.
4. **Prepare the file.** Audio: trim, mono for 3D sounds, ≤ 48 kHz, `.ogg`/`.wav`/`.mp3`/`.flac`, ≤ 7 min, ≤ 20 MB, named
   after its key (`rifle_fire_close.ogg`). Models: `.fbx`/`.gltf`/`.glb`, ≤ 20 MB, ≤ 20,000 triangles per mesh, transforms
   applied, named after its key (see "How to import into Roblox" in `content/asset-register.md`). The Roblox display name is
   our key, never a brand, gun-model or Treyarch name.
5. **Upload with Open Cloud** (see Technical guidelines for the exact calls). Check that `ROBLOX_API_KEY` is set without
   printing it; if it is missing, stop and ask the owner to set it. Create the asset, keep the returned operation id, and
   poll `GET /assets/v1/operations/{id}` until `done` is `true`. Then read `response.assetId`. If the operation carries an
   `error`, record the code and message and stop for that file.
6. **Check moderation.** `GET /assets/v1/assets/{assetId}` → `moderationResult.moderationState`:
   - `Approved` → continue.
   - `Reviewing` (or `Unspecified`) → status `MODERATION PENDING`. Write the id into the register, but **leave the config
     empty** until a later re-check returns `Approved`. Re-check in a later session, not in a tight loop.
   - `Rejected` → status `REJECTED (moderation)`. Do not re-upload the same file, because that wastes quota and repeated
     rejections can put the account at risk. Note the file and pick another candidate.
7. **Write the id into the config.** `rbxassetid://<id>` under the key that matches the register's "Key" column:
   - sounds → `implementation/shared/SoundConfig.luau` (slot names = upper-case form of the key's last part, inside the
     weapon's sound set);
   - weapon models → `implementation/shared/WeaponModels.luau` / `WeaponConfig.luau` and `content/weapon-import.md`;
   - characters → `implementation/shared/CharacterConfig.luau` and `content/character-import.md`;
   - zombie/boss/FX → the matching `*Config.luau`.
   Inspect the file before editing; change only the id line. Run StyLua/Selene and the Lune tests if the file is tested.
8. **Register it.** Update the asset's row in `content/asset-register.md` (or add one): key, file, source URL, author,
   licence, credit text, **asset id**, status (`UPLOADED` / `MODERATION PENDING` / `REJECTED` / `IN GAME`), notes. CC-BY
   assets also get a line in the register's **Credits** section.
9. **Test in Studio via MCP.** With the place open: for a sound, create a `Sound` with the id under `SoundService` (or the
   right part) and play it; for a model, insert it (`InsertService:LoadAsset(id)` or the MCP insert tool) into Workspace, and
   check its size, orientation, triangle count and that it has no scripts. Read the Output window through the MCP for load
   errors (`Failed to load sound`, `asset is not approved`, permission errors). If the place is group-owned, the asset may
   need a permission grant to that experience. Then remove the test instances. If no Studio MCP is connected, write the
   check as an owner step instead and mark the result `NOT TESTED`.
10. **Log it.** Append a row per asset to `project-management/asset-handoff.md`: date, key, asset id, type, moderation
    state, Studio result (`OK` / `FAILED: <output line>` / `NOT TESTED`), config file changed, quota used this month.
11. **Commit** the config, register and handoff changes in one small commit (never the asset files, never the key).

## Relevant references
- Rules on origin, licence and originality: skill `content-pipeline`; `CLAUDE.md` rules 5–6; `architecture/roblox-mapping.md`
  for names.
- Register, credits and manual (Studio) import steps: `content/asset-register.md`; `content/weapon-import.md`;
  `content/character-import.md`.
- Handoff log: `project-management/asset-handoff.md`.
- Open Cloud Assets usage guide: https://create.roblox.com/docs/cloud/guides/usage-assets (formats, limits, polling).
- Open Cloud Assets reference: https://create.roblox.com/docs/cloud/reference/features/assets (scopes, rate limits,
  `ModerationState`: `Unspecified`, `Reviewing`, `Rejected`, `Approved`). Both read 2026-12-03 [ROBLOX] VERIFIED (docs);
  re-check before relying on a limit, as Roblox changes them.

## Technical guidelines
- **API key handling (hard rule):** read the key **only** from the `ROBLOX_API_KEY` environment variable. Never print,
  echo, log, `set -x`, paste into a command line literal, or write it to any file (scripts, `.env`, notes, commit messages,
  handoff). Test presence with `[ -n "${ROBLOX_API_KEY:-}" ] && echo set || echo missing`. Pass it to curl **through stdin**
  so it is not in the process list either. If the key is ever shown by mistake, tell the owner to revoke it at
  create.roblox.com/credentials.
- **Key permissions:** the API key needs the Assets API with Read and Write, and the IP allow-list must include the machine.
  Scopes: create and get-operation use `asset:write`; get-asset uses `asset:read`.
- **Creator:** set `ROBLOX_CREATOR_USER_ID` (or `ROBLOX_CREATOR_GROUP_ID` for a group-owned game) in the environment too,
  and ask the owner if it is unset. Do not hard-code it.
- **Create (one file per call):**
  ```bash
  printf 'header = "x-api-key: %s"\n' "$ROBLOX_API_KEY" | curl -sS -K - \
    -X POST https://apis.roblox.com/assets/v1/assets \
    --form-string "request={\"assetType\":\"Audio\",\"displayName\":\"rifle_fire_close\",\"description\":\"Stains of Blood SFX\",\"creationContext\":{\"creator\":{\"userId\":\"$ROBLOX_CREATOR_USER_ID\"}}}" \
    -F "fileContent=@C:/Users/Sonia/Desktop/Stains-of-blood-assets/sounds/upload/rifle_fire_close.ogg;type=audio/ogg"
  ```
  `assetType`: `Audio` or `Model`. Content types: `audio/mpeg`, `audio/ogg`, `audio/wav`, `audio/flac`; `model/fbx`,
  `model/gltf+json`, `model/gltf-binary`. The response contains `path: "operations/<operationId>"`.
- **Poll:** `GET https://apis.roblox.com/assets/v1/operations/<operationId>` with the same stdin header. Wait between polls
  (start at 2 s, double up to 30 s, give up after ~5 min and record `OPERATION TIMEOUT`). Done → `response.assetId`.
  Error → `error.code` + `error.message`.
- **Moderation:** `GET https://apis.roblox.com/assets/v1/assets/<assetId>` → `moderationResult.moderationState`.
- **Rate limits** (per API key owner): create 120/min, get-operation 300/min, get-asset 600/min. Our batches are far below
  that; the monthly audio quota is the real limit.
- **Updating audio is not supported** by the API: a fixed sound is a new upload and costs quota. Get the trim right first.
- **JSON output:** parse responses with `jq` or `python -I`. Show the user only operation ids, asset ids, states and errors;
  responses never contain the key, but never dump request headers (`-v`) either.
- **Uploaded assets are private by default** [ROBLOX]; group-owned experiences may need a permission grant.
- **Imported models from any source:** remove every script; reject if scripts are obfuscated or call `require(<id>)`.
- Confidence: API details are [ROBLOX] VERIFIED from the docs above; how fast moderation clears is UNKNOWN; record what we
  observe in the handoff log.

## Expected deliverables
- Asset files and a licence note in `C:\Users\Sonia\Desktop\Stains-of-blood-assets\` (outside git).
- `rbxassetid://` ids in the right config file (only for `Approved` assets).
- Updated rows (and credits for CC-BY) in `content/asset-register.md`.
- One row per asset in `project-management/asset-handoff.md` with moderation state, Studio test result and quota count.
- A small commit with the config, register and handoff changes, and no secrets or asset files.
