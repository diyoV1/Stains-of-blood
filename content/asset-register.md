# Asset register: third-party sounds and models

Last updated: 2026-12-02. Status: **candidate assets, not yet imported into Roblox.**

## Rules (read first)

- **Origin and licence are recorded for every asset.** CC0 is preferred. CC-BY is allowed, but its exact credit line must
  go into the in-game credits (see [Credits](#credits)). **Not allowed:** CC-BY-NC, CC-BY-SA/GPL-only items (copyleft),
  "free for personal use", unclear or conflicting licences, ripped game assets, and real gun brand names or logos.
- The licence was checked **on each asset's own page** on 2026-12-02. A short note per pack (URL, licence, date) is in
  `C:\Users\Sonia\Desktop\Stains-of-blood-assets\licences\<folder-name>.txt`.
- **Files live outside the repo** in `C:\Users\Sonia\Desktop\Stains-of-blood-assets\` (`sounds/`, `models/characters/`, `models/weapons/`,
  `licences/`; the original archives are kept in `_dl/` as provenance). Never commit them. The repo only stores this register
  and the `rbxassetid://` ids.
- All paths below are relative to `C:\Users\Sonia\Desktop\Stains-of-blood-assets\`.
- "Key" is the name used in the config files (`implementation/shared/SoundConfig.luau`, character and weapon configs). Several
  rows can be candidates for the same key: pick one when you audition them in Studio.
- Status: **DOWNLOADED** means the file is on disk. **TO DOWNLOAD BY OWNER** means it needs a login (Freesound) or was skipped
  for size.
- [ROBLOX] tag: facts about Roblox come from the Creator Hub pages cited in the import section.

Short names used in the tables: OGA = opengameart.org/content/…; FS = freesound.org/people/….

## 1. Sounds: weapons

| Key | File | Source URL | Author | Licence | Credit text (CC-BY) | Status | Notes |
|---|---|---|---|---|---|---|---|
| pistol.fire_close | sounds/oga_qubodup_shots/shots/pistol.wav | https://opengameart.org/content/chaingun-pistol-rifle-shotgun-shots | Michel Baradari | CC-BY 3.0 | "Pistol/rifle/shotgun shots by Michel Baradari (apollo-music.de), CC BY 3.0" | DOWNLOADED | 1.0 s, clean, punchy game sound. Best pistol candidate. |
| pistol.fire_close (alt) | sounds/oga_kurt_gunshots/22_Pistol.wav | https://opengameart.org/content/gunshots | kurt | CC0 | — | DOWNLOADED | 2.1 s real recording; has a natural tail. Rename the key, not the file. |
| pistol.fire_close (alt) | sounds/oga_dklon_gunshots/gunshot_1..24.wav | https://opengameart.org/content/gunshots-0 | dklon | CC-BY 3.0 | "Gunshots by dklon, CC BY 3.0" | DOWNLOADED | 24 synthesised shots of 1.4–2.3 s. Good for variation pools (pistol/SMG/rifle). |
| pistol.fire_close (alt) | sounds/oga_tabasco_gunshots/sounds/cz.wav | https://opengameart.org/content/gunshot-sounds | Vincent Sevedge (Tabasco) | **CC-BY 3.0 (see doubt)** | "Gunshot sounds by Vincent Sevedge (Tabasco), CC BY 3.0" | DOWNLOADED | 6.8 s; several shots, needs cutting. The recording clips. **Licence conflict**: page says CC0, but the file in the zip says CC-BY 3.0. Credit it to be safe. |
| smg.fire_close | sounds/oga_dklon_gunshots/gunshot_16..24.wav | https://opengameart.org/content/gunshots-0 | dklon | CC-BY 3.0 | "Gunshots by dklon, CC BY 3.0" | DOWNLOADED | The shorter ones (1.4–1.6 s) suit fast fire. Trim the tail for the auto loop. |
| rifle.fire_close | sounds/oga_qubodup_shots/shots/rifle.wav | https://opengameart.org/content/chaingun-pistol-rifle-shotgun-shots | Michel Baradari | CC-BY 3.0 | (same as pistol row) | DOWNLOADED | 1.9 s, includes a reload at the end: cut it. |
| rifle.fire_close (alt) | sounds/oga_tabasco_gunshots/sounds/sks.wav | https://opengameart.org/content/gunshot-sounds | Vincent Sevedge (Tabasco) | CC-BY 3.0 (see doubt) | (same as Tabasco row) | DOWNLOADED | 15.5 s of several shots; cut single shots. The filename is a firearm model name; rename it on upload. |
| shotgun.fire_close | sounds/oga_qubodup_shots/shots/shotgun.wav | https://opengameart.org/content/chaingun-pistol-rifle-shotgun-shots | Michel Baradari | CC-BY 3.0 | (same as pistol row) | DOWNLOADED | 1.2 s, includes a pump. |
| shotgun.fire_close (alt) | sounds/oga_qubodup_shotgun/mike_koenig-shotgun/Shotgun-SoundBible.com-862990674.wav | https://opengameart.org/content/shotgun-shoot-reload | Mike Koenig | CC-BY 3.0 | "Shotgun sounds by Mike Koenig (soundbible.com), CC BY 3.0" | DOWNLOADED | 1.35 s. Also see "10 Guage Shotgun…wav" (1.3 s, heavier). |
| shotgun.fire_close (alt) | sounds/oga_tabasco_gunshots/sounds/shotty.wav | https://opengameart.org/content/gunshot-sounds | Vincent Sevedge (Tabasco) | CC-BY 3.0 (see doubt) | (same as Tabasco row) | DOWNLOADED | 0.7 s real recording. |
| lmg.fire_close | sounds/oga_kuraiwolf_lmg/lmg_fire01.mp3 | https://opengameart.org/content/light-machine-gun | KuraiWolf | CC-BY 4.0 | "Light Machine Gun by KuraiWolf, CC BY 4.0" | DOWNLOADED | 2.0 s, high quality single shot. |
| lmg.fire_close (alt) | sounds/oga_qubodup_shots/shots/cg1.wav | https://opengameart.org/content/chaingun-pistol-rifle-shotgun-shots | Michel Baradari | CC-BY 3.0 | (same as pistol row) | DOWNLOADED | 0.6 s chaingun shot; good for a fast loop. |
| sniper.fire_close | sounds/oga_tabasco_gunshots/sounds/mosin.wav | https://opengameart.org/content/gunshot-sounds | Vincent Sevedge (Tabasco) | CC-BY 3.0 (see doubt) | (same as Tabasco row) | DOWNLOADED | 14.7 s of bolt-action shots plus bolt work; cut a shot and a bolt cycle. Rename on upload (firearm model name). |
| sniper.fire_close (alt) | sounds/oga_kurt_gunshots/Black_Powder.wav, Unkown.wav, 22_Magnum.wav | https://opengameart.org/content/gunshots | kurt | CC0 | — | DOWNLOADED | 2–5.7 s, long natural tails; layer or pitch down for the sniper. |
| heavy.fire_close | sounds/oga_nenadsimic_distant-explosion/NenadSimic_-_Muffled_Distant_Explosion.wav; sounds/oga_rubberduck_100-sfx/explosion.ogg | https://opengameart.org/content/muffled-distant-explosion ; https://opengameart.org/content/100-cc0-sfx | NenadSimic; rubberduck | CC0 | — | DOWNLOADED | No CC0 launcher-fire sound found yet. Use a shotgun shot pitched down plus an explosion for the impact. |
| *.fire_tail | sounds/oga_kurt_gunshots/*.wav (tail part) | https://opengameart.org/content/gunshots | kurt | CC0 | — | DOWNLOADED | Cut the tail after the transient. Better options are on Freesound (section 7). |
| *.fire_tail (alt) | sounds/oga_tabasco_gunshots/sounds/*.wav (tail part) | https://opengameart.org/content/gunshot-sounds | Vincent Sevedge (Tabasco) | CC-BY 3.0 (see doubt) | (same as Tabasco row) | DOWNLOADED | Outdoor recording with a natural decay. |
| reload.mag_out | sounds/oga_qubodup_shotgun/mike_koenig-shotgun/Ejecting Magazine-SoundBible.com-1801520333.wav | https://opengameart.org/content/shotgun-shoot-reload | Mike Koenig | CC-BY 3.0 | (Mike Koenig credit) | DOWNLOADED | 0.7 s. |
| reload.mag_in | sounds/oga_qubodup_shotgun/mike_koenig-shotgun/Pop Clip In-SoundBible.com-583746573.wav | https://opengameart.org/content/shotgun-shoot-reload | Mike Koenig | CC-BY 3.0 | (Mike Koenig credit) | DOWNLOADED | 1.1 s. |
| reload.mag_in (alt) | sounds/oga_bmaczero_gun-reload/clipload1.wav, clipload2.wav | https://opengameart.org/content/gun-reload-sound-effects | BMacZero | CC0 | — | DOWNLOADED | 0.2–0.3 s short clicks; CC0 alternative. |
| reload.full (rifle/pistol) | sounds/oga_springyspringo_gun-reload/assaultriflereload1_0.wav, gunreload1.wav | https://opengameart.org/content/gun-reload-sounds | SpringySpringo | CC0 | — | DOWNLOADED | 1.6 s whole reloads (airsoft). Can be split into mag_out/mag_in. |
| reload.full (alt) | sounds/oga_starninjas_reloads/gun_reload.1.ogg, gun_reload.2.ogg | https://opengameart.org/content/2-gun-reloads | StarNinjas | CC0 | — | DOWNLOADED | 1.0 / 1.4 s. |
| reload.bolt | sounds/oga_qubodup_shotgun/mike_koenig-shotgun/Chambering A Round-SoundBible.com-854171848.wav | https://opengameart.org/content/shotgun-shoot-reload | Mike Koenig | CC-BY 3.0 | (Mike Koenig credit) | DOWNLOADED | 1.7 s slide/charging handle. |
| reload.bolt (alt) | sounds/oga_qubodup_clicks/clicks/weapload.wav | https://opengameart.org/content/2-metal-weapon-clicks | Michel Baradari | CC-BY 3.0 | "Weapon clicks by Michel Baradari (apollo-music.de), CC BY 3.0" | DOWNLOADED | 0.2 s. |
| reload.shotgun_shell_insert | sounds/oga_zer0sol_shotgun-reload/ShotgunSounds/Subsequent Shells.mp3, First Shell.mp3, Shell in Chamber.mp3 | https://opengameart.org/content/shotgun-reload-sound-effects | zer0_sol | CC0 | — | DOWNLOADED | 2–4 s; cut single inserts. |
| reload.shotgun_shell_insert (alt) | sounds/oga_bmaczero_gun-reload/singlebullet1.wav | https://opengameart.org/content/gun-reload-sound-effects | BMacZero | CC0 | — | DOWNLOADED | 0.3 s single round. |
| reload.shotgun_pump | sounds/oga_zer0sol_shotgun-reload/ShotgunSounds/Rack.mp3 | https://opengameart.org/content/shotgun-reload-sound-effects | zer0_sol | CC0 | — | DOWNLOADED | 1.2 s. |
| reload.shotgun_pump (alt) | sounds/oga_springyspringo_gun-reload/shotguncock_0.wav; sounds/oga_qubodup_shotgun/mike_koenig-shotgun/Pump Shotgun-SoundBible.com-1653268682.wav | (see the rows above) | SpringySpringo (CC0); Mike Koenig (CC-BY 3.0) | mixed | Mike Koenig credit if used | DOWNLOADED | 0.5 s / 1.5 s. |
| empty_click | sounds/oga_qubodup_clicks/clicks/outofammo.wav | https://opengameart.org/content/2-metal-weapon-clicks | Michel Baradari | CC-BY 3.0 | (weapon clicks credit) | DOWNLOADED | 0.2 s. |
| empty_click (alt) | sounds/oga_qubodup_shotgun/mike_koenig-shotgun/Dry Fire Gun-SoundBible.com-2053652037.wav | https://opengameart.org/content/shotgun-shoot-reload | Mike Koenig | CC-BY 3.0 | (Mike Koenig credit) | DOWNLOADED | 0.9 s. |
| weapon_raise / switch | sounds/oga_lfa_equipment-clicks/equipment_clicks3.wav; sounds/oga_lfa_equipment-click/equipmentclick.wav | https://opengameart.org/content/equipment-clicks-iii ; https://opengameart.org/content/equipment-click | LFA | CC0 | — | DOWNLOADED | 23 s / 3.8 s of metal gear clicks; cut short pieces. |
| weapon_raise / switch (alt) | sounds/oga_qubodup_metal-interactions/metal_interactions/*.wav | https://opengameart.org/content/metal-interactions | qubodup | CC0 | — | DOWNLOADED | 0.5–0.9 s. A better "draw" sound is on Freesound (section 7). |
| shell_brass / shell_shotgun | — | see section 7 | — | — | — | TO DOWNLOAD BY OWNER | No CC0 casing-drop sound with a direct download was found. Stopgap: Kenney impactMetal_light_*.ogg / impactPlate_light_*.ogg pitched up. |

## 2. Sounds: impacts, kills, player

| Key | File | Source URL | Author | Licence | Credit text | Status | Notes |
|---|---|---|---|---|---|---|---|
| impact_flesh | sounds/oga_qubodup_impact/qubodupImpact/qubodupImpactMeat01.ogg, Meat02.ogg | https://opengameart.org/content/impact | qubodup | CC0 | — | DOWNLOADED | 0.5 s. FLAC masters are in the same folder. |
| impact_flesh (alt) | sounds/oga_ezduzziteh_squish/squish_0*.mp3, squishsplat_impact.mp3 | https://opengameart.org/content/squish-sounds-effects | EZduzziteh | CC0 | — | DOWNLOADED | 0.3–0.65 s, wet. |
| impact_concrete | sounds/oga_qubodup_impact/qubodupImpact/qubodupImpactStone.ogg; sounds/kenney_impact-sounds/Audio/impactMining_00*.ogg | https://opengameart.org/content/impact ; https://kenney.nl/assets/impact-sounds | qubodup; Kenney | CC0 | — | DOWNLOADED | Kenney gives 5 variations. |
| impact_metal | sounds/oga_qubodup_impact/qubodupImpact/qubodupImpactMetal.ogg; sounds/kenney_impact-sounds/Audio/impactMetal_light/medium/heavy_00*.ogg | (as above) | qubodup; Kenney | CC0 | — | DOWNLOADED | |
| impact_wood | sounds/oga_qubodup_impact/qubodupImpact/qubodupImpactWood.ogg; sounds/kenney_impact-sounds/Audio/impactWood_*_00*.ogg, impactPlank_medium_00*.ogg | (as above) | qubodup; Kenney | CC0 | — | DOWNLOADED | Also good for barricade board hits. |
| headshot_kill | sounds/oga_lrsf_horror-library/Horror Sound Library/Mp3/Bonecrack_00..03.mp3 | https://opengameart.org/content/horror-sound-effects-library | Little Robot Sound Factory | CC-BY 3.0 | "Horror Sound Effects Library by Little Robot Sound Factory (www.littlerobotsoundfactory.com), CC BY 3.0" | DOWNLOADED | Wet crack. Layer it with a squish (impact_flesh alt). |
| headshot_kill (alt) | sounds/oga_qubodup_splatter/extreme_splatter/crack11.mp3.flac, crack12.mp3.flac | https://opengameart.org/content/2-wooden-squish-splatter-sequences | qubodup | CC0 | — | DOWNLOADED | 7–8 s sequences; cut single cracks. CC0. |
| headshot_kill (alt) | sounds/oga_eldritchgrim_ripping-meat/rippingintomeat_0.mp3 | https://opengameart.org/content/ripping-into-meat | Eldritch Grim | CC0 | — | DOWNLOADED | 29 s; cut pieces. Also usable for gore. |
| kill_thump | sounds/kenney_impact-sounds/Audio/impactSoft_heavy_00*.ogg, impactPunch_heavy_00*.ogg | https://kenney.nl/assets/impact-sounds | Kenney | CC0 | — | DOWNLOADED | Soft, low thump. Pitch down about 10–20 %. |
| player_hurt | sounds/oga_baradari_human-pain/player/pain1..6.wav, painh.wav, paino.wav | https://opengameart.org/content/11-male-human-paindeath-sounds | Michel Baradari | CC-BY 3.0 | "Human pain/death sounds by Michel Baradari (apollo-music.de), CC BY 3.0" | DOWNLOADED | 0.5–0.7 s. die1/die2/deathh suit going down into last stand. |
| player_hurt (alt) | sounds/oga_ezduzziteh_hurt/hurt_0*.mp3 | https://opengameart.org/content/hurt-sound-effects | EZduzziteh | CC0 | — | DOWNLOADED | 0.2–0.4 s, short. CC0. |
| player_hurt (alt) | sounds/oga_bardofblasphemy_grunts/death_pain_grunts.wav | https://opengameart.org/content/grunts-male-death-and-pain | thebardofblasphemy | CC0 | — | DOWNLOADED | 50 s session; cut it into pieces. |

## 3. Sounds: zombie

| Key | File | Source URL | Author | Licence | Credit text | Status | Notes |
|---|---|---|---|---|---|---|---|
| zombie.idle_groan | sounds/oga_emopreben_zombie-moans/ZombieMoans - Track 5..7 *.wav | https://opengameart.org/content/zombie-moans-01-by-emopreben | EmoPreben | CC0 | — | DOWNLOADED | 1.5–2.1 s. Best "classic moan". Moans_preview.mp3 is only a preview. |
| zombie.idle_groan (alt) | sounds/oga_ianzazz_zombie-noises/zombienoise1..3.ogg | https://opengameart.org/content/zombie-noises-and-moans | ianzazz | CC0 | — | DOWNLOADED | 0.7–2.1 s. |
| zombie.idle_groan (alt) | sounds/oga_darsycho_zombie-moans/darsycho__zombie-moans_0.ogg | https://opengameart.org/content/zombie-moans | Darsycho | CC0 | — | DOWNLOADED | 15.8 s; cut into pieces. |
| zombie.sprint_scream | sounds/oga_ianzazz_zombie-noises/fastzombie1.ogg; sounds/oga_chibibagu_zombie/Zombie Sounds/Roar1..3.wav | https://opengameart.org/content/zombie-noises-and-moans ; https://opengameart.org/content/6-zombie-sounds | ianzazz (CC0); ChibiBagu (CC-BY 3.0) | mixed | "Zombie sounds by ChibiBagu, CC BY 3.0" (only if a Roar is used) | DOWNLOADED | |
| zombie.attack_swing | sounds/oga_starninjas_monster-growls/monster.1..16.ogg | https://opengameart.org/content/16-monster-growls | StarNinjas | CC0 | — | DOWNLOADED | 0.5–1.7 s aggressive growls. Layer with a whoosh. |
| zombie.attack_swing (alt) | sounds/oga_qubodup_metal-interactions/metal_interactions/metal_swing1.wav | https://opengameart.org/content/metal-interactions | qubodup | CC0 | — | DOWNLOADED | Whoosh layer only. |
| zombie.hit_grunt | sounds/oga_baradari_monster-pain/monster/grunt1..2.wav, pain*.wav | https://opengameart.org/content/15-monster-gruntpaindeath-sounds | Michel Baradari | CC-BY 3.0 | "Monster grunt/pain/death sounds by Michel Baradari (apollo-music.de), CC BY 3.0" | DOWNLOADED | 0.3–1.0 s. death*.wav are for zombie death. |
| zombie.hit_grunt (alt) | sounds/oga_rubberduck_creature-sfx/grunt_01..05.ogg | https://opengameart.org/content/80-cc0-creature-sfx | rubberduck | CC0 | — | DOWNLOADED | CC0. The pack also has breath, cough and eat sounds (eat_* fits zombie feeding). |
| zombie.death | sounds/oga_chibibagu_zombie/Zombie Sounds/Death*.wav | https://opengameart.org/content/6-zombie-sounds | ChibiBagu | CC-BY 3.0 | "Zombie sounds by ChibiBagu, CC BY 3.0" | DOWNLOADED | 1.2–1.8 s. |

## 4. Sounds: UI and stings

| Key | File | Source URL | Author | Licence | Credit text | Status | Notes |
|---|---|---|---|---|---|---|---|
| ui.click | sounds/kenney_ui-audio/Audio/click1..5.ogg; sounds/kenney_interface-sounds/Audio/click_00*.ogg | https://kenney.nl/assets/ui-audio ; https://kenney.nl/assets/interface-sounds | Kenney | CC0 | — | DOWNLOADED | |
| ui.hover | sounds/kenney_ui-audio/Audio/rollover1..6.ogg; sounds/kenney_interface-sounds/Audio/tick_00*.ogg | (as above) | Kenney | CC0 | — | DOWNLOADED | |
| ui.purchase / points | sounds/kenney_interface-sounds/Audio/confirmation_00*.ogg; sounds/kenney_digital-audio/Audio/powerUp*.ogg | https://kenney.nl/assets/interface-sounds ; https://kenney.nl/assets/digital-audio | Kenney | CC0 | — | DOWNLOADED | The digital-audio set is quite "arcade". Pitch down or pick the softest. |
| ui.deny | sounds/kenney_interface-sounds/Audio/error_00*.ogg | https://kenney.nl/assets/interface-sounds | Kenney | CC0 | — | DOWNLOADED | For "not enough points". |
| ui.round_start_sting | sounds/oga_copyc4t_day1-sting/Day_1_v2.ogg, Day_1_v3.ogg (Day_1_0.ogg is the 12.6 s long version) | https://opengameart.org/content/day-1-cinematic-transition-sound | copyc4t | CC-BY 3.0 | "Day 1 cinematic transition sound by copyc4t, CC BY 3.0" | DOWNLOADED | 3 s cinematic hit. Good fit. |
| ui.round_start_sting (alt) | sounds/oga_lrsf_horror-library/Horror Sound Library/Mp3/* | https://opengameart.org/content/horror-sound-effects-library | Little Robot Sound Factory | CC-BY 3.0 | (LRSF credit, see above) | DOWNLOADED | Large library (ambiences, stingers, breaths, blood drips). Audition it for round end too. |
| ui.game_over_sting | sounds/oga_lrsf_horror-library/Horror Sound Library/Mp3/Ambience_Hell_0*.mp3 (cut) or Day_1_0.ogg (long version) | (as above) | LRSF; copyc4t | CC-BY 3.0 | (matching credit) | DOWNLOADED | No dedicated CC0 game-over sting found. Owner should audition and cut one. |
| ambience.* (optional) | sounds/oga_lrsf_horror-library/…/Ambience_*.mp3, Blood_Dripping_Loop_*.mp3, Breath_Scared_*.mp3 | (as above) | LRSF | CC-BY 3.0 | (LRSF credit) | DOWNLOADED | Map ambience and low-health breathing. |
| footstep.* (optional) | sounds/kenney_impact-sounds/Audio/footstep_*_00*.ogg | https://kenney.nl/assets/impact-sounds | Kenney | CC0 | — | DOWNLOADED | concrete, wood, grass, carpet, snow. |

## 5. Character models

| Key | File | Source URL | Author | Licence | Credit text | Status | Notes |
|---|---|---|---|---|---|---|---|
| survivor (soldier) | models/characters/quaternius_ultimate-animated-characters/Ultimate Animated Character Pack - Nov 2019/FBX/Soldier_Male.fbx, Soldier_Female.fbx, BlueSoldier_Male/Female.fbx | https://opengameart.org/content/animated-characters-pack | Quaternius | CC0 | — | DOWNLOADED | Low-poly stylised, rigged, with built-in animations (FBX, about 1.5 MB each). **Best ready option.** Its own rig is not R15: import as Custom rig, or re-rig with Avatar Setup to get R15. |
| survivor (civilian) | …/FBX/Worker_Male.fbx, Worker_Female.fbx, Casual_Male.fbx, Casual_Female.fbx, BaseCharacter.fbx | (same) | Quaternius | CC0 | — | DOWNLOADED | Same rig as above. |
| zombie (stylised) | …/FBX/Zombie_Male.fbx, Zombie_Female.fbx | (same) | Quaternius | CC0 | — | DOWNLOADED | Could replace the placeholder zombie later. |
| animations | models/characters/quaternius_universal-animation-library/Animation Library[Standard]/Unreal Engine/AL_Standard.fbx (+ Godot GLB) | https://opengameart.org/content/universal-animation-library | Quaternius | CC0 | — | DOWNLOADED | 120+ humanoid animations, including gun poses. Retarget them to R15 in Blender before uploading to Roblox. |
| survivor (Kenney) | models/characters/kenney_animated-characters-survivors/Model/characterMedium.fbx + Skins/survivorMaleB.png, survivorFemaleA.png, zombieA.png, zombieC.png | https://kenney.nl/assets/animated-characters-2 | Kenney | CC0 | — | DOWNLOADED | Very simple, toy-like style. Has idle/run/jump. Fallback only. |
| survivor (Kenney 2) | models/characters/kenney_animated-characters-retro/Model/characterMedium.fbx + Skins/humanMaleA.png, zombieMaleA.png … | https://kenney.nl/assets/animated-characters-3 | Kenney | CC0 | — | DOWNLOADED | Same rig as above. |
| survivor (modern soldier) | models/characters/oga_erik90mx_modern-soldier-rigged/Low Poly Modern Soilder by erik90mx.blend | https://opengameart.org/content/low-poly-modern-soldier-rigged | erik90mx (via BlendSwap) | CC0 (as listed on OGA) | — | DOWNLOADED | **.blend only.** Export to FBX in Blender with Python script auto-run **off**. Most "realistic-ish" of the set. Re-hosted from BlendSwap; the original page was not checked. |
| fp_arms | models/characters/oga_para_fps-arms-rigged/FPS ARMS RIG 1.fbx (+ .blend, new_diff.png) | https://opengameart.org/content/fps-arms-rigged-only | para | CC0 | — | DOWNLOADED | Rigged first-person arms (IK), no animations. Described by the author as "crude". |
| fp_arms (alt) | models/weapons/oga_zisongbr_weapons-rigged-arms/Guns/weapons.blend | https://opengameart.org/content/low-poly-weapons-pack-with-rigged-arms | zisongbr | CC0 | — | DOWNLOADED | Rigged arms plus 1 rifle and 1 pistol with separate parts (mag, barrel…). .blend only. |
| survivor (realistic) | — | Sketchfab, filtered to CC0/CC-BY downloadable (https://sketchfab.com/search?features=downloadable&licenses=7c23a1ba438d4306920229c12afcb5f9&licenses=322a749bcfa841b29dff1e8a1bb74b0b&type=models&q=soldier) | — | check each model | — | TO DOWNLOAD BY OWNER | Sketchfab needs a login. Reject NC/ND models. Also check Mixamo (Adobe account): its characters may be used in games but are **not** CC; record the licence if used. |

Rejected on purpose: "Rigged lowpoly WW2 soldier" (OGA, CC0). Its texture shows a WW2 German uniform with red armband
panels, so it was deleted.

## 6. Weapon models

The poly counts are OBJ face counts (quads/ngons count as 1; triangles in Roblox will be about 1.5–2×). All are far
under the 20,000-triangle per-mesh limit.

| Key | File | Source URL | Author | Licence | Credit text | Status | Notes |
|---|---|---|---|---|---|---|---|
| pistol | models/weapons/quaternius_ultimate-gun-pack/Ultimate Gun Pack - July 2019/FBX/Pistol_1..6.fbx, Revolver_1..5.fbx (OBJ copies alongside) | https://opengameart.org/content/low-poly-guns-pack | Quaternius | CC0 | — | DOWNLOADED | Pistol_1 about 490 faces. Flat-colour low-poly, generic (no brands). |
| smg | …/FBX/SubmachineGun_1..5.fbx | (same) | Quaternius | CC0 | — | DOWNLOADED | About 480 faces. |
| rifle | …/FBX/AssaultRifle_1..5.fbx, AssaultRifle2_1..4.fbx, Bullpup_1..3.fbx | (same) | Quaternius | CC0 | — | DOWNLOADED | About 560 faces (Bullpup about 1,160). |
| shotgun | …/FBX/Shotgun_1..4.fbx, Shotgun_SawedOff.fbx, Shotgun_ShortStock.fbx | (same) | Quaternius | CC0 | — | DOWNLOADED | About 600 faces. |
| sniper | …/FBX/SniperRifle_1..6.fbx | (same) | Quaternius | CC0 | — | DOWNLOADED | About 640 faces. |
| lmg | …/FBX/AssaultRifle2_*.fbx + FBX/Accessories/Bipod.fbx | (same) | Quaternius | CC0 | — | DOWNLOADED | No dedicated LMG in the pack. Build one from a rifle, the bipod and a box magazine. Accessories also include scopes, silencers, grip, flashlight, bayonet, stock and tripod. |
| lmg (alt) | models/weapons/oga_harrison1_machine-gun/MachineGun/MachineGun.fbx | https://opengameart.org/content/machine-gun | Harrison1 | CC0 | — | DOWNLOADED | Basic Maya model; the author warns of export errors. Check scale and normals. |
| fp weapons (animated) | models/weapons/quaternius_fps-pack-animated/FPS Pack/FBX/Pistol, Revolver, Rifle, Shotgun, SniperRifle, SMG_Compact .fbx | https://opengameart.org/content/low-poly-animated-guns | Quaternius | CC0 | — | DOWNLOADED | Include fire/reload animations. **SMG_Compact was renamed by us** from its original real-gun-model filename. |
| heavy | models/weapons/polypizza_austincford_rpg-launcher/launcher.glb (+ preview.jpg) | https://poly.pizza/m/2qqg9SbrsZ | austincford | CC-BY 3.0 | "RPG Launcher by austincford, CC BY 3.0, via Poly Pizza" | DOWNLOADED | 2,457 tris, GLB, generic shoulder launcher. No CC0 launcher was found. The OGA "Low poly rocket launcher" (khairul169) was rejected because its page says CC0 but its README says MIT. |

### 6b. Sketchfab picks from the owner's collection (TO DOWNLOAD BY OWNER)

Source collection: https://sketchfab.com/Emerald_Eel/collections/free-game-guns-8527f213e48947d8b19d4d0005b03e2e
(133 models; licences read from the Sketchfab API on 2026-12-02: 114 CC Attribution, 14 "Free Standard", 2 CC-BY-SA,
2 unknown, 1 "Standard"). Sketchfab's "CC Attribution" label means CC BY 4.0. Downloads need a Sketchfab login (the API
returned HTTP 401), so none of these are on disk yet.

Selection rules: CC Attribution only (Free Standard / Standard are Sketchfab's own licences, not CC, so they were skipped,
and so was CC-BY-SA). Generic or fictional names only. Most of the collection is named after real firearms (brand and model
names), so those were skipped. Every pick is under the 20,000-triangle mesh limit (face counts are triangles as reported by
Sketchfab). After download, open each model and check it for engraved logos or brand text; if any is found, remove it or
drop the model.

| Key | Source URL | Author | Licence | Credit text | Status | Notes |
|---|---|---|---|---|---|---|
| pistol | https://sketchfab.com/3d-models/pistol-9mm-4477cfe3f4b342f4b5ebd3090b6b902f | bumstrum | CC BY 4.0 | "pistol 9mm" by bumstrum, licensed under CC BY 4.0 | TO DOWNLOAD BY OWNER | 8,824 tris, mid-poly, realistic-ish. |
| pistol (alt) | https://sketchfab.com/3d-models/c7-prototype-pistol-d020873f0a784f3cb2e117b65d18d28a | bumstrum | CC BY 4.0 | "C7 prototype Pistol" by bumstrum, licensed under CC BY 4.0 | TO DOWNLOAD BY OWNER | 2,251 tris, fictional design. |
| smg | https://sketchfab.com/3d-models/low-poly-smg-06ac39f083f94d5e8cd67d591eb9c66e | Alessio_Gaming | CC BY 4.0 | "Low Poly SMG" by Alessio_Gaming, licensed under CC BY 4.0 | TO DOWNLOAD BY OWNER | 503 tris, low-poly. |
| rifle | https://sketchfab.com/3d-models/kruger-mk1-f641919f2bc34ddbac1b07b6984aaf0e | bumstrum | CC BY 4.0 | "Kruger MK1" by bumstrum, licensed under CC BY 4.0 | TO DOWNLOAD BY OWNER | 10,256 tris. Appears fictional; matches the bumstrum style of the other picks. |
| rifle (alt) | https://sketchfab.com/3d-models/fuzil-am-686651dbb1004a45af9ac0210fb0c3ab | Leandro.Gomes | CC BY 4.0 | "Fuzil AM" by Leandro.Gomes, licensed under CC BY 4.0 | TO DOWNLOAD BY OWNER | 9,913 tris. "Fuzil" is Portuguese for rifle. |
| lmg / rifle | https://sketchfab.com/3d-models/gavil-model-3861n-shettier-90cc9d3485fd43d7a25ece7caf2c929e | omgitstallin | CC BY 4.0 | "Gavil Model 3861N Shettier" by omgitstallin, licensed under CC BY 4.0 | TO DOWNLOAD BY OWNER | 5,442 tris, fictional name. Check whether it reads as an LMG. |
| shotgun | https://sketchfab.com/3d-models/shotgun-2f5b48d9904145a39c1c2fcc6e5579b7 | bumstrum | CC BY 4.0 | "Shotgun" by bumstrum, licensed under CC BY 4.0 | TO DOWNLOAD BY OWNER | 16,260 tris. Fairly heavy; fine as a single mesh, but consider decimating for first person. |
| shotgun (alt) | https://sketchfab.com/3d-models/shotgun-low-poly-rigg-52c0593f63314bfe9a5027511ffb84fc | IsaqueCarvalho | CC BY 4.0 | "Shotgun Low Poly Rigg" by IsaqueCarvalho, licensed under CC BY 4.0 | TO DOWNLOAD BY OWNER | 582 tris, rigged (moving parts). |
| sniper | https://sketchfab.com/3d-models/sniper-cdefd833b4b5407ba32c53c9e7f50cae | bumstrum | CC BY 4.0 | "Sniper" by bumstrum, licensed under CC BY 4.0 | TO DOWNLOAD BY OWNER | 13,087 tris. bumstrum's "sniper animated" (20,747 tris) is over the per-mesh limit unless it is split. |
| heavy / special | https://sketchfab.com/3d-models/railgun-e13351c9143349108294c75f75cee08d | ilyasosnovskiy | CC BY 4.0 | "Railgun" by ilyasosnovskiy, licensed under CC BY 4.0 | TO DOWNLOAD BY OWNER | 2,804 tris, sci-fi. Fits a "wonder weapon" slot. |

How to download: log in to Sketchfab → open the model → Download 3D Model → choose **glTF (.glb)** or FBX → save under
`models/weapons/sketchfab_<author>_<name>/`. Copy the licence text shown in the download dialog into
`licences/sketchfab_<author>_<name>.txt`, then change the Status here to DOWNLOADED.

### 6c. Owner asset drop 2026-12-02 (D-039)

The owner dropped 12 zips into the repo; they were moved out to `C:\Users\Sonia\Desktop\Stains-of-blood-assets\inbox\` (originals in
`inbox\_original\`), unpacked, checked in Blender 4.5 (background mode, file scripts disabled), converted where
needed and sorted into `C:\Users\Sonia\Desktop\Stains-of-blood-assets\import\` (one folder per game item, each with a `LICENCE.txt`).
Sources were found on the Sketchfab search API by title and triangle count; owner approved non-CC "Free Standard"
models on 2026-12-02. Import steps: `content/weapon-import.md`.

| Key | Source title (real name, never shown in game) | Source URL | Author | Licence | Credit text | Status | Notes |
|---|---|---|---|---|---|---|---|
| harrow_smg | [Retro] MP5SD | https://sketchfab.com/3d-models/eaf0a97afd4e45c599d769a816490b30 | Firewarden | CC BY 4.0 | "[Retro] MP5SD" by Firewarden, CC BY 4.0 | REPLACED (see 6d) | 433 tris |
| bastion_ar | Low Poly Colt M4A1 | https://sketchfab.com/3d-models/de142447b4d047bbb0311c2974520f1e | PureSaltt | CC BY 4.0 | "Low Poly Colt M4A1" by PureSaltt, CC BY 4.0 | REPLACED (see 6d) | 7,807 tris, no textures; matched by triangle count |
| gravel_12 | [Retro] Model 12 Trench | https://sketchfab.com/3d-models/cd8aa62aebb449dcbd6e9da38fb2a46c | Firewarden | CC BY 4.0 | "[Retro] Model 12 Trench" by Firewarden, CC BY 4.0 | REPLACED (see 6d) | 1,361 tris; keep the w_* parts |
| hushline_pdw | low-poly Q Honey Badger | https://sketchfab.com/3d-models/72e54e4bdf894b87bfa7297761902296 | DU1701 | CC BY 4.0 | "low-poly Q Honey Badger" by DU1701, CC BY 4.0 | REPLACED (see 6d) | 22,324 tris in 18 parts (each < 20k); .blend → .fbx |
| ridgeback_ar | PSX AK-74 | https://sketchfab.com/3d-models/6ca9d1b92b024b6a930137f85c5e100c | charlesmoch | Sketchfab Free Standard | "PSX AK-74" by charlesmoch (Sketchfab) | REPLACED (see 6d) | 522 tris; texture checked, no logos |
| wasp_mp | PSX Old MAC-10 | https://sketchfab.com/3d-models/1828855ed1744c909d6503bd71a00a6b | charlesmoch | Sketchfab Free Standard | "PSX Old MAC-10" by charlesmoch (Sketchfab) | REPLACED (see 6d) | 304 tris; texture checked, no logos |
| quartet_sg | Ps1 - Nockgun | https://sketchfab.com/3d-models/75a9f78feb434b14a083a1d4330c40c8 | Swordmanck | CC BY 4.0 | "Ps1 - Nockgun" by Swordmanck, CC BY 4.0 | REPLACED (see 6d) | 180 tris |
| sunder_rl | Ps1 - rocket launcher | https://sketchfab.com/3d-models/210af08ef29e447cbb3f69e6a3893fbc | Swordmanck | CC BY 4.0 | "Ps1 - rocket launcher" by Swordmanck, CC BY 4.0 | REPLACED (see 6d) | 120 tris; includes a rocket part |
| nightcleaver | Katana (HYPOTHESIS match) | https://sketchfab.com/3d-models/bee6931856084cd4886b2901226bca6a | joanlahots | CC BY 4.0 | "Katana" by joanlahots, CC BY 4.0 | REPLACED (see 6d) | 2,402 tris; matched by triangle count only |
| lumen_lance | laser gun (unknown title) | UNKNOWN | UNKNOWN | UNKNOWN | — | REPLACED (see 6d) | decimated 54,606 → 18,000 tris; do not publish until the licence is known |
| zombie_walker | dead man (animated) | UNKNOWN | UNKNOWN | UNKNOWN | — | OWNER TO CONFIRM SOURCE | Mixamo rig, 1 walk animation, body 96,195 → 17,998 tris |
| (boss) | Humanity Reconstructed (Mir4) | https://sketchfab.com/3d-models/372b74b55c384aa682552ab556ace091 | doctorA (uploader) | — | — | **REJECTED** | Ripped monster from the commercial game MIR4 (files `Mon_BlackDragon31`, `T_Mon_*`); the uploader's CC-BY label is not valid. Not used (CLAUDE.md rule 5). |

## 6d. Weapon models in the game (Sketchfab, 2026-12-04)

Downloaded as GLB through the Sketchfab API (licence read from the API for each model: CC Attribution = CC BY 4.0), uploaded
with Open Cloud as Model assets (owner user account), moderation **Approved** for all. The server loads them by id
(`WeaponModels.IMPORT_ASSET_IDS`, `server/WeaponAssetLoader.luau`). Files and `LICENCE.txt` in
`C:\Users\Sonia\Desktop\Stains-of-blood-assets\import\weapons\<key>\`. These replace the section 6c rows.

| Key | Source title (never shown in game) | Source URL | Author | Licence | Tris | Asset id | Status | Notes |
|---|---|---|---|---|---|---|---|---|
| harrow_smg | SMG-M32 | https://sketchfab.com/3d-models/smg-m32-3a5f98f75e804e5888379cbe640cc883 | Frostoise | CC BY 4.0 | 4,399 | 86315399478693 | IN GAME |  |
| bastion_ar | AR-181 | https://sketchfab.com/3d-models/ar-181-f32fe06215434fb2a159d29343079a1e | Frostoise | CC BY 4.0 | 4,584 | 81411866016150 | IN GAME |  |
| gravel_12 | Remington 870 (PBR\|GR) | https://sketchfab.com/3d-models/remington-870-pbrgr-26e37df4c38c4e8a9da8adeb4b66bff6 | tris09 | CC BY 4.0 | 4,391 | 114674729484657 | IN GAME | Real gun name in the source title only; game name Gravel 12. flip = true. |
| hushline_pdw | Low-Poly AS "Val" | https://sketchfab.com/3d-models/low-poly-as-val-2b8cda7a787d4c2ca8ea51f9baa4a1ec | notcplkerry | CC BY 4.0 | 6,363 | 112439411722025 | IN GAME | No textures in the file: tinted dark by IMPORT_TINT. flip = true. |
| ridgeback_ar | Low-Poly FN FAL | https://sketchfab.com/3d-models/low-poly-fn-fal-c737946bdccf4441b558b97ede5d0e3b | TastyTony | CC BY 4.0 | 7,190 | 133757841950955 | IN GAME | Replaces an on-disk file of unknown source (a WW2 SMG, moved to `_REJECTED`). No textures in the file: tinted dark. flip = true. First upload 125431830142176 is unused (same meshes). |
| ember_38 | GameReady: Colt Python Revolver | https://sketchfab.com/3d-models/gameready-colt-python-revolver-3def6e3980e64dfa832f298004ce1b94 | HYQQM | CC BY 4.0 | 7,986 | 90106725419234 | IN GAME | Starter revolver (owner 2026-12-04). Display name in game: Ember .38 (no real gun names). Cylinder = Magazine, hammer = Bolt. Textures failed on upload: SurfaceAppearance removed, tinted gunmetal. flip = true. |
| slash_knife | Combat Knife | https://sketchfab.com/3d-models/combat-knife-48e00da7aeb94530a5d0e0c3d58ca274 | San.Dro (OverLord) | CC BY 4.0 | 1,200 | 103814005820733 | REPLACED 2026-12-06 | Quick knife (melee key H, owner 2026-12-05). Moderation Approved 2026-12-05. SurfaceAppearance removed and tinted in MeleeController. |
| frag_grenade | M67 Fragmentation Grenade | https://sketchfab.com/3d-models/m67-fragmentation-grenade-05e2a29118c3408eaa574bcec6997aba | Vextin | CC BY 4.0 | 1,610 | 75757464894021 | REPLACED 2026-12-06 | Frag grenade, first person + thrown (owner 2026-12-05). Moderation Approved 2026-12-05. In game called "Frag" (no real model name). Pin ring is a separate code part. |
| wasp_mp | Machine Pistol MAC-11 | https://sketchfab.com/3d-models/machine-pistol-mac-11-59b6839f305f44c5a9bc5c2762e7be93 | kutejnikov | CC BY 4.0 | 3,634 | 91228148302588 | IN GAME | Replaces the on-disk file, which was a byte-identical copy of the old ridgeback_ar. Tinted dark. |
| quartet_sg | Double Barrel Shotgun | https://sketchfab.com/3d-models/double-barrel-shotgun-04741a40f2224cffafc343b0236d5bbe | Pepego | CC BY 4.0 | 4,982 | 105662605350448 | IN GAME | flip = true. |
| sunder_rl | RPG 7 ( Free Model ) | https://sketchfab.com/3d-models/rpg-7-free-model-99c0af8a1803490a86edc48cd3bfc700 | javadbayat | CC BY 4.0 | 13,623 | 76902454889843 | IN GAME | Spare rocket part dropped (IMPORT_DROP). |
| nightcleaver | Katana (*FREE*) | https://sketchfab.com/3d-models/katana-free-5d51e5d1ce734d75aa7522dad6351935 | Kimblyy | CC BY 4.0 | 5,748 | 139300556948299 | IN GAME | File has two katanas; one dropped (IMPORT_DROP). The "Katanas" pick by Andrewlxlxl99 was rejected (display set, material named after a commercial game). |
| lumen_lance | Sci Fi Assault rifle laser blaster | https://sketchfab.com/3d-models/sci-fi-assault-rifle-laser-blaster-f730872e1ee843e9a3934e9e3f6719c0 | Artem.Goyko | CC BY 4.0 | 9,526 | 73928306953246 | IN GAME |  |
| slash_knife (v2) | Fighting Ka-Bar knifes | https://sketchfab.com/3d-models/b3c3a8c7c28349268f6631567cf01d8a | vitvitskyi | CC BY 4.0 | 16,454 (3 knives, 1 kept) | 71883857637549 | IN GAME | 2026-12-06, owner: old knife looked poor. Only part Object_22 is used (MeleeConfig.KNIFE_KEEP), textures kept. Approved. |
| frag_grenade (v2) | M69 Frag Grenade | https://sketchfab.com/3d-models/e94d90f68bdb4fd68d7a0aac6d9c5dd0 | Riley Lewand | CC BY 4.0 | 5,516 | 120604977917931 | IN GAME | 2026-12-06, owner: grenade showed no model. Approved. |
| cinder_p9 | Pistol 9mm - semi auto | https://sketchfab.com/3d-models/7d363c3cf2f74a9a9fb0cab9874898eb | Hitansh 3D | CC BY 4.0 | 18,038 | 89351128533526 | IN GAME | 2026-12-06. flip = true; loose rounds dropped; slide = Bolt, magazine named. Check the textures for a maker logo (rule: no real brands). |
| bulwark_lmg | Low-Poly M249 SAW | https://sketchfab.com/3d-models/76011c365636451c90a8e3a46c2d8ca5 | TastyTony | CC BY 4.0 | 12,281 | 107867206076136 | IN GAME | 2026-12-06. flip = true, no texture in file: tinted dark. |
| warden_dmr | Low-Poly SR-25 | https://sketchfab.com/3d-models/81976c51d61543a288cf135fd7485951 | TastyTony | CC BY 4.0 | 13,760 | 100999702383887 | IN GAME | 2026-12-06. flip = true, no texture in file: tinted dark. |
| thresher_rx | Minigun M-134 | https://sketchfab.com/3d-models/2961cd5d09844921b045761108956470 | Nik Vega | CC BY 4.0 | 32,202 | 70993893147517 | IN GAME | 2026-12-06. Also the Grinder power-up gun. One mesh, uploaded and Approved despite >20k tris. |
| arc_caster | Electric Rifle | https://sketchfab.com/3d-models/1a940582312e41cdadca0fbe948da754 | Jerd | CC BY 4.0 | 7,448 | 96088944624429 | IN GAME | 2026-12-06 wonder weapon (owner: "have no model"). Made in Asset Forge; has a skeleton (Stock / Slide bones), not used. Approved. |
| bone_lance | Bio-Raygun | https://sketchfab.com/3d-models/acf2437fecd4414b926599ec2197f908 | 3D_Kalakar | CC BY 4.0 | 10,444 | 96226119318317 | IN GAME | 2026-12-06 wonder weapon. Organic, blood-stained sci-fi blaster; textures checked, no logos. Approved. |
| isotope_launcher | Makeshift Metal Plasma Launcher | https://sketchfab.com/3d-models/3ced1dd99efa478f8cf59539df89bddc | ChampComputings | CC BY 4.0 | 13,684 | 123073741088576 | IN GAME | 2026-12-06 wonder weapon. Texture has a generic machine-safety warning sticker (hand in gears), no brand. Approved. |

## 7. TO DOWNLOAD BY OWNER (Freesound, login needed for originals)

The licence on each page was checked on 2026-12-02 (also listed in `licences/freesound_TO_DOWNLOAD_BY_OWNER.txt`). Download
the original, save it under `sounds/freesound_<user>_<id>/`, then change the Status here.

| Key | Source URL | Author | Licence | Credit text | Status | Notes |
|---|---|---|---|---|---|---|
| shell_brass | https://freesound.org/people/GrayJoy/sounds/210102/ | GrayJoy | CC0 | — | TO DOWNLOAD BY OWNER | Brass casings on concrete, several takes (14 s); cut them. |
| shell_shotgun | https://freesound.org/people/Metrolynn/sounds/620929/ | Metrolynn | CC0 | — | TO DOWNLOAD BY OWNER | 2 shotgun shells on wood, 2.3 s. |
| shell_shotgun (alt) | https://freesound.org/people/JohnDelayniKIng/sounds/147261/ | JohnDelayniKIng | CC0 | — | TO DOWNLOAD BY OWNER | 32 s AIFF of many drops; cut. Convert AIFF to WAV/OGG first (Roblox does not take AIFF). |
| weapon_raise | https://freesound.org/people/nioczkus/sounds/377145/ | nioczkus | CC0 | — | TO DOWNLOAD BY OWNER | Pistol draw/unholster. |
| *.fire_tail | https://freesound.org/people/moosegravy/sounds/435407/ | moosegravy | CC0 | — | TO DOWNLOAD BY OWNER | Real distant shots with wind, 13 s. |
| *.fire_tail (alt) | https://freesound.org/people/straget/sounds/404816/ | straget | CC0 | — | TO DOWNLOAD BY OWNER | Field recording, 2.8 s, natural reflections. |
| *.fire_tail (alt) | https://freesound.org/people/adrilahan/sounds/337240/ | adrilahan | CC0 | — | TO DOWNLOAD BY OWNER | Synthesised distant report, 2 s. |
| *.fire_tail (alt) | https://freesound.org/people/okieactor/sounds/415912/ | okieactor | CC0 | — | TO DOWNLOAD BY OWNER | Layered shot with a long tail (96 kHz: resample to 48 kHz or lower). |
| lmg.fire_tail | https://freesound.org/people/SamsterBirdies/sounds/377245/ | SamsterBirdies | CC0 | — | TO DOWNLOAD BY OWNER | Distant automatic fire. |
| *.fire_tail (CC-BY) | https://freesound.org/people/InspectorJ/sounds/417345/ | InspectorJ | CC-BY 4.0 | "Gunshot, Distant, A.wav by InspectorJ (www.jshaw.co.uk) of Freesound.org, CC BY 4.0" | TO DOWNLOAD BY OWNER | Best echo tail (4.8 s). Credit required. |
| all classes (big library) | https://opengameart.org/content/the-free-firearm-sound-library | Still North Media (uploaded by bart) | CC0 | — | TO DOWNLOAD BY OWNER | 194 MB .7z, over the 150 MB limit. 22 real firearms, close and mid distance: the best realistic source. The filenames carry real gun names: rename them on upload. |

## How to import into Roblox

### Audio [ROBLOX]
Source: Roblox Creator Hub, "Audio assets", https://create.roblox.com/docs/audio/assets (read 2026-12-02).
1. **Prepare**: cut and trim in Audacity (or ffmpeg). Export **.ogg or .wav**, mono for 3D sounds, **≤ 48 kHz** sample rate.
   Rename the file to its key (e.g. `rifle_fire_close.ogg`). No brand or gun-model names in the asset name.
2. **Limits**: each file must be a single track in .mp3/.ogg/.wav/.flac, **under 20 MB and under 7 minutes**, sample rate
   ≤ 48 kHz, mono or stereo (or 3.0 / 5.1). Monthly quota: **100 audio imports per 30 days for unverified accounts, 2,000 for
   ID-verified accounts.** You must have the legal right to the audio. Every upload is moderated before it can be reused.
3. **Upload**: Studio → View → **Asset Manager** → **Import** (several files can be selected at once). Alternatives are the
   Creator Dashboard and the Open Cloud API. Wait for the green check.
4. Imported audio is **private** by default. If the place belongs to a group, grant the experience permission to use it.
5. Right-click the asset → **Copy Asset ID**, then paste `rbxassetid://<id>` under the **matching key** in
   `implementation/shared/SoundConfig.luau`.

### Models [ROBLOX]
Sources: "3D Importer", https://create.roblox.com/docs/art/modeling/3d-importer ; "Mesh specifications",
https://create.roblox.com/docs/art/modeling/specifications (read 2026-12-02).
1. `.blend`-only assets: open them in Blender **with Python script auto-run turned off** (Preferences → Save & Load), then
   File → Export → FBX (or glTF). Apply transforms first. Delete anything you do not need.
2. Studio → **File → Import 3D** (accepts .fbx, .obj, .gltf/.glb). Settings to check:
   - **Rig Type**: R15 for player characters (the Rig Scale option appears only for R15), Custom for a non-R15 rig, No Rig
     for guns.
   - **Scale Unit**: match the source (most of these packs are metres; Kenney/Quaternius often need scaling, so check the size).
   - World Forward/Up if the model imports rotated. **Merge Meshes** for single-piece guns (keep separate parts when the
     magazine or bolt must move).
3. Limits: **one mesh can have at most 20,000 triangles; a vertex can be influenced by at most 4 bones.**
4. Characters that are not R15 (Quaternius, Kenney): use **Avatar tab → Avatar Setup** (auto-setup) on the imported mesh to
   get an R15 rig, or re-rig in Blender to the R15 bone names. Then follow `content/character-import.md` (part names, height
   about 5.2 studs, `ServerStorage/SoBCharacters`).
5. Remove any scripts that come with an imported model. Name the model after its key and paste its asset id into the
   **matching key** in the character/weapon config files.

## Credits

Every CC-BY asset that ends up **in the game** must be credited in the in-game credits screen (and the game description is
recommended). Remove lines for assets you do not use. CC0 assets need no credit. Kenney and Quaternius ask for optional
thanks: "Kenney (www.kenney.nl)", "Quaternius (quaternius.com)".

- "Pistol, rifle, shotgun and chaingun shots; weapon clicks; human and monster pain/death sounds" by Michel Baradari (apollo-music.de), licensed CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/), via OpenGameArt.org (qubodup).
- "Shotgun sounds" (shotgun, 10 gauge, chambering, dry fire, ejecting magazine, pop clip in, pump) by Mike Koenig (soundbible.com), licensed CC BY 3.0, via OpenGameArt.org (qubodup).
- "Gunshots" by dklon, licensed CC BY 3.0, via OpenGameArt.org.
- "Light Machine Gun" by KuraiWolf, licensed CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/), via OpenGameArt.org.
- "Gunshot Sounds" by Vincent Sevedge (Tabasco), licensed CC BY 3.0, via OpenGameArt.org.
- "6 Zombie Sounds" by ChibiBagu, licensed CC BY 3.0, via OpenGameArt.org.
- "Day 1 cinematic transition sound" by copyc4t, licensed CC BY 3.0, via OpenGameArt.org.
- "Horror Sound Effects Library" by Little Robot Sound Factory (www.littlerobotsoundfactory.com), licensed CC BY 3.0, via OpenGameArt.org.
- "RPG Launcher" by austincford, licensed CC BY 3.0, via Poly Pizza (https://poly.pizza/m/2qqg9SbrsZ).
- (Sketchfab picks, only those downloaded and used) use the exact credit lines in section 6b: "<title>" by <author>, licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/), with the model URL.
- (only if downloaded and used) "Gunshot, Distant, A.wav" by InspectorJ (www.jshaw.co.uk) of Freesound.org, licensed CC BY 4.0.

