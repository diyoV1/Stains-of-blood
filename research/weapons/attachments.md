# Weapon attachments (BO3 Gunsmith + Zombies weapon kits)

> Status: DRAFT · Last updated: 2026-12-06 · Author/agent: bo3-researcher
> Overall confidence: HYPOTHESIS (attachment list STRONGLY SUPPORTED; numbers are [COMMUNITY] multiplayer values; Zombies availability per attachment mostly UNKNOWN)

## 1. Subject

Every weapon attachment in Call of Duty: Black Ops III (T7): the multiplayer Gunsmith list, what each does, which weapon
classes take it, and what is known about Zombies weapon kits. Mapped onto our attachment system
(`implementation/shared/AttachmentConfig.luau`, D-110). BO3 names are for reference only and must not appear in the game
(CLAUDE.md rule 6).

## 2. Explanation

BO3 multiplayer gives each gun a weapon level; levels unlock attachments one by one. Up to 3 attachments on a primary
(more with Pick 10 wildcards); only one optic at a time. Zombies has **weapon kits**: before a match you pick
attachments (and camo) per gun, and the gun comes with that kit however you get it (wall, box, start). Kit slots and
attachments unlock through the same weapon-level system. Which attachments the Zombies kit menu offers, and whether their
stat effects are the same as in multiplayer, is not stated by any source we could read.

### Summary table

Class keys = our `CLASS` values: R rifle, S smg, L lmg, M marksman (BO3 sniper), SG shotgun, P pistol.
"Ours" = existing id it maps onto, or a proposed new id. Confidence of BO3 effect text: [COMMUNITY] STRONGLY SUPPORTED
where two pages agree, else [COMMUNITY] HYPOTHESIS. All Roblox multipliers are [HYPOTHESIS].

