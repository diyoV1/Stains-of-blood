# Importing the weapon and zombie models (D-039)

Your asset drop is sorted into `C:\Users\Sonia\Desktop\Stains-of-blood-assets\import\` (outside the repo, so nothing gets committed). Each
folder has the model file, its textures and a `LICENCE.txt` with the credit line. The game works without any import:
every weapon has a simple built-in stand-in model until you add the real one.

**Weapon source rule (owner, 2026-12-04): Sketchfab only.**

**Status 2026-12-04: all ten guns below are in the game automatically.** Claude downloads them with the Sketchfab API
(`SKETCHFAB_API_TOKEN`), uploads them with Open Cloud (`ROBLOX_API_KEY`) and lists the asset ids in
`implementation/shared/WeaponModels.luau` → `IMPORT_ASSET_IDS`. At server start `server/WeaponAssetLoader.luau` loads
them into `ReplicatedStorage.SoBWeapons`, so **no manual import or .rbxm is needed** and Rojo rebuilds keep them.
Fit fixes per gun live in the same file: `IMPORT_FIT` (length, flip, roll, grip), `IMPORT_DROP` (parts removed),
`IMPORT_TINT` (colour for untextured files). Sources, ids and credits: `content/asset-register.md` section 6d.
To swap a gun: tell Claude the Sketchfab link. A model you put in `ReplicatedStorage.SoBWeapons` by hand still wins
over the uploaded one. The manual steps below stay as a fallback.

Studio facts below are `[ROBLOX]` from the Creator Hub 3D Importer docs. Check the current docs if a menu name
differs: UNVERIFIED on your Studio build.

## What goes where

| Folder in `import\weapons\` | Game weapon | Rarity / price | What it is |
|---|---|---|---|
| `wasp_mp` | Wasp MP | Common, 500 | machine pistol (secondary slot) |
| `harrow_smg` | Harrow SMG | Uncommon, 1000 | SMG |
| `ridgeback_ar` | Ridgeback AR | Uncommon, 1000 | battle rifle |
| `gravel_12` | Gravel 12 | Uncommon, 1000 | pump shotgun |
| `bastion_ar` | Bastion AR | Rare, 1500 | assault rifle |
| `hushline_pdw` | Hushline PDW | Rare, 1500 | suppressed carbine, no tracers |
| `nightcleaver` | Nightcleaver | Rare, 1500 | katana: melee, never reloads, cuts up to 3 zombies |
| `quartet_sg` | Quartet | Epic, 2500 | four-barrel shotgun |
| `sunder_rl` | Sunder RL | Epic, 2500 | rocket launcher: rocket flies, then explodes |
| `lumen_lance` | Lumen Lance | Legendary, box only | laser rifle, green beam pierces 5 zombies |
| `import\characters\zombie_walker` | zombie look | — | animated zombie (walk cycle) |

Warden DMR, Bulwark LMG, Thresher RX and Cinder P9 have no model in the drop and keep their built-in shapes.

## Steps for each gun

1. Studio → **Avatar** tab (or Home) → **Import 3D**. Pick the `.fbx` / `.glb` / `.obj` from the gun's folder.
2. In the importer, untick anything you don't want. For `gravel_12`, delete the `v_*` parts (first-person copies) and
   keep the `w_*` parts. For `hushline_pdw`, delete the part named `... mag empty ...`. Then press **Import**.
3. If the textures didn't come in, open each MeshPart → `TextureID` → upload the `.png` from the same folder.
4. Rename the imported Model to the **folder name exactly** (for example `sunder_rl`).
5. Put it in **ReplicatedStorage → Folder `SoBWeapons`** (create the folder once).
6. Press Play: wall guns, the viewmodel and the gun in other players' hands now use your model. The code scales it to
   the right length, points the longest side forward as the barrel and adds the grip / muzzle points automatically.
7. If a gun is backwards or on its side, open `implementation/shared/WeaponModels.luau` → `IMPORT_FIT` and set
   `flip = true` (backwards) or `roll = 90` / `180` (on its side). `length` is the gun length in studs.
8. For full control, add your own `Handle` part with attachments `Muzzle`, `AimPoint`, `GripR`, `GripL` and
   `Ejection`. The code then uses your setup as-is.

## Keeping the imports when you rebuild with Rojo

`rojo build` makes a fresh place file, so models you only imported in Studio are lost on the next build. After
importing, right-click `ReplicatedStorage.SoBWeapons` → **Save to File** → `content/roblox/SoBWeapons.rbxm` in the
repo, then tell me. I'll add it to the Rojo project so every build includes it. The `.rbxm` only stores Roblox asset
ids, so it's small.

## Zombie model

`import\characters\zombie_walker\zombie_walker.fbx` is rigged with Mixamo bones, one walk animation, and the body cut
to 18k triangles. Roblox zombies here are R6 rigs (D-005), so this mesh needs **Avatar → Avatar Setup** to become a
Roblox rig, and its walk then has to be re-made or retargeted in the Animation Editor. That's next-10-steps item 8.
Its licence is **unknown** (I couldn't find its Sketchfab page). Paste me the link before it goes in the game.

## Licences to confirm

- `lumen_lance` (laser gun) and `zombie_walker`: source not found. Send the Sketchfab links.
- `nightcleaver`: matched to "Katana" by joanlahots (CC-BY 4.0) by triangle count. Confirm it's the same model.
- `ridgeback_ar`, `wasp_mp`: Sketchfab Free Standard licence. You approved using them on 2026-12-02.
- The "final round boss" model was **not used**: it's a monster from the commercial game MIR4 that someone re-uploaded
  (see `import\_REJECTED\`). The boss uses a built-in placeholder look until a legal model is found.

## Sounds (next-10-steps item 2)

`C:\Users\Sonia\Desktop\Stains-of-blood-assets\import\sounds\` has one picked file for every game sound slot (45 files, 8 MB). Each file is
named after the slot its id goes to: `WEAPON_SETS__rifle__FIRE.wav` goes in `SoundConfig.WEAPON_SETS.rifle.FIRE`.
`MANIFEST.csv` lists each upload file, its slot and the source file (credits are in `content/asset-register.md`).

1. Studio → **Asset Manager** → **Bulk Import** → select all 45 files. Uploads need your account; Roblox moderates
   audio, so some files may take a while.
2. In Asset Manager → Audio, right-click each one → **Copy Asset ID**. Or just send me the list of names and ids, and
   I'll paste them all into `implementation/shared/SoundConfig.luau`.
