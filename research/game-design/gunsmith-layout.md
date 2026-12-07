# Gunsmith layout: how modern Call of Duty weapon customisation works, and our version

> Status: DRAFT · Last updated: 2026-12-07 · Author/agent: game-design-researcher
> Overall confidence: STRONGLY SUPPORTED for the rules (slots, 5-attachment cap, stat bars, pro/con, unlock by
> weapon level, slot click zooms the camera); HYPOTHESIS for the exact on-screen geometry (where each panel sits).
> Owner request 2026-12-07: "make GUNSMITH work like Call of Duty's Gunsmith (MW2019 / MW2 2022 / MW3 2023 / BO6)".
> Builds on the APPROVED `architecture/attachments-v2.md` (8 slots, 40–50 per gun, 5 per gun). Nothing here is
> approved; the wireframe and the list are proposals for the owner and `roblox-architect`.

## 1. Subject

The weapon customisation screen ("Gunsmith") of the modern Call of Duty era: Modern Warfare (2019), Call of Duty:
Mobile (2020, the phone reference), Modern Warfare II (2022), Modern Warfare III (2023) and Black Ops 6 (2024). We
want the *function* (how a player builds a gun: slots, limits, stat feedback, unlocks, preview) and the *types* of
attachments, not their art, icons, text or names. Two Roblox shooters (Phantom Forces, Bad Business) are checked for
what is proven on Roblox and phones. This is not BO3 research (BO3 weapon kits are covered in
`research/weapons/attachments.md`).

## 2. Explanation (plain language)

Across all five games the screen does the same job:

1. You pick a gun and open its Gunsmith. The gun is shown **big, in 3D**, and you can **turn, zoom and pan** it.
2. The gun has **slots** (optic, muzzle, barrel, underbarrel, laser, magazine, ammunition, rear grip, stock; a few
   games add receiver, comb, stock pad, perk or fire mods). **One attachment per slot.**
3. Only **5 attachments** can be on at once, whatever the number of slots (8–11). A counter shows "n of 5"
   ("Equipped" in MW2019, "Modifications" in MW2). BO6 lets one loadout perk raise it to 8 on the primary.
4. **Selecting a slot** opens the list of attachments for that slot and **the camera moves in on that part of the
   gun** (MW2019 official blog).
5. **Highlighting an attachment** (hover / cursor) shows a **short description, its pros and cons, and how the stat
   bars would change** before you equip it.
6. A **stat panel** shows bars (MW2019: 6 bars; MW2: 7–9 bars; BO6: 4 headline bars bottom-right). Gains and losses
   are coloured (green better, red worse is the reported genre convention). The MW games showed **no numbers**, and
   players complained; Cold War / Vanguard / BO6 added a **Details** view with exact numbers.