| # | BO3 name (ref only) | Slot | BO3 classes (S84) | BO3 effect (MP, [COMMUNITY]) | In ZM kit? | Ours / proposed name | Suggested mapping [HYPOTHESIS] | New system? |
|---|---|---|---|---|---|---|---|---|
| 1 | Reflex | optic | R S L SG P | Red-dot style sight; no stat numbers given | UNKNOWN (likely) | `pinpoint` Pinpoint Sight | keep `SPREAD_ADS` 0.75 | no |
| 2 | ELO | optic | R S L M SG P | Floating illuminated dot ("Emitted Light Optic"); no stats | UNKNOWN; named in a ZM guide snippet (S87) | `pinpoint` (alt reticle, cosmetic) | same as pinpoint | no (reticle choice = cosmetic) |
| 3 | Recon | optic | R S L M | Higher zoom (ACOG-like); +5% centerspeed; idle sway −90% | UNKNOWN (likely) | `long_glass` Long Glass | keep; optional `RECOIL_ADS_MULT` 0.95 | no |
| 4 | Varix 3 | optic | R S L M | Toggle 1x / 3x with melee while aiming; +10% centerspeed | Likely: zm script handles `dualoptic` (S01) | NEW `twin_zoom` "Twin-Zoom Sight" | `ADS_FOV` 1.0 / 0.6 toggle, `RECOIL` 0.92 | YES: zoom toggle input + second FOV field |
| 5 | BOA 3 | optic | R S L SG | Sight glows red on enemy, blue on friend; +10% centerspeed; slightly more zoom than Reflex | UNKNOWN | NEW `hunter_sight` "Hunter Sight" | `ADS_FOV` 0.95, `RECOIL` 0.92 | YES: in-sight target highlight (client) |
| 6 | Thermal | optic | R L M | Coloured thermal view, open sides; highlights heat signatures | Likely: fandom has a Zombies ADS screenshot caption | NEW `heat_scope` "Heat Scope" | `ADS_FOV` 0.7, `ADS_TIME` 1.2 | YES: thermal view (client highlight / colour grade) |
| 7 | Ballistics CPU | optic slot (replaces optic) | M only | Reduces idle sway when aiming; not an optic, removes any optic. BO2 version also shows range (S84) | UNKNOWN | NEW `range_computer` "Range Computer" | `VM_SWAY_GAIN` 0.7 (closest field) | YES: idle-sway field + range readout |
| 8 | Suppressor | muzzle | all | Range cut by class: most R −65% (2 rifles −30%), LMG −90%, SMG/P −30%, 3 SG −30% (min range kept), 1 SG −10% pellet dmg, M none. Works with Long Barrel. MP stealth effects | UNKNOWN (likely) | `hush_can` Hush Can | keep; BO3 penalty much bigger than ours (0.9) | no |
| 9 | Long Barrel | barrel | R S SG P | Most R +100% range (2 rifles +13%/+30%); SMG +25% min-damage range; SG +13% range but −20% min damage; P +13% | UNKNOWN; named in a ZM guide snippet (S87) | `long_barrel` Long Barrel | keep | no |
| 10 | Rapid Fire | barrel | R S L M SG | +6.38% fire rate on most guns; ~9.9% on some burst/semi guns; table of RPMs per gun | UNKNOWN; named in a ZM guide snippet (S87) | `rapid_barrel` Rapid Barrel | `RPM` 1.15 now; BO3-like value 1.065 | no |
| 11 | Grip | underbarrel | R S L | Recoil −7.5% | UNKNOWN (likely) | `fore_grip` Fore Grip | keep (ours −20%) | no |
| 12 | Laser Sight | underbarrel | R S L SG P | BO3 section gives no effect text; console id `+steadyaim` suggests hip accuracy | UNKNOWN; named in a ZM guide snippet (S87) | `laser_dot` Laser Dot | keep | no |
| 13 | Quickdraw | underbarrel/handle | R S L SG P (not M) | Faster aim-down-sight. KN-44 with Quickdraw or Stock: ADS 266 ms (base not given) | UNKNOWN | NEW `snap_grip` "Snap Grip" | `ADS_TIME` 0.75 | no (fits fields) |
| 14 | Stock | stock | R S L M SG | Faster movement while aiming. KN-44: strafe 68% while ADS (57% while firing) | UNKNOWN | **BUILT 2026-12-07** `glide_stock` "Glide Stock" (stock slot, not pistols, 120 kills) | `ADS_MOVE_MULT` × 1.4 (rifle 0.6 → 0.84) | DONE: base ADS walk speed added (rifle 0.6, SMG 0.7, pistol 0.8, LMG 0.5, [ROBLOX] HYPOTHESIS); measured in Studio 9.6 → 13.4 studs/s |
| 15 | Extended Mags | magazine | all | Mag +40% in most cases (KN-44 30→42); more reserve in MP. ZM: Pack-a-Punch gives most guns this look and a bigger mag | Via Pack-a-Punch (S84); kit UNKNOWN | `long_mag` Long Mag | keep (ours +50%) | no |
| 16 | Fast Mags | magazine | all | Faster reloads (KN-44 reload cancel 0.77 s) | UNKNOWN (likely) | `quick_mag` Quick Mag | keep | no |
| 17 | High Caliber | ammo (perk-like) | R P | Headshot multiplier 1.1 → 1.5 (two rifles 1.8). KN-44 page says 1.6 (UQ-045) | UNKNOWN | NEW `heavy_rounds` "Heavy Rounds" | `HEADSHOT_MULT` 1.25 | no (field exists) |
| 18 | FMJ | ammo | R S L M P | More wall penetration, much smaller angle penalty. ZM: Pack-a-Punch gives the FMJ *look* only, no effect | Cosmetic on PaP (S84); kit UNKNOWN | **BUILT 2026-12-07** `punch_rounds` "Punch Rounds" (magazine slot, not shotguns, 200 kills) | `PIERCE` × 2 (1 → 2, whole number) | DONE: bullets go through one zombie, the next takes 75% (DamageService `resolvePiercing`, zombies mode only, walls stop it; no wall penetration) |
| 19 | Dual Wield | other | P (not one pistol), + Special | Two guns: slower move/draw, sometimes lower RPM/damage, double reserve. ZM: some pistols always dual; PaP turns 3 pistols dual | ZM uses it on fixed guns / PaP (S84); as kit pick UNKNOWN | NEW `twin_pistols` "Twin Pistols" | `RESERVE_MAX` 2.0, no ADS | YES: akimbo (two viewmodels, alternate fire, no ADS) |
| 20 | Tri Bolt | other | Special crossbow only | Fires twice per mag (6 bolts) | n/a | not adopted | – | out of scope |
| 21 | LRx3 | optic | Special crossbow only | Recon-like optic | n/a | covered by `long_glass` | – | out of scope |
| 22 | Bayonet | other | Special crossbow only | Melee blade | n/a | not adopted | – | out of scope (melee system) |
| 23 | Sniper | – | – | Cut from the final game | n/a | – | – | – |

