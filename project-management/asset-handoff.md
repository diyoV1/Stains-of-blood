# Asset handoff log

One row per uploaded or tested asset (skill `asset-uploader`, step 10). Newest at the bottom. Never write the API key here.

Audio quota (Open Cloud): 10 per month without ID verification, 100 per month with it. Count uploads per calendar month below.

| Date | Key | Asset id | Type | Moderation | Studio test | Config changed | Audio quota used (month) |
|---|---|---|---|---|---|---|---|
| 2026-12-04 | harrow_smg | 86315399478693 | Model | Approved | OK (Edit fit check + playtest load) | implementation/shared/WeaponModels.luau | 0 (models) |
| 2026-12-04 | bastion_ar | 81411866016150 | Model | Approved | OK (Edit fit check + playtest load) | implementation/shared/WeaponModels.luau | 0 (models) |
| 2026-12-04 | gravel_12 | 114674729484657 | Model | Approved | OK (Edit fit check + playtest load) | implementation/shared/WeaponModels.luau | 0 (models) |
| 2026-12-04 | hushline_pdw | 112439411722025 | Model | Approved | OK (Edit fit check + playtest load) | implementation/shared/WeaponModels.luau | 0 (models) |
| 2026-12-04 | ridgeback_ar | 133757841950955 | Model | Approved | OK after fix: auto-fit now scales with Model:ScaleTo (hand-set Size hid this mesh) | implementation/shared/WeaponModels.luau | 0 (models) |
| 2026-12-04 | wasp_mp | 91228148302588 | Model | Approved | OK (Edit fit check + playtest load) | implementation/shared/WeaponModels.luau | 0 (models) |
| 2026-12-04 | quartet_sg | 105662605350448 | Model | Approved | OK (Edit fit check + playtest load) | implementation/shared/WeaponModels.luau | 0 (models) |
| 2026-12-04 | sunder_rl | 76902454889843 | Model | Approved | OK (Edit fit check + playtest load) | implementation/shared/WeaponModels.luau | 0 (models) |
| 2026-12-04 | nightcleaver | 139300556948299 | Model | Approved | OK (Edit fit check + playtest load) | implementation/shared/WeaponModels.luau | 0 (models) |
| 2026-12-04 | lumen_lance | 73928306953246 | Model | Approved | OK (Edit fit check + playtest load) | implementation/shared/WeaponModels.luau | 0 (models) |
| 2026-12-04 | ember_38 (starter revolver) | 90106725419234 | Model | Approved | OK (Studio playtest: loads, faces forward after flip; textures broken, tinted) | WeaponModels.luau, WeaponConfig.luau | 0 audio |
| 2026-12-06 | camo textures 01..58 | see CamoTextures.luau | Image x58 | Approved (all) | NOT TESTED in a match (owner) | implementation/shared/CamoTextures.luau | 0 audio |
| 2026-12-06 | slash_knife v2 | 71883857637549 | Model | Approved | OK (Studio: loads, 3 knives, Object_22 kept, blade on -Z) | MeleeConfig.luau, MeleeController.luau, WeaponModels.luau | 0 audio |
| 2026-12-06 | frag_grenade v2 | 120604977917931 | Model | Approved | OK (Studio: loads, 1 textured mesh) | WeaponModels.luau, GrenadeConfig.luau | 0 audio |
| 2026-12-06 | cinder_p9 | 89351128533526 | Model | Approved | OK (Studio side view: flip = true) | WeaponModels.luau | 0 audio |
| 2026-12-06 | bulwark_lmg | 107867206076136 | Model | Approved | OK (Studio side view: flip = true, untextured, tinted) | WeaponModels.luau | 0 audio |
| 2026-12-06 | warden_dmr | 100999702383887 | Model | Approved | OK (Studio side view: flip = true, untextured, tinted) | WeaponModels.luau | 0 audio |
| 2026-12-06 | thresher_rx | 70993893147517 | Model | Approved | OK (Studio side view: flip = false) | WeaponModels.luau | 0 audio |
| 2026-12-06 | arc_caster | 96088944624429 | Model | Approved | OK (loads via WeaponAssetLoader; flip = false (bones: Stock at the back); side-view picture not taken: Studio 3D view was blank) | WeaponModels.luau, CreditsConfig.luau | 0 audio |
| 2026-12-06 | bone_lance | 96226119318317 | Model | Approved | OK (loads via WeaponAssetLoader; flip = false (thinner muzzle end); side-view picture not taken: Studio 3D view was blank) | WeaponModels.luau, CreditsConfig.luau | 0 audio |
| 2026-12-06 | isotope_launcher | 123073741088576 | Model | Approved | OK (loads via WeaponAssetLoader; flip = false (thinner muzzle end); side-view picture not taken: Studio 3D view was blank) | WeaponModels.luau, CreditsConfig.luau | 0 audio |
| 2026-12-06 | drowned_lantern | 132888851705393 | Model | Approved | OK (shown on the soul room altar in Studio) | SoulSealsConfig.luau, CreditsConfig.luau | 0 audio |
| 2026-12-06 | wrath_heart | 90306720755777 | Model | Approved | NOT TESTED (same loader as drowned_lantern) | SoulSealsConfig.luau, CreditsConfig.luau | 0 audio |
| 2026-12-06 | cradle_child | 102035204640150 | Model | Approved | NOT TESTED (same loader as drowned_lantern) | SoulSealsConfig.luau, CreditsConfig.luau | 0 audio |
| 2026-12-06 | hex_doll | 106709805185849 | Model | Approved | NOT TESTED (same loader as drowned_lantern) | SoulSealsConfig.luau, CreditsConfig.luau | 0 audio |
| 2026-12-06 | void_skull | 101266657534243 | Model | Approved | NOT TESTED (same loader as drowned_lantern) | SoulSealsConfig.luau, CreditsConfig.luau | 0 audio |
| 2026-12-07 | att_reddot | 97802025379476 | Model | Approved | Numbers check in Studio (placement on bastion_ar); visual check pending (Studio 3D view not drawing) | implementation/shared/AttachmentModels.luau | 0 (models) |
| 2026-12-07 | att_holo | 122852841880582 | Model | Approved | Numbers check in Studio (placement on bastion_ar); visual check pending (Studio 3D view not drawing) | implementation/shared/AttachmentModels.luau | 0 (models) |
| 2026-12-07 | att_combat_scope | 86694053089298 | Model | Approved | Numbers check in Studio (placement on bastion_ar); visual check pending (Studio 3D view not drawing) | implementation/shared/AttachmentModels.luau | 0 (models) |
| 2026-12-07 | att_long_scope | 82959697794495 | Model | Approved | Numbers check in Studio (placement on bastion_ar); visual check pending (Studio 3D view not drawing) | implementation/shared/AttachmentModels.luau | 0 (models) |
| 2026-12-07 | att_silencers | 133471791977642 | Model | Approved | Numbers check in Studio (placement on bastion_ar); visual check pending (Studio 3D view not drawing) | implementation/shared/AttachmentModels.luau | 0 (models) |
| 2026-12-07 | att_muzzles | 115651889934592 | Model | Approved | Numbers check in Studio (placement on bastion_ar); visual check pending (Studio 3D view not drawing) | implementation/shared/AttachmentModels.luau | 0 (models) |
| 2026-12-07 | att_minilaser | 105951702380919 | Model | Approved | Numbers check in Studio (placement on bastion_ar); visual check pending (Studio 3D view not drawing) | implementation/shared/AttachmentModels.luau | 0 (models) |
| 2026-12-07 | att_taclaser | 87552217253359 | Model | Approved | Numbers check in Studio (placement on bastion_ar); visual check pending (Studio 3D view not drawing) | implementation/shared/AttachmentModels.luau | 0 (models) |
| 2026-12-07 | att_grips | 79853081977555 | Model | Approved | Numbers check in Studio (placement on bastion_ar); visual check pending (Studio 3D view not drawing) | implementation/shared/AttachmentModels.luau | 0 (models) |
| 2026-12-07 | att_angled_grip | 117670614398290 | Model | Approved | Numbers check in Studio (placement on bastion_ar); visual check pending (Studio 3D view not drawing) | implementation/shared/AttachmentModels.luau | 0 (models) |
| 2026-12-07 | att_bayonet | 87089145024806 | Model | Approved | Numbers check in Studio (placement on bastion_ar); visual check pending (Studio 3D view not drawing) | implementation/shared/AttachmentModels.luau | 0 (models) |
