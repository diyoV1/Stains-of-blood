# Cosmetics v2 — Infernal Codex, devil-tier effects, kill FX, LOCKER v2

Status: **APPROVED** 2026-12-07 (owner pre-approval: "make sure all of these are done"; recommended options picked by
Claude per the owner's standing autonomy preference). Extends `architecture/cosmetics.md` (D-118) and
`architecture/ui/home-lineup-locker.md` (D-119). Cosmetics never change stats.

Owner request 2026-12-07: effect pictures not expressive; can't move the character while viewing; can't see details;
see effects without pressing STREAK; kill FX must work for players; "really good devil cosmetics"; "take the holy
dictionary and make the game more grindable"; characters look goofy; gunsmith like COD (separate doc:
`research/game-design/gunsmith-layout.md` → attachments v2 build).

## 1. Infernal Codex (the grind)

"Holy dictionary" is read as the *Dictionnaire Infernal* (J. Collin de Plancy, 1818/1863), a **public-domain** catalogue
of demons. Only the demon *names* and one-line folklore ideas are used; all art, effects and text are ours. No real
religious symbols (no pentagrams, inverted crosses, scripture) — sigils are original glyphs. [HYPOTHESIS] design.

- 12 **demon pages**, each a themed **set** (aura + kill FX + title + emblem; some add a blade skin).
- Every set piece is earned by a challenge on saved stats (kills, headshots, revives, rounds, wins, katana kills,
  games, rank, story, seals); page difficulty climbs from Ukobach (first evening) to Baal (hundreds of hours).
- Finishing every page of the codex unlocks **The Morning Star** set (earn-only, cannot be bought).
- LOCKER gets a CODEX tab: pages, each with its 4–5 rewards and progress bars.
- Sets stack visually: wearing the aura and kill FX of the same demon adds that demon's extra (e.g. wings) — looks only.

## 2. Devil-tier effects (AuraFx extras)

Items may list `fx` extras on top of the particle aura: `wings` (two smoke/flame wing emitters on the back), `horns`
(two neon horns + heat shimmer above the head), `crown` (a floating ring of flame), `chains` (orbiting chain links),
`cracks` (glowing ground cracks around the feet), `eyes` (glowing eyes), `flies` (a buzzing swarm), `halo` (dark halo
ring). Density follows the graphics setting and is halved in PvP.

## 3. Kill FX for players

Server `KillFxService`: on each kill credited to a player (zombie kill in DamageService, player kill in
DeathmatchService) it reads the killer's worn kill FX (`Cos_killfx`) and fires one RemoteEvent `KillFx` to all clients
`(itemId, position, headshot)`. Rate-capped (8 per player per second). Clients play the effect at the position
(new `KillFx` client module). FX: ash, blood mist, void dissolve, embers + new hellfire pillar, soul rip, chain drag,
smite (lightning), flies, devil skull.

## 4. LOCKER v2

- Tiles: animated, tinted particle textures (the same fire / smoke / spark textures the effect uses) instead of flat
  gradients; rarity glow; MYTHIC tiles shimmer.
- Preview controls: drag to turn, scroll / pinch to zoom, view buttons FULL · FACE · FEET; stage buttons CALM ·
  STREAK · PRESSURE that **hold** the stage (pressure repeats the burst every 3 s); WALK toggles the avatar walking a
  small circle so trails and wings show in motion.
- Kill FX tab: a dummy zombie on the stage is "killed" every 2.5 s with the picked FX.
- Characters: R15 rig forced (from the player's HumanoidDescription) so animations play; a two-handed low-ready gun
  pose and slight turn instead of the stiff one-hand R6 hold.