Our attachments with **no BO3 counterpart** (original): `flash_cage` (compensator), `choke`, `deep_pockets`,
`light_stock`, `heavy_stock`. Keep them; they are [HYPOTHESIS] designs.

## 3. Evidence

- BO3 attachment set = Reflex, Recon, Varix 3, BOA 3, Thermal, ELO + Quickdraw, Grip, Suppressor, High Caliber, Stock,
  Laser Sight, FMJ, Fast Mags, Extended Mag, Long Barrel, Rapid Fire (KN-44 unlock list, levels 2–18); Ballistics CPU
  and Dual Wield on snipers/pistols; Tri Bolt, LRx3, Bayonet on the crossbow only — [COMMUNITY] STRONGLY SUPPORTED — S84
  (category of 21 pages + per-gun galleries) and S85 (beta list of 12 non-optic attachments, same names).
- Per-class lists (gallery pages for KN-44, Kuda, BRM, Locus, Drakon, MR6, KRM-262, Haymaker 12) — [COMMUNITY]
  HYPOTHESIS (single source) — S84.
- All numbers in the table (Grip −7.5%, Rapid Fire +6.38%, Extended Mag +40%, Suppressor/Long Barrel range changes,
  High Caliber 1.1→1.5, Recon +5% centerspeed / −90% idle sway, Varix/BOA +10% centerspeed) — [COMMUNITY] HYPOTHESIS —
  S84 only, multiplayer only, not cross-checked.
- Zombies weapon kits exist: pick attachments + camo per gun, applied however the gun is obtained; slots/attachments
  unlock by weapon level — [COMMUNITY] STRONGLY SUPPORTED — S84 ("Weapon Kits (Zombies)"), consistent with our D-110
  note "[STOCK] feature".
- Zombies scripts build kit weapons through engine calls (`getbuildkitweapon`, `getbuildkitweaponoptions`,
  `getbuildkitattachmentcosmeticvariantindexes`); the allowed attachment list is not in script — [DECOMP] STRONGLY
  SUPPORTED — S01.
- `add_zombie_weapon` takes up to 6 forced attachments per gun; Pack-a-Punch "swap attachments on reuse" exists but is
  off by default — [DECOMP] STRONGLY SUPPORTED — S01.
- Zombies-side facts: PaP gives FMJ look (cosmetic) and an Extended-Mag look with a bigger mag; dual-wield forced on
  some ZM guns and on 3 PaP pistols; a Thermal ADS screenshot is captioned "in Zombies mode" — [COMMUNITY] HYPOTHESIS — S84.

## 4. Sources and URLs

- S84 Call of Duty Fandom wiki, read as wikitext through the MediaWiki API (`api.php?action=parse`), 2026-12-06:
  Attachment, Category:Call of Duty: Black Ops III Attachments, the 21 attachment pages, Silencer, Fast Mag, Long Barrel,
  Stock, Quickdraw Handle, Weapon Kits (Zombies), Weapon Level, KN-44 (+ /Attachments), Template:CoD12 Attachments and
  7 other `/Attachments` galleries. Normal page fetch was blocked earlier (HTTP 402, S27); the API worked.
