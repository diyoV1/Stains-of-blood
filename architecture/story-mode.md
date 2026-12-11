# Story mode — design (APPROVED by the owner 2026-12-06, built as D-107)

Owner choices (2026-12-06): a **separate STORY mode in the menu**; the story is told through **messages on the tracker
phone** (D-104); the **first chapter is Hollowmere**. Original story, names and characters `[HYPOTHESIS]` design.
BO3 main quests were not researched for this (they are map scripts and nothing is copied); the shape is a generic
"guided objectives + finale" mission.

> **Update D-130 (2026-12-10), story v3:** steps in `StoryConfig` may also have `act`, `talk`, `mid`, `beats`, `music`,
> `checkpoint`, `when`; new kinds `choice`, `stalk`, `escape`. Server: `StoryService` (events `act`, `say`, `beat`,
> `choice`, `chosen`; remote `Story.Choice`, 1 or 2, one vote per player, only while open). Client: `StoryDirector`.
> Cutscene shots have `roll`, `hand`, `dof`, `fov2`, `snap`; fx `impact`, `slam`, `shoot`, `burst`, `riser`, `black`, `music`.
> Studio testing: `ServerStorage.StoryDevSkip:Fire()` finishes the current step.

> **Update D-128 (2026-12-07):** three chapters (Hollowmere, Zone-7, Ashfall Depot), 3D cutscenes (`CutsceneConfig`,
> `CutsceneService`, `client/Story/*`), new mission kinds (terminals, hold, carry, hunt), Blood rewards per mission, squad
> XP bonus. The whole arc: 1911 the Abbot finds the Heart under Hollowmere, it splits, one half falls on the hill that
> becomes Zone-7; the Collector gathers both halves at Ashfall; the squad burns it in the furnace. See decisions D-128.

## 1. The story (Chapter 1: "The Hollow Bell")

- **Setting** (from `maps/hollowmere/plan.md`): a chapel on a fog hill. The monks of the *Choir of the Hollow Bell*
  dug into an old ossuary and rang their bell to "open the hollow". Something answered.
- **The contact: "THE SEXTON".** An unknown number texts your phone the moment you arrive. He says he is the last bell-
  ringer, hiding in the crypt, and that the Choir's Abbot let a **Blood Heart** into the world. He guides you step by
  step: get the power back, find the Saint's Bones, wake the Ossuary, ring the bell, feed the sigils, go down.
- **Twist (the last texts):** each step was opening the Hollow wider. The Sexton served the Abbot all along and needed
  living hands to do the work. The **Blood Abbot** rises (the existing blood-rite fight, D-092). You win by killing it
  in the Blood Pit.
- **Ending:** the Heart breaks and the fog lifts. One last text from an unknown number reads
  *"Zone-7. The core is beating."* That's the hook for Chapter 2.

## 2. Chapter 1 steps (in order)

Each step shows on the phone (MESSAGES + the radar target) and as the "next goal" line. Zombies keep spawning the
whole time (rounds run as normal, no round cap).

| # | Step | How it works | New or existing |
|---|---|---|---|
| 0 | Arrival | Phone buzzes: intro texts. | new (messages) |
| 1 | Survive the first night | Reach round 3. | existing rounds |
| 2 | Restart the bell engine | Turn on the power. | existing power switch |
| 3 | Find the 3 Saint's Bones | Collect them; the phone tracks them. | existing map quest (D-096) |
| 4 | Wake the Ossuary | Charge the altar, defend it. | existing |
| 5 | Take the Bone Lance | Claim the wonder weapon. | existing |
| 6 | Ring the Hollow Bell | Hold the prompt at the bell, then **survive 60 s** of a heavy horde around the tower. | **new** |
| 7 | Feed the three sigils | Three blood sigils light up in different zones. Each one needs **12 kills close to it** (souls fly into it). | **new** |
| 8 | Go down | The blood-rite harvest (souls kneel at the start), then the **Blood Abbot** fight in the Blood Pit. | existing D-092, started by the story instead of round 25 |
| 9 | Ending | Epilogue screen (texts, team stats, time), **CHAPTER 1 COMPLETE**, story XP reward, back to the menu. | **new** |

Fail: everyone down = the usual game over, then "RETRY CHAPTER" (from the start; checkpoints are a later option).

## 3. Roblox architecture

- **`shared/StoryConfig`** (pure, Lune-tested): chapters → ordered steps `{ id, kind, params, title, messages }`.
  Kinds: `round` (reach round N), `power`, `quest_items`, `quest_charge`, `quest_claim`, `bell` (prompt + defend
  time), `sigils` (count, kills each, radius), `rite`, `ending`. Logic: next step, progress text, message list.
- **`server/StoryService`** runs only when ReplicatedStorage `GameMode = "Story"`. It listens to existing signals
  (RoundStarted, GameState PowerOn, QuestStage, claim, Ritual State, Victory), and runs the two new step kinds itself
  (bell prompt + timed horde through SpawnService's existing budget; sigil parts + kill counting from
  DamageService.ZombieDamaged positions). Publishes `ReplicatedStorage.Story` attributes (Chapter, Step, Title,
  Progress) and tags the current target part `SoB_Objective` with priority -1 (the phone shows it first). Sends texts
  with RemoteEvent `StoryMessage` (server → clients only, no client input).
- **Rite trigger:** BossService/RitualService get a `beginByStory()` path; in Story mode the round-25 trigger is off.
- **Phone (client):** a buzz + a small message pop-up at the screen edge, even with the phone down. A **MESSAGES**
  view on the phone (the chat log; the radar stays on the main view).
- **Menu:** PLAY → **STORY** card → chapter list (Chapter 1 open; Chapter 2 "coming soon") → difficulty → loads
  Hollowmere with `GameMode = "Story"` (MapSelect.Choose gets a mode argument, validated by whitelist).
- **Ending:** `StoryEnding` client screen; ProfileService saves `StoryDone_1` and pays the story XP once per player.
- **Security:** clients send no story input except existing prompts (server-checked). StoryMessage is server → client.

## 4. Build order (one commit each)

1. StoryConfig + tests. 2. StoryService steps 0–5 + 8–9 on existing systems + messages + phone pop-up. 3. Menu
STORY card + mode flag. 4. New steps 6 (bell) and 7 (sigils). 5. Ending screen + save + XP. 6. Docs, decisions D-107.

## 5. Limits / trade-offs

- Text only (no voice) until audio is uploaded. A cut-scene feel comes from screen fades and camera holds, not
  animated characters.
- Without checkpoints, a wipe at the Abbot means a full replay (about 25–40 min, HYPOTHESIS). Checkpoints can come later.
- Not testable in Studio by Claude until the Studio MCP connects. The owner has to play it.

## 6. Chapter 4 "The Last One" and chapter locks (D-139)

- **Locks:** `StoryConfig.logic.unlocked/allowed`; checked on the server in `MapSelect` and `PartyService`, shown in the menu. A chapter opens when the one before it is finished. The owner can open any.
- **Map key:** Chapter 4 reuses Hollowmere; its key is `Hollowmere#4` (`mapKey` / `splitKey`).
- **Turned:** the player attribute `Turned` is fever, husk or boss. `TurnedService` spawns the friends as NPCs that shoot, filters damage so nobody is downed, and owns the boss bar and power cooldowns. Claws use the normal Stab remote.
- **The boss bar always empties** (shots, then a 150 s limit): the fight is meant to be lost.