7. **Every attachment is a trade-off**: it improves one thing and costs another ("no attachment is optimal in every
   case").
8. **Unlocks** come from **levelling that gun** by using it. MW2 shared most unlocks across a weapon "platform";
   BO6 shares optics across a class and keeps the rest per gun. Locked attachments show what unlocks them.
9. A finished gun is **saved as a named build** (MW2019 "weapon mod", BO6 "Global Builds" usable in every mode).
   Cosmetic tabs (camo, reticle, charm, sticker) live next to attachments.
10. Late-game depth: MW2 "tuning" (two sliders per attachment, each trading two stats), MW3 conversion kits that
    change what the gun is, a firing range to test the build.

## 3. Evidence

Claim format: `claim — [ORIGIN] CONFIDENCE — source #` (sources: `research/sources/source-registry.md`).
Activision / Blizzard blog posts are publisher descriptions of *other* games, so they are tagged `[COMMUNITY]` here
(they are not BO3 `[STOCK]` evidence).

### 3.1 Screen structure

| # | Claim | Origin | Confidence | Source |
|---|---|---|---|---|
| E1 | MW2019 main Gunsmith screen has three parts: an attachments area (slot list + choices per slot), a "Weapon Stats" bar chart, and a preview where the gun can be rotated, zoomed and panned. A separate Customize tab holds camo, reticle, charm, stickers. | [COMMUNITY] | STRONGLY SUPPORTED (official blog, one source, not seen in game) | S100 |
| E2 | MW2019: clicking a slot's name zooms the view in on that part of the gun. | [COMMUNITY] | STRONGLY SUPPORTED (official, single source) | S100 |
| E3 | MW2019: hovering an attachment shows a short description, its pro and con, and how it changes the stats (example: an optic raising accuracy and range, lowering control). | [COMMUNITY] | STRONGLY SUPPORTED | S100, S108 |
| E4 | MW2019: up to 5 attachments (or none); an "Equipped" counter shows how many of 5 are used; a weapon perk may take the place of an attachment. | [COMMUNITY] | STRONGLY SUPPORTED | S100, S108 |
| E5 | MW2019 stat bars: accuracy, damage, range, fire rate, mobility, control. | [COMMUNITY] | STRONGLY SUPPORTED (S100 + S108 + search snippets) | S100, S108 |
| E6 | MW2 (2022) bars: damage, fire rate, range, accuracy, recoil control, mobility, handling (GGRecon: 7); TheGamer also lists rounds and reserve (9). No numbers in the menu. | [COMMUNITY] | STRONGLY SUPPORTED for "no numbers"; bar count differs between sources (7 vs 9) | S104, S105 |
| E7 | MW2: a "Modifications" indicator shows how many attachments are on; most guns 5 slots usable; receivers do not count. | [COMMUNITY] | HYPOTHESIS (single guide) | S105 |
| E8 | BO6: four headline stats (Firepower, Accuracy, Mobility, Handling) shown as bars bottom-right of the Attachments menu; a "Details" toggle shows each attachment's numeric effect; an expanded view compares fine values (reload speed, bullet velocity…); a firing range tests the build. | [COMMUNITY] | STRONGLY SUPPORTED (official text via Blizzard mirror) | S102 |
| E9 | Warzone stat colours: green = better, red = worse. Cold War: highlight an attachment and press a button for exact numbers; Vanguard: highlighting another attachment shows the rises and falls. | [COMMUNITY] | HYPOTHESIS (search snippets only) | S110 |
| E10 | Players criticised MW2's vague "grey bars" without numbers. | [COMMUNITY] | HYPOTHESIS (snippet) | S110 |
| E11 | Saved builds: MW2019 "weapon mods" listed at the bottom of the weapons menu; BO6 "Global Builds" made from a base gun or a blueprint and usable in MP, Zombies and Warzone; CODM "blueprints" button at the bottom of the page. | [COMMUNITY] | STRONGLY SUPPORTED (S100, S102); CODM HYPOTHESIS | S100, S102, S109 |
| E12 | MW2 tuning (max-level guns): a "Tune" button above an equipped attachment; two sliders per attachment, each moving two stats in opposite directions; can be reset. Was later disabled/changed per one undated article. | [COMMUNITY] | STRONGLY SUPPORTED for the mechanic (several guides), HYPOTHESIS for current status | S104, search snippets |
| E13 | Exact on-screen geometry (whether slots sit in a column on the left or as cards around the gun with leader lines, where the list opens) | — | **UNKNOWN from sources.** The agent's own memory is that MW2/MW3/BO6 place slot tiles around the gun linked to it, and MW2019 used a left column; no accessed source describes this. Treated as HYPOTHESIS only. | — |

### 3.2 Slots, limits, unlocks

| # | Claim | Origin | Confidence | Source |
|---|---|---|---|---|
| E14 | MW2019 assault rifle slots: muzzle, laser, optic, stock, rear grip, magazine, underbarrel, barrel (+ a perk slot); about 60 options per gun (~30 on pistols). | [COMMUNITY] | STRONGLY SUPPORTED | S100, S107, S108 |
| E15 | CODM: 9 slots (optic, laser, muzzle, barrel, underbarrel, ammunition, rear grip, stock, perk), 5 equipped at once — the same model on phones. | [COMMUNITY] | STRONGLY SUPPORTED (official) | S109 |
| E16 | MW2 slots: muzzle, barrel, laser, optic, stock, rear grip, underbarrel, magazine, ammunition, + receiver. Platform-specific (receiver, barrel, magazine, stock, rear grip) vs universal (muzzle, underbarrel, ammunition, laser, optic). | [COMMUNITY] | STRONGLY SUPPORTED (S105 + S106) | S105, S106 |
| E17 | BO6 slots: optic, muzzle, barrel, underbarrel, magazine, comb (snipers), rear grip, stock, laser, fire mods, stock pad (one gun). 5 attachment points; a loadout wildcard adds 3 on the primary (8). Optics unlock per class, other types per gun via weapon XP. | [COMMUNITY] | STRONGLY SUPPORTED (official) | S102 |
| E18 | BO6 "fire mods" = internal parts and ammunition types (e.g. full metal jacket, overpressured rounds). Tactical laser enables a "tactical stance". | [COMMUNITY] | STRONGLY SUPPORTED | S102 |
| E19 | MW3 (2023): "Aftermarket Parts" / conversion kits change what the gun is (e.g. assault rifle → marksman); optics bring zoom, visible scope glint, toggle hybrids and thermal; 1x optics no longer slow aiming. | [COMMUNITY] | HYPOTHESIS (official page timed out; search snippets) | S103, S117 |
| E20 | Every attachment is a trade-off; heavy attachments slow aiming/movement. | [COMMUNITY] | STRONGLY SUPPORTED (S108, S109, S107) | S107–S109 |

### 3.3 Attachment types (generic)

| # | Claim | Origin | Confidence | Source |
|---|---|---|---|---|
| E21 | MW2019 generic types — optic: reflex, holographic, 3x scope, 1x/4x toggle hybrid, variable zoom, sniper scope; muzzle: flash guard, muzzle brake, compensator, small/standard/large suppressor; laser: low-power, high-power, tactical; barrel: lightweight, short, long; underbarrel: angled/vertical foregrip, CQB grip, grenade launcher; magazine: extended, high-capacity, calibre conversion; rear grip: stippled, granulated, rubber; stock: heavy, light, none, close-quarters; perks: fire mode, reload, penetration, etc. | [COMMUNITY] | STRONGLY SUPPORTED (pre-launch list; final game had more) | S107 |
| E22 | Hybrid sights pair a 1x and a ~3–4x mode with a toggle; "canted hybrid" = magnified scope + side reflex sight; thermal hybrid exists; variable zoom = magnification toggle on a long scope; sniper scope ~8x. Lasers reveal the user; suppressors trade range/velocity for stealth. | [COMMUNITY] | HYPOTHESIS (snippets, one Warzone page) | S111, S107 |

### 3.4 Roblox shooters

| # | Claim | Origin | Confidence | Source |
|---|---|---|---|---|
| E23 | Phantom Forces: most guns take one optic, one barrel (muzzle devices, length, chokes), one underbarrel, one "other" (lasers, conversions), and ammo (sources disagree on whether ammo is its own slot). | [COMMUNITY] | HYPOTHESIS (fan wiki snippets) | S112 |
| E24 | Phantom Forces: attachments unlock by **kills with that gun** (from 0 up to thousands; e.g. a suppressor ~30 kills, an extended barrel ~1 000) or are bought early with in-game credits. | [COMMUNITY] | HYPOTHESIS (wiki snippets; numbers may be stale) | S112 |
| E25 | Bad Business: per-gun attachments that change behaviour; updates add gun-specific optics (e.g. an exclusive 2.5x scope on one rifle). Menu layout not found. | [COMMUNITY] | HYPOTHESIS (snippets) | S113 |
| E26 | A Roblox FPS devlog groups attachments as barrel (muzzle devices), underbarrel (grips, lasers), other (ammo, conversions). | [COMMUNITY] | STRONGLY SUPPORTED as "what one Roblox dev did" | S114 |
| E27 | Roblox: lay UI out by Scale + AnchorPoint; read `GuiService.ViewportDisplaySize` (Small = phones/tablets); swap layouts for touch with the `@PreferredInputTouch` style selector; show device-correct button hints (`InputActionLabel`, `GetImageForKeyCode`); keep controls clear of cutouts and Roblox UI; test with Device/Controller Emulator. No numeric minimum touch-target size is given. | [ROBLOX] | VERIFIED (official docs read) | S115 |

## 4. Sources and URLs

Registry IDs S100–S117 (see `research/sources/source-registry.md`, section "Gunsmith research"). Not accessible this
session: callofduty.com BO6 and MW3 blog posts (connection reset / timeout; BO6 read through the Blizzard News mirror),
GamesRadar MW2019 article (body truncated), Game8 (403), Sportskeeda BO6 Gunsmith (405), Destructoid MW3 kits (403),
attackofthefanboy Cold War stats (403), Phantom Forces Fandom API (402), IMFDB Phantom Forces (403). The Infinity
Ward "how we designed Gunsmith 2.0" video (YouTube) was **not watched**; only a forum thread about it was read (S116).
No game was played and no screenshot was examined for this doc.

## 5. Relevant code references

- `implementation/shared/AttachmentConfig.luau` — today: 18 attachments, 6 slots, `MAX_PER_GUN = 3`,
  `Logic.clean / toggle / apply` (multipliers on WeaponDef fields).
- `implementation/shared/WeaponConfig.luau` — fields an attachment can scale today: `DAMAGE, HEADSHOT_MULT, LIMB_MULT,
  FALLOFF_START/END/MIN_MULT, MAX_RANGE, RPM, MAG_SIZE, RESERVE_MAX, RELOAD_TIME, RELOAD_EMPTY_TIME, SPREAD_HIP/ADS/
  MOVE/AIR, SPREAD_BLOOM_*, RECOIL (pattern), RECOIL_ADS_MULT, RECOIL_RECOVERY_*, ADS_TIME, ADS_FOV, SPRINT_OUT_TIME,
  ADS_MOVE_MULT, EQUIP_TIME, VM_SWAY_GAIN, PIERCE, PELLET_SPREAD`. There is **no general movement-speed field**, so
  "Mobility" changes outside ADS need a new field (architect decision).
- Gun classes in use: rifle, smg, shotgun, lmg, marksman, pistol (+ heavy, launcher, melee, energy, which take no kit
  per `Logic.takesKits`). There is no "sniper" class; long scopes go to marksman.

## 6. Verified behaviour

Only E27 (Roblox docs) is VERIFIED. Nothing about Call of Duty is VERIFIED: we did not play or screenshot the games.

## 7. Assumptions

- `[HYPOTHESIS]` The owner means the *function* of the CoD screen (gun-centred, slot → camera focus → list with live
  stat deltas → n/5 cap), not its look. Our art direction (dark fire-and-blood horror) replaces theirs.
- `[HYPOTHESIS]` Kill-based unlocks per gun (what we already have) is equivalent to CoD weapon levels and is proven on
  Roblox (Phantom Forces, E24). We keep it; no paid unlocks (project monetization rule).
- `[HYPOTHESIS]` A 9th slot for ammunition fits the genre (CODM, MW2, BO6 all have one, E15–E18). The owner approved
  8 slots; adding one is offered as an option, not assumed.

## 8. Unknowns

- U1: Exact CoD screen geometry (E13). Resolve only if needed by watching a public gameplay video or the IW design
  video (S116) — we do not need it, because our layout is our own.
- U2: Whether "Gunsmith" as a menu label is a problem. It is an ordinary English word used by several games, but it is
  also a CoD feature name. Trademark status UNKNOWN; see 9.5 (owner choice).
- U3: Phantom Forces / Bad Business menu behaviour on phones: no accessible source. A short observation session on a
  phone (owner or qa-engineer) would settle it.
- U4: Good kill thresholds for ~59 unlocks: wait for playtest data (kills per game per gun), as in `camos.md`.

## 9. Roblox implementation considerations

### 9.1 What CoD does → what it achieves → Roblox difference → our proposal

| CoD pattern | What it achieves | Roblox / our difference | Proposal |
|---|---|---|---|
| Gun big and centred, rotate / zoom / pan (E1) | The gun is the hero; you see your build | We already have a lit 3D stage (LOCKER, D-119). ViewportFrames are cheaper but darker/flatter | Reuse the LOCKER stage camera for the gun; drag = turn, wheel / pinch = zoom, no pan on phone |
| Slot → camera moves to that part (E2) | Shows *where* the part goes; makes the list feel physical | Need socket points on each gun model | Add Roblox `Attachment` sockets per slot on each gun model (`Socket_Optic` …); one camera preset per slot, tween ~0.3 s |
| Hover = preview stats, pros/cons (E3, E9) | Decide before committing | Phones have no hover | Select = try-on (part appears on the gun + deltas show), EQUIP button commits. Same flow on PC, pad, phone |
| n of 5 counter (E4, E7) | Makes the limit a visible choice | — | "MODS ■■■□□ 3/5" pips in the header; when full, equipping in an empty slot says "Remove one first" and highlights equipped slots |
| Bars without numbers were criticised (E6, E10); BO6 adds Details (E8) | Trust and mastery | Our mods are exact multipliers, so numbers are free to show | 4 headline bars always; DETAILS toggle shows all 8 bars + signed % |
| Named builds, one build used in every mode (E11) | Saves effort; identity | We have Zombies + Versus | One build per gun to start (today's kit). Named builds (up to 3 per gun) are a later backlog item |
| Tuning, conversion kits, firing range (E12, E19, E8) | Late-game depth | Big extra systems | Out of scope now. A "TEST" button that drops you into Test Arena is a cheap firing-range equivalent (later) |

### 9.2 Recommended wireframe — PC 16:9 (two states)

Art direction: near-black background, the gun lit from below by ember orange, dried-blood red for frames and
selection, bone-white text. Slot cards are rough-cut plates (our own shape), not CoD's tiles.

**State A — Overview (nothing focused).** Slot cards sit around the gun; a thin glowing thread links each card to
its socket marker ◉ on the gun.

```
┌──────────────────────────────────────────────────────────────────────────────────────────┐
│ ◀ BACK  GUNSMITH › [◀ REAPER SMG ▶]   build: NIGHT SHIFT ✎        MODS ■■■□□ 3/5         │
│ [ATTACHMENTS]  CAMOS   RETICLE   CHARM                            [★ SET AS MAIN] [TEST] │
├──────────────────────────────────────────────────────────────────────────────────────────┤
│  ┌OPTIC──────────┐     ┌LASER──────────┐         ┌MUZZLE─────────┐                       │
│  │▣ Holo Cross   │     │ + empty       │         │ + empty       │                       │
│  └───────┬───────┘     └───────┬───────┘         └───────┬───────┘                       │
│          ╲                     │                         ╱                               │
│ ┌STOCK────┐ ◉──────────────────◉───────────────────────◉        ┌STATS──────────────────┐ │
│ │▣ Glide  │═◉     [  3 D   G U N ,  large, slowly turning  ]    │ Damage    ▓▓▓▓▓░░░    │ │
│ └─────────┘    ◉──────────◉──────────────◉───────◉              │ Range     ▓▓▓▓░░░░    │ │
│          ╱          │              │           ╲                │ Control   ▓▓▓▓▓▓░░    │ │
│  ┌GRIP─────────┐ ┌UNDER────────┐ ┌MAG──────────┐ ┌ROUNDS──────┐ │ Handling  ▓▓▓▓▓░░░    │ │
│  │ + empty     │ │▣ Fore Grip  │ │ + empty     │ │ + empty    │ │ [DETAILS ▸] all 8 + % │ │
│  └─────────────┘ └─────────────┘ └─────────────┘ └────────────┘ └───────────────────────┘ │
│  drag = turn · wheel = zoom · click a card or a ◉ = open that slot          [CLEAR ALL]  │
└──────────────────────────────────────────────────────────────────────────────────────────┘
```

**State B — Slot focused (OPTIC).** The camera dollies to the optic socket; the other cards fade; the list opens on
the left; the stat panel shows deltas for the *selected* (not yet equipped) item; the pro/con box sits under the gun.

```
┌──────────────────────────────────────────────────────────────────────────────────────────┐
│ ◀ BACK (to overview)   OPTIC  ·  REAPER SMG                       MODS ■■■□□ 3/5         │
├──────────────────────────────────────────────────────────────────────────────────────────┤
│ ┌OPTIC  9 of 11 fit this gun──┐                                  ┌STATS (if equipped)─────┐│
│ │   (none)                    │                                  │ Damage   ▓▓▓▓▓░░░      ││
│ │ ✔ Holo Cross      EQUIPPED  │      close-up of the optic       │ Range    ▓▓▓▓▓▒░░ ▲+8% ││
│ │ ▶ Hunter Sight   [selected] │      rail, selected sight        │ Accuracy ▓▓▓▓▓▓▒░ ▲+15%││
│ │   Ember Dot                 │      shown ON the gun (try-on)   │ Handling ▓▓▓░▒▒░░ ▼-12%││
│ │   Pinpoint Sight            │                                  │ Mobility ▓▓▓▓▓░░░      ││
│ │ 🔒 Long Glass   ▓▓▓▓░ 112/150│                                 │ Control  ▓▓▓▓▓▓░░      ││
│ │ 🔒 Cold Eye     ▓░░░░  112/900│                                │ ▲ better  ▼ worse      ││
│ │   … scroll                   │ ┌HUNTER SIGHT · 3x combat scope─┐└───────────────────────┘│
│ └─────────────────────────────┘ │ + tighter aim, more zoom      │                          │
│                                  │ − slower to aim, worse hipfire│ [ EQUIP ]  [ REMOVE ]    │
│                                  └───────────────────────────────┘                          │
│  ↑↓ browse · Enter equip · Del remove · Tab next slot · Esc back                          │
└──────────────────────────────────────────────────────────────────────────────────────────┘
```

Rules for both states:
- Delta bars: the current value is solid; a gain adds an **ember/gold** extension with "▲ +n%"; a loss turns the
  lost part **blood red, hatched** with "▼ −n%". Never colour alone (red/green and red/orange are hard for
  colour-blind players) — always arrow + signed number. [HYPOTHESIS]
- Locked item: shown in the list (so players see the goal), padlock + "kills with this gun n/needed" mini bar. It can
  still be **tried on** (consistent with the LOCKER try-on rule), but EQUIP is disabled. [HYPOTHESIS]
- Items that do not fit this gun (class rules) are hidden, and the header says "9 of 11 fit this gun".
- Slot the gun cannot take at all (e.g. a stock on a pistol): card hidden, socket marker hidden.
- Kit full (5/5) and you EQUIP into an empty slot: message "5 of 5 used — remove one" and the equipped cards pulse.

### 9.3 Recommended wireframe — phone landscape

Phones are most of Roblox (S68). No hover, small screen, thumbs at the sides. The gun takes the middle; slots become a
scrolling strip of icon chips along the bottom; the list is a bottom sheet of cards; stats collapse to 4 bars.

```
┌──────────────────────────────────────────────────────────────────┐
│ ◀  REAPER SMG ▾        NIGHT SHIFT            ■■■□□ 3/5    ⋯     │
│ ┌STATS──────┐                                                    │
│ │DMG ▓▓▓▓░  │        [ 3D GUN — drag to turn, pinch to zoom ]    │
│ │ACC ▓▓▓▓▓▲ │              (camera on the focused slot)          │
│ │MOB ▓▓▓░▼  │                                                    │
│ │HND ▓▓▓░▼  │                                                    │
│ │[DETAILS]  │                                                    │
│ └───────────┘                                                    │
│ ┌──────────────────────────────────────────────────────────────┐ │
│ │ ◀ [Holo ✔] [Hunter ▶] [Ember] [Pinpt] [🔒Long 112/150] … ▶  │ │  ← bottom sheet: cards
│ │ HUNTER SIGHT  + aim, zoom  − aim speed           [ EQUIP ]   │ │
│ └──────────────────────────────────────────────────────────────┘ │
│ [OPTIC✔][MUZZLE][BARREL][UNDER✔][LASER][MAG][ROUNDS][STOCK✔][GRIP]│ ← slot chips, scroll
└──────────────────────────────────────────────────────────────────┘
```

- Tap a slot chip = camera moves + sheet opens. Tap a card = try-on + deltas. EQUIP button = commit (no double-tap
  magic). Swipe the sheet down = back to overview.
- Tap targets: Roblox gives no minimum (E27). Use at least ~1/10 of screen height for chips and buttons and test in
  the Device Emulator on the smallest phone preset. [HYPOTHESIS]
- Keep everything inside the safe area (notch, Roblox top-bar buttons) — E27.
- DETAILS opens a full-screen overlay with all 8 bars and numbers, closed with a big ✕.

### 9.4 Controller (Xbox / PlayStation on Roblox)

Bumpers = previous / next slot (camera follows); D-pad / left stick = browse list; A/Cross = equip; X/Square =
remove; Y/Triangle = DETAILS; right stick = turn the gun; triggers = zoom; B/Circle = back. Button glyphs from
`GetImageForKeyCode` so they match the pad (E27). Set explicit gamepad selection neighbours on the cards so focus
never jumps across the screen. [HYPOTHESIS for the mapping; genre pattern]

### 9.5 Common genre pattern vs. too close to copy

| Common genre pattern (fine to use) | Too close — do not copy |
|---|---|
| Gun centred in 3D, rotate/zoom | CoD's exact screen composition, panel shapes, fonts, motion timings |
| One attachment per slot, a cap of 5 | Their slot icons, attachment thumbnails, reticle images |
| Slot selection moves the camera to that part | Their attachment **names** (real-looking product names), weapon names, "Blueprint", "Weapon Vault", "Gunfighter", "Wildcard", "Aftermarket Parts", "Tactical Stance" |
| Bars with gain/loss colouring, pros/cons text | Their exact stat names as a set ("Firepower/Accuracy/Mobility/Handling" four-bar block) — our 8 bars (from attachments-v2) are already our own set |
| Locked items with unlock progress | Their UI sounds, voice lines, menu music |
| Saved named builds | Copying any screenshot as a template for our art |
| Generic hardware words (suppressor, compensator, red dot, holographic, drum, bipod, stock, foregrip) | Brand-like or distinctive CoD/BO names (e.g. BO3 "Quickdraw" — **attachments-v2 lists "Quickdraw" as a rear-grip name; rename it**, see list below) |

"GUNSMITH" itself: ordinary word, also a CoD feature label (U2). Low risk in our judgement [HYPOTHESIS]; an original
label such as **BLOODWORKS** or **THE FORGE** is available if the owner wants zero doubt.

### 9.6 Proposed attachment list (59 items, 9 slots)

Consistent with attachments-v2 (names reuse its examples where they fit). ★ = one of the 18 existing ids (kept,
same id). Pro/con = direction only; numbers are for the balance pass (feel-tuning / weapon-balancing skills do not
exist yet). Fields in brackets are existing WeaponDef fields; **NEW** = needs new behaviour or a new field
(architect + developer). "Class" limits follow today's `classes` / `notClasses` style.

**Slot decision for the owner:** option A (recommended) = 9 slots, adding **ROUNDS** (ammunition / fire mods, like
CODM, MW2, BO6) and moving `laser_dot` to the new LASER slot; option B = keep the approved 8 slots and leave the
ROUNDS items inside MAGAZINE as today. Saved kits stay valid either way (kits store ids, not slots); a kit that today
has two magazine-slot items cannot exist, so nothing breaks.

**OPTIC (11)**

| id | Generic type | Name idea | + | − | Class |
|---|---|---|---|---|---|
| ★ pinpoint | Small red dot | Pinpoint Sight | Tighter ADS spread | (none today; give a tiny ADS-time cost or accept 1x = free, as MW3 did, E19) | all |
| ghost_ring | Upgraded open iron sight (ring) | Ghost Ring | Faster ADS | Slightly wider ADS spread, busy sight picture | all |
| ember_dot | Open reflex, large window | Ember Dot | ADS spread, faster ADS than holo | More visible kick in ADS (RECOIL_ADS_MULT) | all |
| holo_cross | Holographic (box window, ring reticle) | Holo Cross | ADS spread, tiny zoom | Slower ADS | all |
| twin_zoom | Hybrid 1x / ~3x flip magnifier | Twin Zoom | Toggle zoom **NEW** | Slower ADS, more sway (VM_SWAY_GAIN) | not pistol/shotgun |
| hunter_sight | ~2.5–3x combat prism scope | Hunter Sight | Zoom (ADS_FOV), steadier ADS | Slower ADS, worse hipfire | rifle, smg, lmg, marksman |
| ★ long_glass | ~4x magnified scope | Long Glass | Zoom, dead-steady ADS | Slower ADS | rifle, marksman, lmg, smg |
| gallows_glass | ~6x marksman scope | Gallows Glass | Big zoom, best ADS spread | Much slower ADS, more move spread; scope glint in Versus **NEW** | marksman, rifle |
| grave_glass | 8x+ sniper scope with variable zoom | Grave Glass | Step zoom 8x/12x **NEW** | Slowest ADS, glint **NEW**, tunnel view | marksman |
| cold_eye | Thermal-style scope: in our lore "the dead run cold" so zombies and players show as icy outlines | Cold Eye | Targets highlighted in dark rooms and smoke **NEW** | Slow ADS, narrow view, low zoom only; unlocks late | rifle, smg, lmg, marksman |
| ironwork | Canted / piggyback: ~3x scope + offset backup sight, tilt to swap | Ironwork | Two ranges in one **NEW** (tilt key) | Slow ADS, heavier sway | rifle, lmg, marksman |

**MUZZLE (8)**

| id | Generic type | Name idea | + | − | Class |
|---|---|---|---|---|---|
| ★ hush_can | Standard suppressor | Hush Can | Less recoil; quiet (off minimap in Versus **NEW**) | Shorter damage range | all (as today) |
| long_can | Long suppressor | Long Can | Quiet, more range | Slower ADS and sprint-out | not pistol |
| ★ flash_cage | Compensator | Flash Cage | Much less vertical kick, less bloom | (none today; add slower ADS) | not shotgun |
| iron_brake | Muzzle brake | Iron Brake | Less horizontal recoil, recovers faster | More hip spread | not shotgun |
| ash_hood | Flash hider | Ash Hood | Hides muzzle flash (dark maps, Versus) **NEW**; less bloom | Slightly more recoil | all |
| thunder_port | Ported booster | Thunder Port | Higher fire rate (RPM) | More recoil | smg, rifle, pistol |
| ★ choke | Tight shotgun choke | Tight Choke | Tighter pellet spread, more range | (add: worse hipfire) | shotgun |
| wide_choke | Spreader choke | Spreader | Wider spread = easier hits close | Short range | shotgun |

**BARREL (7)**

| id | Generic type | Name idea | + | − | Class |
|---|---|---|---|---|---|
| ★ long_barrel | Long barrel | Long Barrel | Damage range | Slower ADS | all |
| ★ rapid_barrel | Fast-cycling barrel | Rapid Barrel | Fire rate | More bloom | not shotgun/marksman |
| short_barrel | Short / CQB barrel | Short Barrel | Faster ADS + sprint-out | Shorter range | all |
| fluted_barrel | Lightweight fluted | Fluted Barrel | Faster ADS, less sway | More recoil | all |
| bull_barrel | Heavy (bull) barrel | Bull Barrel | Less recoil, more range | Slower ADS, slower move in ADS | rifle, lmg, marksman |
| rifled_barrel | Rifled / slug barrel | Rifled Barrel | Shotgun: tighter + longer; others: headshot damage | Lower fire rate | shotgun, marksman |
| ported_barrel | Vented barrel | Ported Barrel | Less vertical recoil | More hip spread | not pistol |

**UNDERBARREL (7)**

| id | Generic type | Name idea | + | − | Class |
|---|---|---|---|---|---|
| ★ fore_grip | Vertical foregrip | Fore Grip | Less recoil and hip spread | (add: slower ADS) | not pistol |
| ★ snap_grip | Short grip | Snap Grip | ADS 25% faster | (add: a bit more recoil) | all |
| angled_grip | Angled foregrip | Angled Grip | Faster ADS, small recoil cut | Less recoil recovery | not pistol |
| stub_grip | Stubby CQB grip | Stub Grip | Better hip and move spread | More ADS recoil | smg, shotgun, rifle |
| hand_stop | Hand stop | Hand Stop | Faster sprint-out | Slightly more recoil | not pistol |
| bipod | Bipod | Gravestand | Crouched: very low recoil **NEW** | Slower ADS standing | lmg, marksman |
| bayonet | Bayonet | Gutting Blade | Stronger, longer melee **NEW** | Slower ADS | rifle, shotgun |

**LASER (5)**

| id | Generic type | Name idea | + | − | Class |
|---|---|---|---|---|---|
| ★ laser_dot | Low-power hip laser (moves here from UNDERBARREL in option A) | Laser Dot | Much better hip / move spread | (add: visible beam in Versus **NEW**) | all |
| steady_beam | ADS laser | Steady Beam | Faster ADS, less sway | Visible beam in ADS **NEW** | all |
| tac_light | Weapon light | Tac Light | Lights dark rooms (pairs with the flashlight feature) **NEW** | Enemies see the light; slower sprint-out | all |
| twin_laser | Dual laser (hip + ADS) | Twin Laser | Hip spread + faster ADS | Slower sprint-out, always visible | not pistol |
| blind_light | Dazzler | Blind Light | Close zombies slowed briefly **NEW** | Slower ADS. **No strobe flashing** (photosensitivity) — a steady glare only | smg, shotgun, pistol |

**MAGAZINE (6)**

| id | Generic type | Name idea | + | − | Class |
|---|---|---|---|---|---|
| ★ long_mag | Extended magazine | Long Mag | +50% mag | Slower reload | all |
| ★ quick_mag | Fast-reload magazine | Quick Mag | Reload 25% faster | (add: −smaller mag or slower ADS) | all |
| drum_mag | Drum | Coffin Drum | +100% mag | Much slower reload, ADS, sprint-out | smg, lmg, rifle |
| light_mag | Small light magazine | Light Mag | Faster ADS and reload | Smaller mag | all |
| bound_mags | Two magazines taped together | Bound Mags | Faster non-empty reload | Slower equip | smg, rifle |
| ★ deep_pockets | Extra reserve ammo | Deep Pockets | +40% reserve | (add: slower equip) | all |

**ROUNDS — ammunition / fire mods (6)** (option B: these stay in MAGAZINE)

| id | Generic type | Name idea | + | − | Class |
|---|---|---|---|---|---|
| ★ heavy_rounds | Hot / high-calibre load | Heavy Rounds | Headshot damage | (add: more recoil) | rifle, marksman, pistol |
| ★ punch_rounds | Penetrating rounds | Punch Rounds | Pierce through zombies | (add: less limb damage) | not shotgun |
| hollow_rounds | Hollow points | Hollow Points | More body/limb damage close | Shorter range, no pierce | all |
| cinder_rounds | Incendiary | Cinder Rounds | Burn over time **NEW** | Lower direct damage | not marksman |
| hush_rounds | Subsonic | Hush Rounds | Quiet without a can **NEW** | Shorter range | not shotgun |
| hair_trigger | Trigger / fire-mod part | Hair Trigger | Semi-auto fires faster | More bloom | marksman, pistol |

**STOCK (5)**

| id | Generic type | Name idea | + | − | Class |
|---|---|---|---|---|---|
| ★ light_stock | Lightweight stock | Light Stock | Faster ADS + sprint-out | More sway | not pistol |
| ★ heavy_stock | Heavy stock | Heavy Stock | Less recoil, steadier moving | Slower ADS | not pistol |
| ★ glide_stock | ADS-movement stock | Glide Stock | Walk faster in ADS | (add: more ADS recoil) | not pistol |
| no_stock | Stock removed | Bare Frame | Big ADS + sprint-out gain, faster move **NEW field** | Big recoil and sway | smg, shotgun, rifle |
| padded_stock | Recoil pad | Padded Stock | Less ADS recoil | Slower ADS move | not pistol |

**REAR GRIP (4)**

| id | Generic type | Name idea | + | − | Class |
|---|---|---|---|---|---|
| rubber_grip | Rubberised grip | Rubber Grip | Less recoil | Slower ADS | all |
| slick_grip | Light grip for speed (**replaces "Quickdraw" from attachments-v2**, a BO3 name) | Slick Grip | Faster ADS + sprint-out | More recoil | all |
| stippled_grip | Textured grip | Stippled Grip | Less sway, recoil recovers faster | Slower sprint-out | all |
| weighted_grip | Weighted grip | Weighted Grip | Steadier first shots | Slower equip | all |

Totals: 11 + 8 + 7 + 7 + 5 + 6 + 6 + 5 + 4 = **59** (18 existing + 41 new). Class limits leave roughly 40–50 per
gun for rifles/SMGs and fewer for pistols and shotguns — the architect should run the count per gun in the Lune
test that attachments-v2 already plans. Of the 41 new items, about 26 are pure multipliers on existing fields and can
ship first (count by this doc's author, to be re-checked by the architect); the **NEW** ones (toggle zoom, glint, thermal outline, tilt sight, bipod, bayonet, beams/lights, burn, quiet
on minimap, movement speed) are a second phase.

Eleven of the 18 existing items have no downside today (`pinpoint`, `flash_cage`, `choke`, `fore_grip`, `snap_grip`,
`laser_dot`, `quick_mag`, `deep_pockets`, `heavy_rounds`, `punch_rounds`, `glide_stock`). attachments-v2 says "every
attachment is a trade-off"; the "(add: …)" cells are suggestions for the balance pass, not value changes.
