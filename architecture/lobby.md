# Lobby, party and quick match — design

Status: **PROPOSED** (waiting for owner approval). Owner request 2026-12-07: "a lobby system so you invite your friend,
you see them in lobby then start the game, or you can find a random server"; owner chose the **full lobby** (separate
lobby place) with a **3D lobby room**. Research: `research/roblox/lobby-and-matchmaking.md`. All mechanics here are our
own Roblox design [ROBLOX]; nothing is taken from BO3.

## What the player sees

1. **Join the game → the Lobby.** A small 3D hub (original art, dark chapel courtyard style, torches, fog). You spawn
   with your rank and camo profile loaded. The main menu (gunsmith, camos, settings, records) still works here.
2. **Party.** You start in a party of one. Press **INVITE** (menu button, or the invite board in the hub): Roblox's
   friend picker opens. A friend who accepts lands in **your lobby server** and joins **your party** automatically.
   You can also walk up to another player and press E → "Join party" (they get Accept / Decline).
   Party members see each other with a coloured outline and a name tag `[PARTY]`; the HUD shows a party panel
   (avatars, ready ticks, who is leader).
3. **Pick the match (leader).** At the **Map Table** in the middle of the hub, the party leader chooses mode → map →
   difficulty (the same choices as today's menu: Zombies / Story / Versus + rules). Everyone in the party sees the pick
   on the table and on the party panel.
4. **Ready up and start.** Each member presses READY (or stands on the glowing **Gate** pad). When all are ready the
   leader presses START: a 5 s countdown, a fade, and the whole party is sent to a **new private match server**.
   Nobody else can join that match.
5. **Quick Match (no friends needed).** At the **Quick Match** board (or a menu button) a solo player or a whole party
   picks a mode (Zombies / Versus) and joins the queue. A "SEARCHING… 0:12 · 2 / 4" banner shows. When the match is
   full, or after the wait limit (`QUICK_WAIT`, 40 s, zombies) with at least 1 player, everyone found is sent to a
   new match server together. Map: random among that mode's maps. Leave the queue any time.
6. **In the match.** The game is today's game (all maps in one place, D-065). At game over or victory, a new button
   **BACK TO LOBBY** sends the party back to a lobby together (still a party). "Play again" keeps working in the match.

## Places

| Place | What it holds | Built from |
|---|---|---|
| **Lobby** (start place) | hub map, lobby services, the menu, profile | new `lobby.project.json` (hub greybox by level-designer, `maps/lobby/`) |
| **Match** | today's game: every map, every gameplay service | `maps/all-maps.project.json` (unchanged, plus the join code below) |

Both are places in one experience, so the profile data store is shared. The owner must **publish** the experience and
add the Match place to it (Creator Dashboard) — teleports only work between places of one published experience, also
in Studio Test (S88). Single-map and all-maps builds keep working alone: without teleport data the match place behaves
exactly like today (menu map pick).

## Modules

All new code; one job per module.

| Module | Side | Job |
|---|---|---|
| `shared/LobbyConfig` | both | numbers: `PARTY_MAX` 4 (zombies) / 8 (versus), `QUICK_WAIT` 40, `START_COUNTDOWN` 5, `TELEPORT_RETRIES` 3, remote names, place ids (filled after publishing) |
| `shared/PartyLogic` | both | pure party rules (join, leave, leader handover, ready, can-start check, size per mode) — unit-tested with Lune |
| `shared/MatchTicket` | both | encode / decode / validate the match choice (`{mode, map, difficulty, rules, partyId}`), ≤ 200 chars JSON |
| `server/lobby/PartyService` | lobby | parties in this server: create, invite accept, join request, leave, kick (leader), ready, pick; replicates party state with attributes on a `ReplicatedStorage.Parties` folder |
| `server/lobby/InviteService` | lobby | validates "invite" intent, nothing more (the prompt itself is client-side); on join, reads `GetJoinData()` (`ReferredByPlayerId` / our LaunchData `{p = partyId}`) and puts the friend in the inviter's party if there is room |
| `server/lobby/LaunchService` | lobby | START: re-checks the party, makes a `ReservedServerId` (GUID), saves profiles, `TeleportAsync(MATCH_PLACE, members, options{ReservedServerId, TeleportData = ticket})`, retries / reports `TeleportInitFailed` |
| `server/lobby/QuickMatchService` | lobby | memory-store queue (below) |
| `server/match/MatchJoin` | match | runs before `MapSelect`: reads the ticket from the first arrivals' join data, validates it, and hands MapSelect the map / mode / difficulty / rules so no menu pick is needed; records `partyId` for "back to lobby" |
| `server/match/ReturnService` | match | BACK TO LOBBY: teleports the asking player (and party members who also chose it) to the lobby place, with `{p = partyId}` so the party re-forms |
| `client/Lobby/*` | lobby | party panel, invite button (`CanSendGameInviteAsync` → `PromptGameInvite` with LaunchData), map table UI, quick-match banner, outlines, ready / start |

## Quick match (memory store)

- One `MemoryStoreQueue` per mode (`QM_Zombies`, `QM_Versus`). An entry = `{userIds = {...}, job = lobby JobId, t = time}`
  (a party joins as one entry). Expiration 120 s.
- One `MemoryStoreHashMap` `QM_Assign`: `userId → {sid = ReservedServerId, map, ...}`, expiration 60 s.
- Every lobby server runs a **matcher** every 3 s: `ReadAsync(count = PARTY_MAX, allOrNothing = false, wait = 0)`
  (atomic: another server cannot read the same entries). It packs entries into one match (never splitting a party,
  never over `PARTY_MAX`). If full, or the oldest entry has waited ≥ `QUICK_WAIT`: write an assignment for every user in
  `QM_Assign`, then `RemoveAsync`. If not ready: do not remove; the entries reappear after the invisibility timeout
  (set to 5 s) for the next read.
- Every lobby server polls `QM_Assign` for its own queued players (every 2 s) and teleports them with that
  `ReservedServerId`: players from different lobby servers land in the same match server.
- Leaving the queue: removes the player's assignment key; the matcher skips entries whose players are no longer queued
  (it checks a `QM_Live` hash-map heartbeat per user).
- Budget: a few requests per lobby server every 2–3 s, well inside `1000 + 120 × users` per minute (S94).

## Security and validation [ROBLOX]

- Clients send intent only: `Invite()`, `RequestJoin(userId)`, `Respond(bool)`, `Leave()`, `Kick(userId)`,
  `SetReady(bool)`, `Pick(ticket)`, `Start()`, `QueueJoin(mode)`, `QueueLeave()`, `BackToLobby()`.
- The server checks: types, the sender is in a party, leader-only actions, target exists and is in this server, party
  not full, mode / map / difficulty exist (MatchTicket validation), rate limit per remote (e.g. 4 / s), distance for the
  E prompt.
- Teleport data is visible to the client (S88), so it carries **choices only**; the match place re-validates the ticket.
  It never carries points, items or rewards. Profiles stay in the data store; the lobby saves before teleporting.
- A player cannot be teleported by someone else: START only moves members of the leader's party who are ready.

## Edge cases

- **Teleport fails** (`TeleportInitFailed` or error): retry up to 3 times, then show "Could not start the match, try
  again" and keep the party together in the lobby.
- **Someone leaves the lobby** during the countdown: the start is cancelled if the leader leaves, otherwise the rest go.
- **Leader leaves:** the oldest member becomes leader.
- **Friend's invite lands in a full lobby server:** Roblox shows its join queue (S91); if they land in a different
  server, they start a party of one there (no cross-server party joining in v1).
- **Late friend:** a match server is private; joining a running match is out of scope for v1 (possible later with a
  memory-store "open matches" list).
- **Studio:** with no published places the lobby shows the party and the map table, but START / Quick Match say
  "Publish the game to start matches" instead of failing.

## Build order (after approval)

1. `PartyLogic` + `MatchTicket` + `LobbyConfig` with Lune unit tests (pure, no Roblox).
2. Match side: `MatchJoin` (match place reads a ticket, falls back to today's menu) + `ReturnService`.
3. Lobby greybox (level-designer: `maps/lobby/`, hub ~80×80 studs, Map Table, Gate pad, Quick Match board, invite board).
4. `PartyService` + `InviteService` + party UI (testable in Studio with 2–3 local players).
5. `LaunchService` (needs the published experience + Match place id).
6. `QuickMatchService` (needs published; Team Test with 2 accounts).
7. Build scripts: `lobby.project.json`, `builds/lobby.rbxlx`; QA exploit test of every new remote.

## Needs from the owner

- **Approve** this design (and the change to D-065: the game becomes two places).
- **Publish** the experience, then add a second place for the Match and give me both place ids.
- Answer the open questions: party size 4 for zombies / 8 for PvP? Quick-match wait 40 s? Is "BACK TO LOBBY" plus
  "play again" in the match the right end-of-game choice?

## Limitations and trade-offs

- More moving parts than one place: teleports can fail and must be retried; the memory-store queue needs cleanup.
- Cannot be fully tested until published.
- v1 has no cross-server party join, no joining a running match, and no skill matching.
