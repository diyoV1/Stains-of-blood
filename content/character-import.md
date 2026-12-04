# Importing a survivor character and first-person arms (run item 3)

The game works **without** any import: players spawn as a placeholder survivor (R15 body, realistic proportions, muted
jacket/trousers colours from `implementation/shared/CharacterConfig.luau`) and the gun is held by built-in sleeve + glove
arms. Import a real model only when you have one with a clear licence (see `content/asset-register.md`, section
"Character models" — CC0 preferred, CC-BY needs the credit line in the game's credits).

`[ROBLOX]` facts below are from the Roblox Creator Hub (3D Importer, Avatar Setup / rigging docs). Check the current
docs if a menu name differs — Studio menus change often (UNVERIFIED on your Studio build).

## A. Body (third person, what other players see)

1. Studio → **Avatar** tab → **Import 3D** (3D Importer). Pick the `.fbx` / `.glb` from `C:\Users\Sonia\Desktop\Stains-of-blood-assets\models\characters\`.
2. In the importer: *Rig General → Rig Type* = **R15** (or let the importer detect the rig). If the model is not rigged, use
   **Avatar → Avatar Setup** (auto-setup) on the imported mesh to get an R15 rig with cages.
3. Check the result has: a `Humanoid`, a `HumanoidRootPart`, and the 15 R15 parts (`Head`, `UpperTorso`, `LowerTorso`,
   `LeftUpperArm`, `LeftLowerArm`, `LeftHand`, same for Right, `LeftUpperLeg`, `LeftLowerLeg`, `LeftFoot`, same for Right).
   The server prints a warning for each missing part.
4. Scale: about **5.2 studs tall** (default R15 height). Zombies are 1.18 × an R6 rig (~5.9 studs).
5. Remove any scripts that came with the model. Name it **`Survivor_A`** (or change `CharacterConfig.SURVIVOR_MODEL`).
6. Put it in **ServerStorage → Folder `SoBCharacters`**. On the next Play the server copies it to
   `StarterPlayer.StarterCharacter` and every player spawns with it. (Alternatively place it directly in StarterPlayer
   named `StarterCharacter`.)
7. Game Settings → Avatar → set **R15** so the default animations match the rig.
8. Test: Play solo → you spawn as the survivor; the gun is welded to `RightHand` (ThirdPersonGun R15 path); zombies still
   target and hit you; last stand and revive work; press F7 to check the zombie counter is unaffected.

## B. First-person arms (what you see holding the gun)

1. Import a forearm+hand mesh (one per side), or cut them from the body mesh in Blender.
2. Orientation: each arm mesh lies along its local **-Z** axis — shoulder end at +Z, hand at -Z (the code points -Z
   from the shoulder anchor to the gun grip and stretches Z to fit).
3. Make two MeshParts named **`ArmR`** and **`ArmL`**, put them in a Model **`ViewmodelArms`** inside
   **ReplicatedStorage → Folder `SoBCharacters`**. Their X/Y size is kept; Z is set every frame.
4. Test: Play → the imported arms reach the gun grips; switch guns, reload, sprint, ADS.

## C. Change back

- `CharacterConfig.MODE = "avatar"` → everyone keeps their own Roblox avatar.
- Delete the imported model → the placeholder survivor comes back.
