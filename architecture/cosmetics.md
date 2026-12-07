# Cosmetics: locker, kill auras, blade skins and the shop — design

Status: **APPROVED** 2026-12-07 (owner set the Robux range: "make it 400-1000 robux"). Owner request 2026-12-07: "add more cosmetics in the profile area to
make the game more grindable, add also a skin system like you can see the kill aura like black purple or black red and
it's like chakra or [anime] pressure, and some skins with Robux, like instead of the katana [a famous anime swordsman's
katana] or [a famous anime soul-reaper sword] with its pressure on it" + "add to the swords its own cosmetics depending
on the theme". All of it is our own design [ROBLOX] / [HYPOTHESIS]; nothing comes from BO3.

## The IP rule (why the names below are original)

Named anime weapons and characters belong to their owners. CLAUDE.md rules 5–6 forbid using other people's names and
art, and selling an item that copies them for Robux would risk the item, the game and the account
[VERIFIED — Roblox IP Guidelines (S99): unauthorized IP is prohibited and removed; repeat infringers are suspended;
crediting the creator does not make a copy OK]. So every skin is **inspired by the feel** (cursed black katana, giant black cleaver, spirit pressure)
with **our own name, shape and colours**. Never in the game: the original names, signature shapes copied 1:1, logos,
character names.

## What the player gets

### 1. LOCKER (new menu button, replaces nothing; next to PROFILE)

```
┌──────────────────────────────────────────────────────────────────────────┐
│ LOCKER                                          BLOOD SIGILS: 1 240  [←] │
│ [ AURAS ] [ BLADES ] [ TITLES ] [ KILL FX ] [ EMBLEMS ]                  │
│ ┌───────────────────────────────┐  ┌─────┐┌─────┐┌─────┐┌─────┐┌─────┐  │
│ │                               │  │ ✔   ││     ││ 🔒  ││ 🔒  ││ R$  │  │
│ │      3D preview: your         │  │Ember││Void ││Abyss││Crim-││Over-│  │
│ │      character with the       │  │Haze ││Coil ││Halo ││son  ││lord │  │
│ │      aura / blade on,         │  └─────┘└─────┘└─────┘└─────┘└─────┘  │
│ │      slowly turning           │  ... grid, scrolls                     │
│ └───────────────────────────────┘                                        │
│  ABYSS HALO  · LEGENDARY                                                 │
│  "Black flames with a violet core rise off you after every kill."        │
│  Unlock: 2 000 kills with any gun  (1 412 / 2 000)  ▓▓▓▓▓▓▓░░░           │
│                          [ EQUIP ]   [ PREVIEW IN 3D ]   [ BUY 400 R$ ]  │
└──────────────────────────────────────────────────────────────────────────┘
```

Rarity tiers (frame colour + label, never colour alone): COMMON · RARE · EPIC · LEGENDARY · MYTHIC.

### 2. Kill auras (worn on the character, seen by everyone)

An aura is a set of particles + a light around the character, in three intensity stages:
- **Idle** — faint wisps at the feet.
- **Streak** — after 5 quick kills (ComboService streak) it flares up: taller flames, a ground ring.
- **Pressure burst** — at a 10+ streak or a boss kill: a shock ring on the ground, a short screen-edge distortion for
  the wearer, dust kicked up around them, a low rumble sound. The "overwhelming pressure" feel the owner asked for.

Starting set (names ours):

| Aura | Look | Unlock |
|---|---|---|
| Ember Haze | orange sparks, soft | free (everyone) |
| Void Coil | black smoke spiral with purple core | rank 15 |
| Crimson Tide | black-red flames, red ground ring | 1 000 kills |
| Abyss Halo | black flames, violet core, floating ash | 2 000 kills (LEGENDARY) |
| Storm Mantle | crackling white-blue arcs | finish Story chapter 1 |
| Bloodmoon Pressure | dark red pressure wave + falling ash | shop (Robux, MYTHIC) |
| Hollow Sovereign | black-white aura with a gold rim | shop (Robux, MYTHIC) |

### 3. Blade skins (on the katana, each with its own theme package)

A blade skin changes the katana's **model, swing trail, hit spark, kill burst, idle effect and swing sound**. Stats
never change.

| Blade | Theme | Package | Unlock |
|---|---|---|---|
| Grave Steel | plain dark steel | grey trail | free |
| Ashen Fang | burned bone-white blade | ash trail, ember sparks | 300 katana kills |
| Triad Oath | three-blade set: when equipped, two spare blades float behind your back (cursed black + white + red) | black-purple trail, slash marks left in the air for 0.5 s | 1 500 katana kills (LEGENDARY) |
| Grim Cleaver | huge black cleaver-blade, red edge | black-red crescent trail, red pressure crackle on idle | shop (Robux, MYTHIC) |
| Soul Reaver | white spirit blade with a blue glow | glowing blue cut lines that hang in the air, spirit-wisp kill burst | shop (Robux, MYTHIC) |
| Devil's Tithe | red-hot jagged blade | fire trail, ember explosion on kill | katana Devil camo |

