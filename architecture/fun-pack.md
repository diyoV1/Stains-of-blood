# Fun pack: power-ups, special zombies, wonder weapon, side quest, combos, visible lean

> Status: BUILT — owner pre-approved all six with the recommended defaults (2026-12-03: "do all of them and auto accept
> recommended"). Decisions D-043 … D-048. Unit-tested; partly checked in Studio (see "Studio check" below).

Every system follows the project pattern: pure rules + data in `implementation/shared/` (Lune tests), one server service,
presentation-only client code, hooks wired in `server/Main.server.luau` so services do not depend on each other.

## 1. Power-up drops (D-043)
- **BO3:** score-threshold + 3 % drop cycle, 4 per round, five base power-ups (research/zombies/powerups.md, [DECOMP]).
- **What it achieves:** surprise "lucky break" moments and comebacks; a reason to fight over a pickup.
- **Roblox difference:** no `player_volume` entities → "playable" = inside a ZoneVolume marker. Units not converted (D-002).
- **Build:** `PowerupConfig`, `PowerupLogic`, `server/PowerupService`. Hooks: `EconomyService.setPointScalar` (Bounty ×2),
  `DamageService.setDamageModifier` (Deathtouch), `PowerupService.setHooks` (Rebuild ↔ BarricadeService),
  `WeaponService.refillAllReserves` (Resupply). HUD: `client/Hud/FunHud` (timers from `GameState.PowerupEnd_<id>`, banner
  from `PowerupRemotes.Grabbed`).
- **Trade-offs:** Rebuild restores every window instantly (BO3 animates near ones). Pickup animation runs on the server at
  10 Hz (≤ 5 parts, cheap). The boss ignores Deathtouch (our choice).

## 2. Special zombies (D-044) — our design
- **BO3:** special enemies are map content, not researched; nothing copied.
- **Build:** `ZombieVariantConfig`, `ZombieVariantLogic`, `server/VariantService`. `SpawnService.setSpawnDecorator` calls
  `VariantService.decorate` on regular spawns only (never the boss) BEFORE the AI registers the zombie.
  `NPCService.applyVariant` sets health, scale, a coloured Highlight and the `SpeedMult` / `DamageMult` / `ForceSprint`
  attributes; the AI reads `ForceSprint` on registration. Variant models are destroyed instead of pooled.
- **Types:** Sprinter (R3+, fast, fragile, always runs), Bloater (R5+, bursts 0.6 s after death: hurts players through last
  stand and other zombies), Ironhide (R8+, ×2.5 health, big, hits hard). 6 % special at R3, +1.5 %/round, cap 30 %.
- **Trade-offs:** reuse of the boss scaling path; no new animations (crawlers were dropped: they need new animations).

## 3. Wonder weapon "Arc Caster" (D-045) — our design
- New attack type `"chain"` in `DamageService`: a bullet ray, then the bolt jumps to the nearest zombie within 14 studs of
  the last victim (line of sight needed), up to 5 jumps, ×0.8 damage per jump (`WeaponMath.chainTargets / chainDamage`).
  `WeaponRemotes.ChainFx` → every client draws jagged arcs (`WeaponController`).
- New rarity tier `mythic`: no box weight, no wall price → only from the side quest. The Blood Forge twin jumps 3 more times.

## 4. Side quest "The Conduit" (D-046) — our design
- 3 Storm Cells at the start of each game in 3 different zones (on open floor near the bottom of the zone volume, 6 studs
  of headroom), the Conduit in front of the first player spawn. Maps can place them by hand with a BasePart attribute
  `QuestSpot = "cell"` / `"altar"`.
- Collect 3 → charge 40 s while someone stands within 16 studs (drains at 25 % speed when nobody does) → a free power-up
  drops and each player may take one Arc Caster per game. Prompts use F (E is the right peek).
- `QuestConfig`, `QuestLogic`, `server/QuestService`; HUD line in `FunHud`.

## 5. Combos / style points (D-047) — our design
- Kill streak (kills < 3 s apart: 5 / 10 / 20 / 35), multi-kill (same shot id), 3 headshot kills in a row, close call
  (kill at ≤ 30 % health, 5 s cooldown), melee label. Small bonuses through `EconomyService.award` (Bounty doubles them).
- `ComboConfig`, `ComboLogic`, `server/ComboService`; `EconomyRemotes.ComboFx` → `FunHud` popups. Going down resets it.

## 6. Visible lean (D-048)
- `client/Movement/LeanReplicator` sends the peek as a whole number −10…10 on `LeanRemotes.LeanIntent`
  (UnreliableRemoteEvent, on change, ≤ 10/s, plus a 1 s refresh against packet loss). `server/LeanService` validates
  (`PeekLogic.sanitize`: type, finite, whole, range; 20/s cap; 0 when not Alive) and writes the character attribute `Lean`.
  Every other client rolls that character's waist 16° (neck back half) locally. Cosmetic only.

## Security notes
- New client → server remote: only `LeanIntent` (validated, rate-limited, cosmetic). Every other new remote is server → client.
- Quest prompts re-check alive + distance + stage on the server. Power-ups are grabbed by server distance checks only.

## Studio check (2026-12-03, test arena, solo)
Checked live: all services start without errors; Bounty doubled a 50-point award to 100 and showed a 30 s timer;
Deathtouch killed a round-30 zombie (7000 hp) with one pistol shot; Purge cleared the horde and paid 400; Arc Caster killed
6/6 clustered zombies (1 hit + 5 jumps); a Bloater had ×1.4 health and a glow, and its burst killed the zombie next to it;
LeanIntent accepted 7 → `Lean` 0.7 and rejected 99; quest cells landed on the floor; HUD timer/quest line render.
NOT checked: quest prompts (no prompt — not even the existing door prompt — appeared while Studio was driven remotely),
the lean seen by a second player (needs 2 clients), Resupply / Rebuild in play, combo popups on screen.
