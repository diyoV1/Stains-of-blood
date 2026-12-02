# Autonomous run report — 2026-12-02

The owner was away. All 8 items were worked on; everything is committed locally (no push). **Nothing was run in Roblox
Studio** (no Studio on this machine session): every result below is checked only by unit tests (358 pass; 1 failure is
the owner's own local debug flag in `MovementConfig.luau`), Selene (0 warnings), StyLua, Rojo builds of both maps, the
offline marker validator (both maps OK) and the BO3 reference model (all cross-checks pass).

## What was done

| # | Item | Result | Commit | Decision |
|---|---|---|---|---|
| 1 | Invisible zombies | Root cause not reproducible offline → fixed every candidate + debug counter (F7 / `/zombies`) | d37f882 | D-031 |
| 2 | Bigger zombies, hitboxes, no standing on zombies | Scale 1.18, 6 hitboxes, `ZombieHeads` collision group, push-off, no mantling onto zombies | d37f882 | D-032 |
| 3 | Realistic character | `CharacterService`: placeholder survivor body now, imported R15 model / viewmodel arms when present; import steps | ff0c4e7 | D-033 |
| 4 | 7 weapons | Pistol, SMG, AR, **shotgun (pellets)**, **LMG**, marksman, **rotary heavy (spin-up)**; original makers + SVG logos; balance table; `SoundConfig` wiring | 836fe8a | D-034 |
| 5 | UI overhaul | Vitals HUD, game-over screen, downed screen, maker on gun panel, radiation menu accent, settings (graphics, blood, sensitivity, FOV, hit-stop) | c92e2d6 | D-036 |
| 6 | Zone-7 | All 7 zones greyboxed (pond, turbine, control/power, core), detail + lighting pass, 708 parts / 56 lights, hero-asset list | 4659d47 | D-035 |
| 7 | Roadmap | `project-management/next-10-steps.md` | a50a68b | — |
| 8 | Combat feel | Gun audio system, surface impacts, fading holes, flinch/head-snap/stagger/limp/knockback, blood within the Moderate label, screen splatter, kill sounds + hit-stop | 836fe8a + f8f426f | D-038 |
| — | Assets | 47 free packs (CC0 / CC-BY) downloaded to `D:\Stains-of-blood-assets\`, all in `content/asset-register.md` | d2f4015 | D-037 |

Commits: d37f882 · ff0c4e7 · 836fe8a · 4659d47 · c92e2d6 · d2f4015 · f8f426f · a50a68b.

## What failed / is incomplete

- **No Studio verification of anything.** Biggest unknowns: `Model:ScaleTo` on the zombie rig, R6 joint axes for limp and
  knockback, the push-off feel (Humanoid may fight the velocity), `LoadCharacterWithHumanoidDescription` scales.
- **Item 1 cause unknown.** The fixes cover: client hiding stuck after pool reuse, missed replication events, streaming
  (zombies now `Persistent`), and template look resets. The F7 counter will name the real cause if it remains.
- **Item 3:** no realistic model is in the game yet. The free CC0 characters found are stylised (Quaternius / Kenney).
  Realistic ones need a Sketchfab login (listed TO DOWNLOAD BY OWNER).
- **Items 4 + 8 audio:** every sound id is empty. Sounds must be uploaded by you (Roblox account needed). The best
  realistic gun library (CC0, 194 MB) exceeded the 150 MB download cap; it is listed for you.
- **Thresher RX** is "box only", but no box service exists → reachable only on the test-arena debug slot WB-6 and
  Zone-7 WB-K1 (4000).
- **Settings are not saved** between sessions.
- **Mistake caught and fixed:** a commit briefly included your local `DEBUG_AUTOSTART_ROUND = true`. It was amended
  back to `false` in history; your working copy still has `true`. Your two local debug edits are still uncommitted.
- Assets follow-up: a CC-BY heavy launcher (Poly Pizza) was downloaded, and 10 CC-BY 4.0 guns were picked from your
  Sketchfab collection. They are **not downloaded** because Sketchfab needs a login. Steps are in `content/asset-register.md` §6b.

## Every AUTO-DECIDED choice (owner to review) — details in `project-management/decisions.md`

1. D-031: zombie models `ModelStreamingMode = Persistent`; debug counter Studio-only (`ZombieBodyConfig.DEBUG_COMMANDS_LIVE`).
2. D-032: zombie scale **1.18**; hitboxes 15–40 % larger than visible parts; heads + hitboxes don't collide with
   players; push-off 26 studs/s + 6 up, jump/crouch blocked 0.35 s; new hit location `legs` (limb multiplier).
3. D-033: everyone gets one survivor look (`CharacterConfig.MODE = "survivor"`; `"avatar"` restores Roblox avatars).
4. D-034: roster names/makers (Ashgrove Arms, Kestrel Defence Works, Ironmoor Ordnance, Red Vane Heavy Industries);
   all stats [ROBLOX] HYPOTHESIS; prices Harrow 1000, Gravel 1250, Bastion 1400, Warden 1500, Bulwark 2500, Thresher box;
   +10 points per damaging shotgun pellet; spin-up client-side only; Zone-7 P1 1250 / K1 4000 (map agent proposed
   1500 / 3000); test-arena WB-4..6 added.
5. D-035: Zone-7 layout deviations (PK-5 not placed, reactor shaft 36×52, BAR-R2 and some markers moved, static
   alarm lights, comma-list EnableFlags) — see `maps/chernobyl/plan.md` §13b / Revisions.
6. D-036: existing HUD extended (not rebuilt); sensitivity / FOV as preset buttons.
7. D-037: third-party CC0 / CC-BY assets allowed (amends D-016 "in-house only").
8. D-038: **content rating target = Moderate**: default blood "Reduced", heavy blood (pools) disabled by
   `FxSettings.HEAVY_BLOOD_ALLOWED = false`, no dismemberment; kill hit-stop 45 ms + 0.6° kick (toggle).

## Content rating (item 8)

Roblox's maturity labels (Creator Docs, checked 2026-12-02):
- Mild allows "heavy unrealistic blood".
- Moderate allows "light realistic blood" and moderate violence.
- Restricted is for "heavy realistic blood" and strong violence.
- The questionnaire defines heavy realistic blood as "pools of blood, gushing blood, and up-close blood spatter".
- "Realistic" blood means the same colour, shape and splatter properties as real blood.
- An experience that needs a rating and has none is restricted for all players.
- The DevForum (2024) adds that bodies collapsing or realistic blood at the wound already counts as Moderate violence.

→ Our ragdolls and dark-red blood put us at **Moderate**. The code keeps the "Full" setting inside "light" blood (no pools,
small splats). If you ever want Restricted (18+ verified only), flip `FxSettings.HEAVY_BLOOD_ALLOWED` and re-answer the
questionnaire. Third-party age-access details (e.g. Moderate reaching 9–15 "Select" accounts) were not confirmed on
Roblox's own pages; re-check before publishing.
Sources: [Content maturity](https://create.roblox.com/docs/production/promotion/content-maturity) ·
[Experience guidelines](https://create.roblox.com/docs/production/promotion/experience-guidelines) ·
[DevForum: Upcoming changes to experience guidelines](https://devforum.roblox.com/t/upcoming-changes-to-experience-guidelines/3070343)

## What you must do in Studio

**Build and open**
1. `rojo build maps/test-arena/game+test-arena.project.json -o test-arena.rbxlx` and
   `rojo build maps/chernobyl/game+chernobyl.project.json -o zone7.rbxlx`, open in Studio. Game Settings → Avatar → **R15**.

**Test arena checklist**
2. Press **F7** (or chat `/zombies`): "server alive" must equal "visible". A `<< MISMATCH` line tells you which cause:
   - hidden-by-fx → client hiding
   - missing parts → replication / streaming
3. Zombies: they look ~18 % bigger. Shoot heads / legs:
   - a headshot snaps the head back;
   - a leg hit makes that leg limp;
   - shotgun up close knocks the body back.

   Try to stand or jump on a zombie: you should slide off. Report if zombies get stuck in doors.
4. Guns: buy WB-1..WB-6 (WB-4 Gravel 12, WB-5 Bulwark LMG, WB-6 Thresher RX debug). Check:
   - shotgun pellet spread and pump timing;
   - rotary spin-up delay;
   - maker name on the gun panel.
5. Settings (main menu → Settings), changing each live:
   - Graphics, Blood & FX (Off / Reduced / Full), Sensitivity, Field of view, Kill hit-stop.
   - Blood Off = no blood at all.
6. Go down and let a round end; let everyone die → the game-over screen and countdown should appear.
7. You spawn as the placeholder survivor (olive jacket, R15 proportions).

**Zone-7 checklist**
8. Walk all 7 zones, buy D1–D8, turn on power (control room), check D8 needs power, check pond / turbine pathing.

**Imports (when ready)**
9. Sounds: pick files from `content/asset-register.md` (rename any with real gun names), upload them (Creator Hub
   limits are in the register), and paste the ids into `implementation/shared/SoundConfig.luau`.
10. Logos: upload `content/weapons/logos/*.svg` as PNG decals → `WeaponConfig.MAKERS[*].LOGO`.
11. Character: follow `content/character-import.md`.
12. Licence doubts to decide (register "Licence doubts"):
    - Tabasco gunshots (treated as CC-BY);
    - Mike Koenig shotgun set (CC-BY 3.0);
    - BlendSwap re-upload soldier.

**Local switches**
13. Your switches: `DEBUG_AUTOSTART_ROUND` (unused, can be reverted) and the `MovementConfig` debug flag (the 1 failing
    test) are still local edits.

Next steps: `project-management/next-10-steps.md`.