Blade + aura combos: when a blade and an aura share a theme (e.g. Triad Oath + Void Coil), the trail picks up the
aura's colour — a small "set bonus" in looks only.

### 4. More profile cosmetics (grind)

- **Titles** under your name (scoreboard, profile card, lobby name tag): "Gravewalker", "Bell-Ringer", "Seal-Breaker"…
  from ranks, kill counts, story, Soul Seals, bosses.
- **Kill FX** (what a zombie does when you kill it): ash crumble, blood mist, purple dissolve, burst into embers.
- **Emblems** (small icon next to your name and on the banner).
- Banners already exist (D-109): add 10 more, some tied to auras / blades.

### 5. Currency and shop

- **Blood Sigils** — earned by playing (per round survived, per boss, daily challenges, rank-ups). Buys COMMON–EPIC
  items in the LOCKER. Never sold for Robux (keeps grinding meaningful).
- **Robux** — only for MYTHIC cosmetics, as **one pass per item** (research/roblox/cosmetics-monetization.md: passes
  are Roblox's one-time permanent purchase; Roblox keeps ownership, no receipt edge cases). Ownership is checked live
  (`UserOwnsGamePassAsync`) and **never saved**, so free trials and refunds work (S97).
- LEGENDARY items are **only earnable** (bragging rights cannot be bought).

## Robux prices (owner range 400–1000 R$)

| Item | Kind | Price |
|---|---|---|
| Soul Reaver | blade | 400 R$ |
| Grim Cleaver | blade | 600 R$ |
| Bloodmoon Pressure | aura | 800 R$ |
| Hollow Sovereign | aura | 1 000 R$ |

Prices live in `CosmeticsConfig` and on the developer products; the owner can change them any time.

## Rules (ethics + fairness)

- Cosmetics only: no stats, no damage, no speed, no points from anything bought.
- No loot boxes / random paid rolls; every price is shown up front; no fake timers.
- Effects respect the graphics setting (`MenuState.effectDensity`) and are capped in PvP so they never hide a player.

## Roblox design (summary)

| Module | Side | Job |
|---|---|---|
| `shared/CosmeticsConfig` | both | every item: id (stable, saved), kind, name, rarity, unlock (fact + amount, or `sigils`, or `robux` product id), theme |
| `shared/CosmeticsLogic` | both | pure: is unlocked (facts), can buy with sigils, equip rules, combo theme (Lune-tested) |
| `server/CosmeticsService` | server | owned / equipped per player in the profile store, equip + sigil purchase remotes (validated), replicates equipped ids as player attributes |
| `server/ShopService` | server | pass prompts + live ownership checks for the MYTHIC items (`UserOwnsGamePassAsync`, never saved) |
| `client/Cosmetics/AuraFx` | client | builds and animates every player's aura from their attribute; stages from the streak attribute |
| `client/Cosmetics/BladeFx` | client | blade model swap + trail / hit / kill effects on the katana (viewmodel and third person) |
| `client/MainMenu/LockerPanel` | client | the LOCKER screen with the 3D preview |

Models: blade meshes from Sketchfab (CC BY / CC0, content-pipeline skill: licence check, credit in CreditsConfig) or
built from parts; auras from particles (built-in textures first, then licensed flipbooks).

## Build order (after approval)

1. ~~Research~~ done 2026-12-07: `research/roblox/cosmetics-monetization.md` (S96–S99).
2. CosmeticsConfig + CosmeticsLogic + tests; CosmeticsService (save, equip, sigils).
3. AuraFx (3 stages) + 3 auras; LOCKER panel (auras tab) — first playable slice.
4. BladeFx + 3 blades (free, earnable, one shop item as a test with a test product).
5. Titles, kill FX, emblems, more banners; sigil earning.
6. ShopService with real passes (created on the dashboard or via Open Cloud, with owner OK; ids into CosmeticsConfig).
7. QA: remote exploit test, PvP visibility check, performance with 8 players wearing MYTHIC auras.

## Needs from the owner

- Approve (or change) the LOCKER, the item lists and names, and the rule "LEGENDARY = earn only, MYTHIC = Robux".
- ~~Prices~~ owner 2026-12-07: **400–1000 R$** per MYTHIC item.