- S85 mp1st.com BO3 beta list (https://mp1st.com/?p=76110) — names only.
- S86 Prima Games BO3 eGuide attachments pages — INACCESSIBLE: HTTP 403.
- S87 gamezo.gg BO3 Zombies attachment guide — INACCESSIBLE: HTTP 526; search snippet only.
- S01 ate47/bo3-source `_zm_weapons.gsc`, `_zm_pack_a_punch.gsc`, `_zm_pack_a_punch_util.gsc`, `_zm_magicbox.gsc`.

## 5. Relevant code references

- `scripts/zm/_zm_weapons.gsc :: add_zombie_weapon` (forced-attachment list, max 6), `:: switch_from_alt_weapon`
  (special case for the `dualoptic` attachment), `:: random_attachment` / `:: add_attachments` (PaP attachment swap).
- `scripts/zm/_zm_pack_a_punch.gsc` (PaP reads the player's kit via `getbuildkitweapon`).
- `scripts/zm/_zm_pack_a_punch_util.gsc :: enable_swap_attachments / can_swap_attachments` (default off).
- `scripts/zm/_zm_utility.gsc :: spawn_buildkit_weapon_model` (box/PaP show the kit model).

## 6. Verified behaviour

None. Nothing here is checked against Mod Tools data (S02) or the game (S03).

## 7. Assumptions

- Multiplayer numbers are only a *direction* hint; Zombies values may differ (fandom says Extended Mag behaves
  differently in Zombies). Our multipliers stay [HYPOTHESIS] tuning for feel.
- BO3 has no fixed slot names; slots in the table are ours (6 slots + "ammo"/"other" for new kinds).

## 8. Unknowns

- UQ-045: High Caliber headshot multiplier 1.5 vs 1.6 (two pages of S84 disagree).
- UQ-046: exactly which attachments the BO3 Zombies kit menu offers, how many kit slots, and whether effects match MP.
  Needs the attachment tables in Mod Tools (S02, likely `gamedata` weapon/attachment tables — location UNKNOWN) or
  in-game observation (S03).
- Base ADS times / move speeds behind the KN-44 numbers (266 ms, 68%) — UNKNOWN.
- Laser Sight's BO3 effect — UNKNOWN (no text on its BO3 section).

## 9. Roblox implementation considerations

How BO3 does it: per-gun kits picked in a menu, engine builds the weapon variant. Purpose: player expression and
progression per gun. Roblox: we already have the same idea (D-110: kill-unlocked, ≤3 per gun, one per slot,
`Logic.apply` multiplies `WeaponDef` fields on server and client).

**Fit current fields (data-only additions):** `snap_grip` (ADS_TIME), `heavy_rounds` (HEADSHOT_MULT; classes rifle,
pistol). Slot choice: put `snap_grip` in `underbarrel` or `stock`, `heavy_rounds` in `magazine` — or add an `ammo`
slot (changes `SLOTS`, menu and save data; architect call).

**Need new fields or systems:**
- `glide_stock`: new `ADS_MOVE_MULT` field and a client movement hook (Humanoid WalkSpeed while aiming); there is no
  ADS slowdown today, so this first needs a base ADS walk-speed rule.
- `punch_rounds`: bullet path through N zombies (today `PIERCE` is used for `ATTACK == "beam"` only in
  `DamageService`), optional thin-wall penetration; `Logic.apply` only multiplies, so an additive mode is needed.
- `twin_zoom`: second FOV value + an input to toggle while aiming.
- `hunter_sight`, `heat_scope`: client-only highlight of zombies inside the ADS view (Highlight instances / colour
  correction); budget cost on phones; never server-trusted.
- `range_computer`: idle-sway field (our sway is look-driven only) and a distance readout UI.
- `twin_pistols`: akimbo — two viewmodels, alternate firing, no ADS, double reserve; biggest job; only for pistols.

Trade-offs: BO3 MP effects are small (+6% RPM, −7.5% recoil); ours are larger to be felt in a short Roblox session —
keep that, but cap stacked multipliers. Names avoid optic model names and BO3 branding.
