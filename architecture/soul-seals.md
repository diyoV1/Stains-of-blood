# Soul Seals (SS) — design

Status: **APPROVED** by the owner (2026-12-06: "yeah start on that", after picking the name Soul Seals and "Hollowmere
first"). Decision row: D-114. Our own design [HYPOTHESIS]; the shape (hidden steps, trials, mini-bosses, a reward helper)
follows the idea of BO3 main quests ("easter eggs") [STOCK feature], with no BO3 content.

## What the player does

1. **Find a seal.** From round `AWAKEN_ROUND` (8), five Soul Seals wake on Hollowmere. Each is a faint glowing sigil on
   the floor of a different zone (not the start zone), in its aura colour. They are not on the phone until found.
2. **Break it.** Hold E at a sigil (`BREAK_HOLD` s). Every living player is pulled into that seal's **soul room**, a
   separate arena built far from the map in the seal's aura:

   | # | Seal | Aura | Item (3D model, Sketchfab CC BY) |
   |---|---|---|---|
   | 1 | Drowned Seal | dark blue | Drowned Lantern |
   | 2 | Wrath Seal | dark red | Wrath Heart |
   | 3 | Blood Seal | crimson blood | Cradle Child (a small zombie baby) |
   | 4 | Hex Seal | purple | Hex Doll |
   | 5 | Void Seal | black | Void Skull |

3. **Clear the room.** `WAVES` waves of aura-tinted zombies (count grows with players and with each seal already
   broken). Map spawning is paused and the map's zombies are put back into the round's count, so nothing is lost.
4. **Kill the warden.** A big mini-boss in the aura's colour: normal chase and swipe, plus a **soul pulse** every few
   seconds (a warning ring on the floor, then damage inside it). Its health scales with players.
5. **Take the item.** The warden drops the seal's item on the altar. Hold E to take it. Everyone goes home a few
   seconds later. The item is held by the team (shown in the HUD line and the phone).
6. **Summon the soul.** When all five items are taken, a **Soul Altar** rises at the start spawn. Hold E there
   (`SUMMON_HOLD` s): every player gets a **Soul Companion** for the rest of the game, a floating ghost with a gun that
   shoots the nearest zombie it can see. Finishing also saves `SoulSeals = 1` on every player's profile (with rank 60
   this unlocks the GOAT camo, D-113).

A trial is lost when everyone in it is down. The players go home, the seal closes, and it can be tried again after
`RETRY_DELAY` s.

## Roblox design

| Piece | Where | Job |
|---|---|---|
| `SoulSealsConfig` | shared, pure | seals, colours, numbers, pure rules (wave size, boss health, companion damage) |
| `SoulRoom` | server | builds a seal's arena (floor, rim, pillars, altar, aura lights) at `ROOM_ORIGIN` |
| `SoulSealsService` | server | sigils, prompts, trial state machine, warden pulse, items, altar, companions |
| `SoulSealsFx` | client | aura lighting while inside (Player attribute `InSoulRoom` = seal number), pulse rings, companion shots, item pickup |

- Only on Hollowmere (`ReplicatedStorage.CurrentMap == "Hollowmere"`).
- State on `ReplicatedStorage.SoulSeals` (attributes `Taken` = bitmask, `Active` = seal number or 0, `Wave`,
  `Summoned`) + RemoteEvent `Event` (server → clients only: "pulse", "shot", "taken", "summon").
- Server-authoritative: prompts are ProximityPrompts (the server checks reach), damage goes through `NPCService.damage`
  and `PlayerStateService.damage`. No client → server remote.
- Round hooks: `SpawnService.setPaused(true)` during a trial; `RoundService.setHold(fn)` keeps a round from ending
  while a trial runs. A new game resets everything.
- Zombies in the room spawn with `SpawnService.spawnAt` (outside the budget) and use the normal AI (the room floor is
  flat, so pathfinding works).
- Companion: one anchored model per player, moved every frame on the server near the player's shoulder; it fires every
  `COMPANION_FIRE` s at the nearest zombie within `COMPANION_RANGE` with line of sight. Its kills pay no points (it
  can't be used to farm).
- Budget: at most one trial at a time; at most 4 companions; room zombies capped by `Config.ZOMBIE_AI_LIMIT`.

## Limits and trade-offs

- The room is a separate arena, not built into the Hollowmere geometry: one builder works for any map later, and the
  greybox map files stay untouched. The cost: the rooms are "elsewhere", not physical rooms in the town.
- Everyone is pulled in, so co-op players share the trial (no one stays behind with the map's zombies).
- Item models come from Sketchfab (CC BY), with a code-built stand-in if a model fails to load.