- Weapon models via Sketchfab, all licensed CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/): "SMG-M32" by Frostoise (https://sketchfab.com/3d-models/smg-m32-3a5f98f75e804e5888379cbe640cc883); "AR-181" by Frostoise (https://sketchfab.com/3d-models/ar-181-f32fe06215434fb2a159d29343079a1e); "Remington 870 (PBR|GR)" by tris09 (https://sketchfab.com/3d-models/remington-870-pbrgr-26e37df4c38c4e8a9da8adeb4b66bff6); "Low-Poly AS "Val"" by notcplkerry (https://sketchfab.com/3d-models/low-poly-as-val-2b8cda7a787d4c2ca8ea51f9baa4a1ec); "Low-Poly FN FAL" by TastyTony (https://sketchfab.com/3d-models/low-poly-fn-fal-c737946bdccf4441b558b97ede5d0e3b); "Machine Pistol MAC-11" by kutejnikov (https://sketchfab.com/3d-models/machine-pistol-mac-11-59b6839f305f44c5a9bc5c2762e7be93); "Double Barrel Shotgun" by Pepego (https://sketchfab.com/3d-models/double-barrel-shotgun-04741a40f2224cffafc343b0236d5bbe); "RPG 7 ( Free Model )" by javadbayat (https://sketchfab.com/3d-models/rpg-7-free-model-99c0af8a1803490a86edc48cd3bfc700); "Katana (*FREE*)" by Kimblyy (https://sketchfab.com/3d-models/katana-free-5d51e5d1ce734d75aa7522dad6351935); "GameReady: Colt Python Revolver" by HYQQM, CC BY 4.0; "Sci Fi Assault rifle laser blaster" by Artem.Goyko (https://sketchfab.com/3d-models/sci-fi-assault-rifle-laser-blaster-f730872e1ee843e9a3934e9e3f6719c0); "Electric Rifle" by Jerd (https://sketchfab.com/3d-models/1a940582312e41cdadca0fbe948da754); "Bio-Raygun" by 3D_Kalakar (https://sketchfab.com/3d-models/acf2437fecd4414b926599ec2197f908); "Makeshift Metal Plasma Launcher" by ChampComputings (https://sketchfab.com/3d-models/3ced1dd99efa478f8cf59539df89bddc).
- Elemental camo pieces via Sketchfab, all licensed CC BY 4.0: "FireBall" by tamminen (https://sketchfab.com/3d-models/1db91a370a33485dac4a764ea8eb91b9); "CC0 - Drops" by plaggy (https://sketchfab.com/3d-models/f8f24228aebf41f297c878ad82ea7db0); "Enchanted Crystal" by TheTallOne (https://sketchfab.com/3d-models/6b01945a041d4ed3b80e14274f0e68c9); "3 Pack of Storm Lightning" by incg5764 (https://sketchfab.com/3d-models/8acf90c132754b6bb9ab2b60ebd9465f).
- Soul Seals items via Sketchfab, all licensed CC BY 4.0: "Vintage Kerosene Lantern" by mana5677 (https://sketchfab.com/3d-models/daf80f9b7af547d0b5a78f3f8e6e7ff1); "Anatomical Heart 3d Model" by marminap (https://sketchfab.com/3d-models/5f8489ac97bd4145a37e53d3984bc378); "Cemetery baby with white pupils of terror" by knowmatt (https://sketchfab.com/3d-models/5ab78cf5f5864a32b5c9bf7c370b4e69); "Voodoo doll" by AnnaZangieva (https://sketchfab.com/3d-models/a0e7fa322fac48f9b333234b8ccf433b); "Cursed Skull" by Nickjjscott (https://sketchfab.com/3d-models/39dab1f41dd54b95a3a7da715e86285e).
- Satan's Blood kit and zombie ribs via Sketchfab, all licensed CC BY 4.0, modified: "ONI" by juanjose34251 (https://sketchfab.com/3d-models/074f012279f946a5a8144878d4a0e601); "Demon Mask" by silentegor (https://sketchfab.com/3d-models/e8f1ddf1cd344a50bdb4a30beaff8333); "Red Vile Hatred eyeball - blender file" by ewapodermanska (https://sketchfab.com/3d-models/240ed45f64ca43bf9bf0d700d365a013); "Rib-cage bones low poly prop" by Eirik_Sundby (https://sketchfab.com/3d-models/0390dbf638c94cefa14b2d608b015e48).

## Licence doubts (owner to decide)

1. **Tabasco "Gunshot Sounds"**: the OGA page says CC0, but the `creativecommons.txt` inside the zip says CC-BY 3.0 (c) 2009 Vincent
   Sevedge. Treated as CC-BY 3.0 and credited.
2. **Mike Koenig shotgun set**: the OGA uploader says CC-BY 3.0 from soundbible.com. The soundbible pages themselves were not
   re-checked. Some soundbible items use other licences, so verify one page if you keep these.
3. **erik90mx modern soldier**: CC0 as listed on OGA, re-hosted from BlendSwap. The original BlendSwap licence was not checked.
4. Several **source filenames** contain real firearm model names (sks, mosin, cz, 22 Magnum). Rename them on upload; no
   names should appear in-game.

## 6e. Camo textures (our own art, 2026-12-06)

The 58 images in `content/camos/png/` (made by `content/camos/tools/gen_camos.py`, original procedural art, no licence
needed) were uploaded on 2026-12-06 through Open Cloud as **Image** assets (direct texture ids, no Decal lookup needed).
All 58 moderation **Approved** the same day. Ids are in `implementation/shared/CamoTextures.luau` (`IDS`, index = file
number). Status: IN GAME.

## 6f. Soul Seals items (Sketchfab, 2026-12-06)

Shown on the soul room altar (`SoulSealsConfig.ITEM_ASSETS`), scaled to 2.2 studs. Files and licence notes in
`Stains-of-blood-assets/import/soul_items/<key>/`.

| Key | Title | Source | Author | Licence | Tris | Asset id | Status | Notes |
|---|---|---|---|---|---|---|---|---|
| drowned_lantern | Vintage Kerosene Lantern | https://sketchfab.com/3d-models/daf80f9b7af547d0b5a78f3f8e6e7ff1 | mana5677 | CC BY 4.0 | 3,782 | 132888851705393 | IN GAME | 2026-12-06 Soul Seals item (D-114). Approved. |
| wrath_heart | Anatomical Heart 3d Model | https://sketchfab.com/3d-models/5f8489ac97bd4145a37e53d3984bc378 | marminap | CC BY 4.0 | 4,773 | 90306720755777 | IN GAME | 2026-12-06 Soul Seals item (D-114). Approved. |
| cradle_child | Cemetery baby with white pupils of terror | https://sketchfab.com/3d-models/5ab78cf5f5864a32b5c9bf7c370b4e69 | knowmatt | CC BY 4.0 | 14,648 | 102035204640150 | IN GAME | 2026-12-06 Soul Seals item (D-114). Approved. |
| hex_doll | Voodoo doll | https://sketchfab.com/3d-models/a0e7fa322fac48f9b333234b8ccf433b | AnnaZangieva | CC BY 4.0 | 5,546 | 106709805185849 | IN GAME | 2026-12-06 Soul Seals item (D-114). Approved. |
| void_skull | Cursed Skull | https://sketchfab.com/3d-models/39dab1f41dd54b95a3a7da715e86285e | Nickjjscott | CC BY 4.0 | 1,714 | 101266657534243 | IN GAME | 2026-12-06 Soul Seals item (D-114). Approved. |

## 6g. Elemental camo pieces (Sketchfab, 2026-12-06)

The 3D piece that floats beside a gun wearing an elemental camo (`CamoConfig.ELEMENT_MODELS`, loaded by CamoService into
`ReplicatedStorage.CamoElementModels`, coloured in code because the textures do not come through the import). The
Event Horizon black hole is built from parts in code (no asset). Files and licence notes in
`Stains-of-blood-assets/import/camo_fx/<key>/`.

| Key | Title | Source | Author | Licence | Tris | Asset id | Status | Notes |
|---|---|---|---|---|---|---|---|---|
| fire_orb | FireBall | https://sketchfab.com/3d-models/1db91a370a33485dac4a764ea8eb91b9 | tamminen | CC BY 4.0 | 11,904 | 86873221532863 | IN GAME | Fire Heart camo. Approved. |
| water_drop | CC0 - Drops | https://sketchfab.com/3d-models/f8f24228aebf41f297c878ad82ea7db0 | plaggy | CC BY 4.0 (Sketchfab label) | 960 | 103394013953717 | IN GAME | Deep Tide camo. Approved. |
| light_crystal | Enchanted Crystal | https://sketchfab.com/3d-models/6b01945a041d4ed3b80e14274f0e68c9 | TheTallOne | CC BY 4.0 | 336 | 80921931041838 | IN GAME | Radiance camo. Approved. |
| storm_bolt | 3 Pack of Storm Lightning | https://sketchfab.com/3d-models/8acf90c132754b6bb9ab2b60ebd9465f | incg5764 | CC BY 4.0 | 1,347 | 95684403584852 | IN GAME | Thunderhead camo. Approved. |

## 6h. Attachment models (Sketchfab, 2026-12-07, D-122)

Real meshes for the gun attachments (`implementation/shared/AttachmentModels.luau`, loaded by WeaponAssetLoader into
`ReplicatedStorage.SoBAttachments`, cut into pieces / turned / scaled / tinted in `WeaponKits.addVisuals`). Brand names in
the source titles are not used in game (our own attachment names). Files and licence notes in
`Stains-of-blood-assets/import/attachments/att_<key>/`. Bipod, weapon lights and drum magazine are still built from parts.

| Key | Title | Source | Author | Licence | Asset id | Status | Used for |
|---|---|---|---|---|---|---|---|
| reddot | Generic Red Dot Scope / Rifle Attachment Lowpoly | https://sketchfab.com/3d-models/generic-red-dot-scope-rifle-attachment-lowpoly-8bf2794c30d04fa0aed1e3df92cd8a9e | valterjherson1 | CC BY 4.0 | 97802025379476 | IN GAME | Pinpoint, Ember Dot, Flip Glass. Approved. Textures + maker decals removed, tinted in code. |
| holo | Holo-Sight | https://sketchfab.com/3d-models/holo-sight-9b4360b9c4464025997fda2be3eda965 | golovstepa | CC BY 4.0 | 122852841880582 | IN GAME | Holo Cross. Approved. Textures + maker decals removed, tinted in code. |
| combat_scope | Low-Poly ACOG scope & RMR reflex sight | https://sketchfab.com/3d-models/low-poly-trijicon-acog-scope-rmr-reflex-sight-bdc3487c2b5b40148347e1f68c2f1c86 | notcplkerry | CC BY 4.0 | 86694053089298 | IN GAME | Hunter Sight, Ghost Ring (mini reflex), Ironwork (both). Approved. Textures + maker decals removed, tinted in code. |
| long_scope | PSO-1 Sniper Scope Lowpoly Gameready | https://sketchfab.com/3d-models/pso-1-1-sniper-scope-lowpoly-gameready-423a3bd9e2344f26b3aff82e0ae185d7 | valterjherson1 | CC BY 4.0 | 82959697794495 | IN GAME | Long Glass, Cold Eye, Gallows Glass, Grave Glass. Approved. Textures + maker decals removed, tinted in code. |
| silencers | Silencers Pack 1 | https://sketchfab.com/3d-models/silencers-pack-1-e96a019757a6440390edfef888f0867e | pedrobelthori | CC BY 4.0 | 133471791977642 | IN GAME | Hush Can, Long Can. Approved. Textures + maker decals removed, tinted in code. |
| muzzles | low-poly Muzzle Device Set | https://sketchfab.com/3d-models/low-poly-muzzle-device-set-07f62ec5ca604446848d1a0238b11f1d | DU1701 | CC BY 4.0 | 115651889934592 | IN GAME | Flash Cage, Ash Hood, Wide Choke, Choke, Iron Brake, Thunder Port. Approved. Textures + maker decals removed, tinted in code. |
| minilaser | Mini Laser Sight Attachment | https://sketchfab.com/3d-models/sightmark-lopro-mini-laser-sight-attachment-817813c5c67a4cf8ba5d5f9c313d1eda | valterjherson1 | CC BY 4.0 | 105951702380919 | IN GAME | Laser Dot, Twin Laser. Approved. Textures + maker decals removed, tinted in code. |
| taclaser | Tactical Laser Gun Sight | https://sketchfab.com/3d-models/tactical-laser-gun-sight-0cebcf0fbe494b849f8502929b115b69 | trolosqlfod | CC BY 4.0 | 87552217253359 | IN GAME | Steady Beam, Twin Laser. Approved. Textures + maker decals removed, tinted in code. |
| grips | Low-Poly AK grips | https://sketchfab.com/3d-models/low-poly-ak-grips-044c2b403fc341738b5af9f3b90fefc9 | notcplkerry | CC BY 4.0 | 79853081977555 | IN GAME | Fore / Snap / Stub grip, Hand Stop. Approved. Textures + maker decals removed, tinted in code. |
| angled_grip | Low-Poly angled foregrip | https://sketchfab.com/3d-models/low-poly-magpul-afg-a92a52cbb5854f7c8e33507f579073f7 | notcplkerry | CC BY 4.0 | 117670614398290 | IN GAME | Angled Grip. Approved. Textures + maker decals removed, tinted in code. |
| bayonet | M9 Bayonet knife | https://sketchfab.com/3d-models/m9-bayonet-knife-eb61a59f65e449d2a2eabbaef76a4a43 | michaelkarel | CC BY 4.0 | 87089145024806 | IN GAME | Gutting Blade (bayonet). Approved. Textures + maker decals removed, tinted in code. |

## 8. Sound effects from Roblox's licensed library (2026-12-06)

All game sound ids (SoundConfig, MenuConfig, MovementConfig, AdrenalineConfig, PhoneConfig, ZombieFxConfig) are Creator
Store audio uploaded by **ProSoundEffects** (user 7462895450), Roblox's licensed partner library, free to use in any Roblox
experience; no upload, no credit needed. Footsteps and landing use Roblox built-in `rbxasset://sounds/...`. Each pick was
measured in Studio (PlaybackLoudness: one clean burst, attack time, length); silent starts are skipped with
`SoundConfig.START`. Status: IN GAME, owner listen-check pending.

Added for D-137 (same library and licence terms as above, not separately re-checked): 9116335315 (LMG / turret shot),
9125989548 (Blood Gate), 9120710896 (Bone Spring). Added for D-138: music track 1837247508 (Adrenaline Rush, secret song).

D-140 cutscene foley (`implementation/shared/FoleyConfig.luau`), all ProSoundEffects via Creator Store, same licence: 9112780462, 9112764040, 9112795583, 9112775901, 9112839511, 9112839913, 9126201570, 9118686201, 9118687051, 9118687058, 9120880067, 9113480915, 9113481839, 9113823745, 9113824230, 9113822958, 9114029789, 9114029889, 9125572450, 9125572759, 9114725075, 9113823418, 9113980319, 9116303194, 9117306635, 9119661709, 9119558965, 9119560180, 9120018172, 9120018216. Spoken lines are live Roblox text-to-speech (nothing uploaded).

## Music and cinematic sounds (D-131, 2026-12-10)

All from Roblox's licensed Creator Store audio library, usable in any Roblox experience. Ids in `MusicConfig`.

| Use | Asset id | Track | Publisher |
|---|---|---|---|
| menu, calm | 139743346356072 | Forgotten Crypt Ambient | DistroKid |
| dread | 1835336655 | Death Toll No Church Bell | APM Music |
| hunt | 1835248722 | Stalking the Prey | APM Music |
| boss | 1838626086 | Hell Ride | APM Music |
| escape | 1842754581 | Enemy Escape | APM Music |
| sad | 9042833937 | When I Am Laid in Earth | APM Music |
| hope | 9042589035 | Summer Dawn | APM Music |
| bell, boom, sting, whisper, riser, roar, slam | see `MusicConfig.SFX` | sound effects | APM / Pro Sound Effects |

## 6k. Satan's Blood kit and zombie ribs (Sketchfab, 2026-12-11, D-140)

Files and licence notes in `Stains-of-blood-assets/import/satans_blood/` and `import/zombie_ribs/`. The first three are one Model
(asset 73804959714745); their changed textures are Image assets 127746461768477 (head), 78038396629961 (teeth),
127825308115608 (skull), 77349181846738 (iris). The skin's own texture (93127474583919, `content/camos/png/65_satans_blood.png`)
is our procedural art. All Approved.

| Key | Title | Source | Author | Licence | Asset id | Status | Notes |
|---|---|---|---|---|---|---|---|
| devil head, fangs, eyes | ONI | https://sketchfab.com/3d-models/074f012279f946a5a8144878d4a0e601 | juanjose34251 | CC BY 4.0 | 73804959714745 | IN GAME | Satan's Blood: the head on the gun and the kill ghost. Neck cut off, teeth merged, recoloured blood red. |
| horned skull | Demon Mask | https://sketchfab.com/3d-models/e8f1ddf1cd344a50bdb4a30beaff8333 | silentegor | CC BY 4.0 | 73804959714745 | IN GAME | Satan's Blood: the muzzle skull. Blood stains added to the texture. |
| blood eye | Red Vile Hatred eyeball - blender file | https://sketchfab.com/3d-models/240ed45f64ca43bf9bf0d700d365a013 | ewapodermanska | CC BY 4.0 | 73804959714745 | IN GAME | Satan's Blood: the eye on the scope (iris only, brightened). |
| zombie ribs | Rib-cage bones low poly prop | https://sketchfab.com/3d-models/0390dbf638c94cefa14b2d608b015e48 | Eirik_Sundby | CC BY 4.0 | 110871136866169 | IN GAME | exposed ribs on some zombies, coloured in code. |
