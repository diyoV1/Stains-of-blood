# Attachments v2: 40–50 per gun + new gunsmith layout — proposal

Status: **APPROVED** 2026-12-07 (owner: "layout ok with it"; 40–50 per gun, 5 per gun, 8 slots as proposed). Owner request 2026-12-07: "change the layout of the attachments and
it's not that much of them, add more like 40-50 attachment per weapon". Builds on D-110 (weapon kits) and the
system attachments (Glide Stock, Punch Rounds…). Our own list, names and numbers [HYPOTHESIS]; the idea of a weapon kit
comes from BO3 [STOCK].

## Today

18 attachments in 6 slots (optic, muzzle, barrel, underbarrel, magazine, stock), max 3 per gun, unlocked by kills with
that gun, no 3D models on the gun (they only change numbers). Picked in GUNSMITH > ATTACHMENTS (a flat list).

## Proposal

1. **About 50 attachments, 8 slots**, so every gun sees **40–50** (a few are class-only: scopes for rifles, chokes for
   shotguns, drums for LMGs):

   | Slot | Count | Examples (names ours) |
   |---|---|---|
   | Optic | 8 | Pinpoint, Long Glass, Ghost Ring, Holo Cross, Twin Zoom, Hunter Sight, Ember Dot, Ironwork |
   | Muzzle | 7 | Hush Can, Flash Cage, Brake, Compensator, Choke (shotgun), Long Can, Thunder Port |
   | Barrel | 7 | Long Barrel, Short Barrel, Fluted, Heavy, Rifled, Ported, Bull Barrel |
   | Underbarrel | 7 | Foregrip, Angled Grip, Stub Grip, Bipod (LMG), Bayonet, Hand Stop, Grip Pod |
   | Laser | 5 | Red Laser, Steady Beam, Tac Light, Twin Laser, Blind Light |
   | Magazine | 7 | Fast Mag, Extended, Drum, Punch Rounds, Hollow Points, Incendiary, Light Mag |
   | Stock | 5 | Glide Stock, Padded, No Stock, Heavy Stock, Balanced |
   | Rear grip | 4 | Rubber Grip, Quickdraw, Stippled, Weighted |

2. **Every attachment is a trade-off** (better at one thing, worse at another), so 50 choices stay interesting and no
   single build wins. Unlocks spread from 10 to 2 500 kills with that gun → a long grind per gun.
3. **Up to 5 attachments per gun** (one per slot; today 3).
4. **Small 3D parts on the gun** for optic, muzzle, underbarrel, laser and magazine (built from parts, our own look),
   so a build is visible in your hands and to other players. Barrel / stock / grip stay numbers-only at first.
5. **Stat bars**: Damage · Range · Fire rate · Accuracy · Control (recoil) · Mobility · Handling (ADS / swap) · Ammo.

## New GUNSMITH > ATTACHMENTS layout

```
┌──────────────────────────────────────────────────────────────────────────────┐
│ GUNSMITH · ATTACHMENTS      Gun: [◀ Reaper SMG ▶]        Kit 3/5   [CAMOS]   │
│ ┌─SLOTS──────────┐ ┌──────────── 3D gun preview (drag to turn) ────────────┐ │
│ │▶ OPTIC   Ghost │ │                 ◉ optic       ◉ muzzle               │ │
│ │  MUZZLE  —     │ │      ◉ stock        [ gun ]        ◉ laser            │ │
│ │  BARREL  —     │ │                 ◉ grip     ◉ underbarrel  ◉ mag       │ │
│ │  UNDER   Grip  │ │   (click a ◉ marker = jump to that slot)              │ │
│ │  LASER   —     │ └───────────────────────────────────────────────────────┘ │
│ │  MAG     Fast  │ ┌─OPTIC (8)──────────────────┐ ┌─STATS──────────────────┐ │
│ │  STOCK   —     │ │ ✔ Ghost Ring        EQUIPPED│ │ Damage    ▓▓▓▓▓▓░░░    │ │
│ │  GRIP    —     │ │   Pinpoint                 │ │ Range     ▓▓▓▓░░░░ -5% │ │
│ │                │ │   Holo Cross               │ │ Accuracy  ▓▓▓▓▓▓▓░ +12%│ │
│ │ [CLEAR KIT]    │ │ 🔒 Long Glass   112/150    │ │ Handling  ▓▓▓░░░░░ -8% │ │
│ └────────────────┘ │ 🔒 Twin Zoom    112/400    │ │ (green = better,       │ │
│                    │   ... scrolls              │ │  red = worse, + / -)   │ │
│                    └────────────────────────────┘ └────────────────────────┘ │
│                                        [ EQUIP ]   [ REMOVE ]   [ ← BACK ]   │
└──────────────────────────────────────────────────────────────────────────────┘
```

