# Work report — 2026-12-02 (asset drop + next steps)

What you asked: organise the assets you dropped, wire them into the game (a final boss, a rocket launcher with
explosions, rarity-based prices), and start on the next 5 steps of `next-10-steps.md`. Everything below is committed
locally (not pushed). **Nothing was run in Studio.** Checks done: 371 unit tests pass (the 1 failure is still your local
`MovementConfig` debug flag), Selene shows 0 warnings, both maps build with Rojo and pass the marker validator, and the
reference model passes.

## Done

| What | Result | Commit | Decision |
|---|---|---|---|
| Your asset drop | Moved out of the repo into `D:\Stains-of-blood-assets\inbox\` and unpacked. Each model checked in Blender: triangles, rig, animations. Heavy meshes reduced, `.blend` / `.dae` converted. Everything sorted into `import\` with a `LICENCE.txt` per item and registered (`content/asset-register.md` §6c). Import steps in `content/weapon-import.md`. | a87a852 | D-039 |
| Rarity prices | common 500 · uncommon 1000 · rare 1500 · epic 2500 · legendary = box only. Wall price comes from the tier. | a87a852 | D-039 |
| 7 new weapons | Wasp MP, Ridgeback AR, Hushline PDW (suppressed), Quartet (4-barrel shotgun), **Sunder RL** (the rocket flies, then explodes: 16-stud blast with falloff, walls block it, never hurts players), **Nightcleaver** (katana: hits up to 3 zombies in a swing, never reloads), **Lumen Lance** (laser, beam pierces 5 zombies, box only). 16 weapons in total. | a87a852 | D-039 |
| Imported models in game | Put a model in `ReplicatedStorage.SoBWeapons` and it replaces the built-in stand-in automatically (auto-fit). | a87a852 | D-039 |
| Final boss | **The Foreman**, round 25: big, red aura, health scales with player count. Ground slam with a red warning ring and knockback; enrages at half health. Boss health bar. Killing it shows the **victory screen** with a vote: keep going (endless rounds) or a new game. | a9de79b | D-040 |
| Step 4: Reliquary box | Random box on the map's box spots: rolls weighted by rarity, never gives a gun you already hold, only the buyer can take the gun, and the box sometimes moves (refunded). | 30d3ef9 | D-041 |
| Step 5: Blood Forge | Upgrades the gun you hold to "Bloodforged" (2x damage, bigger mag, red tracer and look). Needs power on Zone-7. Forged ammo is bought at the matching wall gun. | 30d3ef9 | D-041 |
| Step 2: Audio | 45 sound files picked and renamed after the slot their id goes into (`import\sounds\`, `MANIFEST.csv`). | (assets folder) | — |
| Test arena | New slots: WB-7..WB-13 (new guns), BOX-T1, FORGE-T1. | a87a852 | — |

## Not done / problems

- **The boss model you sent was not used.** It's "Humanity Reconstructed (Mir4)": a monster ripped from the commercial
  game MIR4. The CC-BY label on Sketchfab isn't valid for it. The boss uses a scaled-up zombie with a red aura instead.
  Send me a legal model and I'll fit it.
- **Licence unknown:** the laser gun and the animated zombie (I couldn't find their Sketchfab pages). The katana was
  matched by triangle count only. Send the links (UQ-032).
- **Nothing was uploaded to Roblox.** That needs your account (or an Open Cloud API key, see earlier).
- **Step 1 (Studio playtest)** is yours. **Step 3 (survivor model)**: no survivor model was in the drop.
- The box and the forge have no sounds wired yet (the slots exist in `SoundConfig.MISC`). Their BO3 rules aren't
  researched (UQ-031); all numbers are placeholders.
- Zombie model: converted (18k triangles, Mixamo walk), but it needs Avatar Setup to become a Roblox rig. That's
  next-10-steps item 8.

## Your choices this session

- Boss on round 25 as the final round, with a vote after winning.
- Sketchfab "Free Standard" models allowed: AK-74 → Ridgeback AR, MAC-10 → Wasp MP.

## Decisions I made (owner to review, details in `decisions.md`)

D-039 rocket: no self-damage · D-040 all boss numbers (health 40x a round-25 zombie, slam 70 damage, 16-stud radius,
the horde keeps spawning at 50 %) · D-041 box weights, move chance and forge stats.

## What to do in Studio

1. Build: `rojo build maps/test-arena/game+test-arena.project.json -o test-arena.rbxlx` and open it.
2. Test arena, yard north wall: buy WB-7..WB-12 and try each new weapon:
   - rocket: the blast hits a group, and walls protect zombies behind them;
   - katana: hold to keep swinging;
   - Quartet: four shots, then a reload.
3. Laser (WB-13, 4000): the green beam passes through a line of zombies.
4. BOX-T1 (west side of the yard, 950): spin, take the gun, roll 5+ times to see the box move.
5. FORGE-T1 (south side, 5000): forge your gun, check the red look and the doubled damage.
6. Boss: to test without playing 25 rounds, set `BossConfig.FINAL_ROUND = 2` temporarily. Check the slam ring and
   knockback, the boss bar, and the victory vote.
7. Import the models (`content/weapon-import.md`) and the sounds (`import\sounds\`, then send me the ids).
8. Report: whether imported guns face the right way (otherwise set `IMPORT_FIT` flip / roll), and whether the boss's
   arms go up during the windup (the shoulder axis is untested).
