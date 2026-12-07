# Home screen with party lineup, MAIN GUN, LOCKER 3D preview — wireframes

Status: **APPROVED** 2026-12-07 (owner: lineup "Yes, build it"; MAIN GUN = show-off + Versus starting gun, zombies keep the pistol; LOCKER try-on of every item, locked ones too). Owner request 2026-12-07: "make a 3D model so I can view everything
(title …) so the player sees what his skin looks like; for the home page put the gun equipped …; make a main gun that
the player equips; in the main [screen] show the profile with a small preview of his banner and cosmetics; in the lobby
when all 4 players are there they can see each other before they start, like a Fortnite lobby". Ideas common to
shooters' menus (party lineup, gunsmith) are used; no layout, art or text is copied from any game (CLAUDE.md 5–6).

Tech note [ROBLOX]: particles do not draw inside a ViewportFrame, so every 3D preview is a real scene in Workspace on
the client (like today's menu backdrop, SceneBuilder), shown through the menu camera.

## 1. HOME (main menu) — party lineup on a stage

```
┌──────────────────────────────────────────────────────────────────────────────┐
│ STAINS OF BLOOD                                   ◆ 1 240 sigils   [INVITE] │
│                                                                              │
│ [ PLAY      ]      ┌────────┐  ┌────────┐  ┌────────┐  ┌────────┐            │
│ [ LOADOUT   ]      │banner  │  │banner  │  │banner  │  │  + ADD │            │
│ [ GUNSMITH  ]      │★ You   │  │Friend1 │  │Friend2 │  │ FRIEND │            │
│ [ PROFILE   ]      │Grave-  │  │Seal-   │  │Survivor│  │        │            │
│ [ LOCKER    ]      │walker ☠│  │Breaker♛│  │       ★│  │        │            │
│ [ SETTINGS  ]      └────────┘  └────────┘  └────────┘  └────────┘            │
│ [ CREDITS   ]        (3D)        (3D)        (3D)       (empty pad)           │
│                     you +       friend's    friend's    glowing pad          │
│                     aura +      aura +      aura +                           │
│                     MAIN GUN    main gun    main gun                         │
│                     in hands    in hands    in hands                         │
│ ┌────────────────┐  ════════ torch-lit stone stage, fog, embers ══════════   │
│ │ your card:     │                                                           │
│ │ banner · rank  │  READY ✔        not ready     READY ✔                      │
│ │ title · emblem │                                                           │
│ └────────────────┘                       MAIN GUN: Reaper SMG · Devil camo   │
└──────────────────────────────────────────────────────────────────────────────┘
```

- Up to 4 pads (8 in Versus: two rows). You stand in the middle-left pad, party members join the pads beside you
  (lobby place: your party; match place: the players on this server).
- Each character = the player's real Roblox avatar (`Players:CreateHumanoidModelFromUserId`), wearing their aura, holding
  their MAIN GUN with its camo and attachments (katana players hold their blade skin), idle animation.
- Above each: a small banner plaque with name, title, emblem, rank; under each: READY state.
- Click a friend's plaque → their profile card (read only).

## 2. MAIN GUN

- New setting saved in the profile: the gun you show off. Picked in GUNSMITH with a **SET AS MAIN** button.
- Shown on HOME (in your hands), on your PROFILE card, and in the lobby lineup.
- **Gameplay** (owner to choose, see question): A) show-off only; B) also your starting gun in Versus (PvP); zombies
  keep the starting pistol.

## 3. LOCKER — 3D preview of you

```
┌──────────────────────────────────────────────────────────────────────────────┐
│ LOCKER  [AURAS][BLADES][TITLES][KILL FX][EMBLEMS]               ◆ 1 240      │
│ ┌─────────────────────────────┐  ┌──────────────────────────────────────────┐│
│ │  ┌─banner plaque──────────┐ │  │ grid of items (as today)                 ││
│ │  │ ♛ You · Seal-Breaker   │ │  │                                          ││
│ │  └────────────────────────┘ │  │                                          ││
│ │        (your avatar, 3D,     │  └──────────────────────────────────────────┘│
│ │         drag to turn)        │  ABYSS HALO · LEGENDARY                      │
│ │      aura / blade / title    │  text · unlock · progress                    │
│ │      / emblem being viewed   │  [EQUIP]  [PREVIEW STREAK ▶]  [BACK]          │
│ │      shown live on it        │                                              │
│ └─────────────────────────────┘                                               │
└──────────────────────────────────────────────────────────────────────────────┘
```

- Clicking any item (owned or locked) puts it on the 3D you instantly — try before you unlock or buy.
- PREVIEW STREAK plays the aura's stage 2 → stage 3 pressure burst. Blades: the avatar does a slash with the trail.
  Kill FX: a dummy zombie appears and plays the death effect. Titles / emblems: shown on the plaque above.

## 4. GUNSMITH (attachments v2, approved) — reminder

Already approved layout (`architecture/attachments-v2.md`): slot list left, the gun big in the middle with markers on
each attachment point, list + stat bars right. The gun turns with the mouse; attachments appear on it as 3D parts.

## Build order (after approval)

1. Stage scene + avatar rig builder (shared by HOME lineup and LOCKER) + AuraFx on preview rigs.
2. LOCKER 3D preview (try-on, streak preview).
3. MAIN GUN (profile field, SET AS MAIN, held by preview rigs).
4. HOME lineup (lobby party pads, plaques, ready states).
5. Attachments v2 (data, gunsmith layout, 3D parts).

## Build status (2026-12-07)

- DONE, checked in Studio (lobby place, solo): MAIN GUN (CosmeticsService `mg`, remote `SetMainGun`, attribute
  `MainGun`, default `bastion_ar`; Versus primary via `DeathmatchConfig.logic.primaryFor`, regular guns only); AvatarRig
  (avatar copy, idle, held gun with camo + kit, aura, banner plaque); HOME lineup (4 pads, 8 in Versus parties); LOCKER
  3D preview (try-on of every item, STREAK button, drag to turn, own lit stage, menu shades hidden while it shows).
- DONE: SET AS MAIN button in GUNSMITH (shows "★ MAIN GUN" for the current main gun).
- NOT YET: clicking a friend's plaque; blade slash and kill FX
  previews (come with BladeFx / kill FX); multi-player lineup test (needs 2+ clients in Studio).