Phone: slots become a row of tabs on top, the list and stats stack under the preview.

## Build order (after approval)

1. AttachmentConfig v2 data (≈50 items, 8 slots, MAX_PER_GUN 5) + Lune tests (each gun 40–50, every item a trade-off,
   unlock spread, the old 18 ids kept so saved kits still load).
2. Stat bars helper (pure, tested) + the new ATTACHMENTS layout.
3. 3D attachment parts on the gun (viewmodel + third person).
4. Balance pass in Studio (TTK with common builds) + QA.

## Needs from the owner

- Approve the layout and the plan, or change: number per gun (40–50), max per gun (5?), slots (8?).

## Build status (D-121, 2026-12-07)

- BUILT: `implementation/shared/AttachmentConfig.luau` — 9 slots, `MAX_PER_GUN` 5, 52 attachments (list and numbers
  from `research/game-design/gunsmith-layout.md` 9.6, our own balance [HYPOTHESIS]); `CAP` keeps recoil recovery and
  aimed walk speed sane; `Logic.prosCons` for the pro / con lines. Saved kits stay valid (they store ids).
- BUILT: `implementation/shared/GunStats.luau` — 8 "higher is better" scores for the stat bars + signed deltas.
- BUILT: `implementation/shared/WeaponKits.luau` visuals — 5 reflex sights, 4 scopes, 8 muzzle devices, 6 barrels,
  5 grips, lasers, a working weapon light (SpotLight), the drum.
- BUILT: GUNSMITH > ATTACHMENTS (`client/MainMenu/CamoPanel.luau`) — overview / focus layout of the research doc 9.2.
- Checked in Studio: overview, threads, focus list, try-on, deltas, pros/cons, EQUIP through the server (MODS 1/5).
- NOT DONE: phone-specific layout pass (scale layout only, not tested on a phone profile).

## Build status (D-122, 2026-12-07)

- BUILT: real meshes. `shared/AttachmentModels.luau` (11 assets, a look per attachment), loaded by
  `server/WeaponAssetLoader` into `ReplicatedStorage.SoBAttachments`; `WeaponKits.addVisuals` places them (optic on the
  sight line with a reticle dot, muzzle devices on the barrel tip moving the flash point, grips under the handguard,
  lasers on the sides, bayonet under the muzzle) and falls back to the built-in shapes when an asset is missing.
- BUILT: phase-2 effects. `AttachmentConfig` `fx` + `alt` fields, `Logic.withFx`, `Logic.apply(def, ids, alt)`;
  `client/Weapon/ThermalSight.luau` (Highlights, nearest 24, Occluded); WeaponController: sight switch (key N / D-pad
  left, `sightSwap` in KeybindConfig), bipod recoil while crouched, thermal while aimed; `server/KitFxService.luau`
  (Cinder burn, Blind Light glare via `ZombieAIService.stagger`); `MeleeService` bayonet damage / reach. Kit is always read
  from the server-written attribute.
- Checked: unit tests (606 pass); Studio placement checked by numbers (bounding boxes against the gun's AimPoint / Muzzle).
- NOT CHECKED: how the meshes look (Studio's 3D view stopped drawing this session; facing of the sights may need a flip
  in `AttachmentModels.LOOKS` `fwd`); thermal / burn / glare / sight switch in a real zombie run; phone layout.

