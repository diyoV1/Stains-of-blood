# Lobby, party and quick match — design

Status: **APPROVED** 2026-12-07 (owner: menu screens CREATE / JOIN / QUICK PLAY with FILL, "use the two" = keep the 3D lobby too; party 4 zombies / 8 versus by default). Owner request 2026-12-07: "a lobby system so you invite your friend,
you see them in lobby then start the game, or you can find a random server"; owner chose the **full lobby** (separate
lobby place) with a **3D lobby room**. Research: `research/roblox/lobby-and-matchmaking.md`. All mechanics here are our
own Roblox design [ROBLOX]; nothing is taken from BO3.

## What the player sees

Owner revision 2026-12-07 (approved): "you either create a server to play with your friend or you can join a server
like a lobby, you press fill if you want to join with randoms"; owner then chose **"use the two"**: the 3D lobby room
**and** these menu screens. A "server" in the menu is a **party** in a lobby server (one lobby server can hold several).

1. **Join the game → the Lobby.** A small 3D hub (original art, dark chapel courtyard style, torches, fog). You spawn
   with your rank and camo profile loaded. The main menu (gunsmith, camos, settings, records) still works here.
2. **PLAY screen** (menu PLAY button). Three choices:
   - **CREATE SERVER** — you become the leader of a new party (server). Only you and invited friends can join unless
     you turn **FILL** on.
   - **JOIN A SERVER** — a list of open servers (parties with FILL on and a free slot) from every lobby server, filtered
     by Zombies / Versus: host, mode, map, difficulty, players `3/4`, **JOIN**. REFRESH reloads it.
   - **QUICK PLAY** — joins the fullest open server of the chosen mode; if there is none, creates one with FILL on.
3. **YOUR SERVER screen** (after create or join). The leader (★) picks mode → map → difficulty / rules (same choices
   as today's menu: Zombies / Story / Versus). Player cards show name and READY; empty cards have **INVITE** (Roblox's
   friend picker; a friend who accepts lands in your lobby server and joins your party). **FILL WITH RANDOMS** (leader
   only, default OFF): ON lists the server in JOIN A SERVER so strangers can take the empty slots. Buttons: READY,
   START (leader only, needs everyone ready), LEAVE.
4. **In the 3D hub** party members see each other with a coloured outline and a `[PARTY]` name tag; the **Map Table**
   shows the leader's pick; standing on the glowing **Gate** pad = READY. You can also walk up to another player and
   press E → "Join party" (they get Accept / Decline).
5. **Start.** START: a 5 s countdown, a fade, and the whole party is sent to a **new private match server**. Nobody
   else can join that match once it started.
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
| ~~`server/lobby/InviteService`~~ (built inside PartyService: `arrive()`) | lobby | validates "invite" intent, nothing more (the prompt itself is client-side); on join, reads `GetJoinData()` (`ReferredByPlayerId` / our LaunchData `{p = partyId}`) and puts the friend in the inviter's party if there is room |
| `server/lobby/LaunchService` | lobby | START: re-checks the party, makes a `ReservedServerId` (GUID), saves profiles, `TeleportAsync(MATCH_PLACE, members, options{ReservedServerId, TeleportData = ticket})`, retries / reports `TeleportInitFailed` |
| `server/lobby/OpenServersService` | lobby | memory-store open-servers list, JOIN A SERVER and QUICK PLAY (below) |
| `server/match/MatchJoin` | match | runs before `MapSelect`: reads the ticket from the first arrivals' join data, validates it, and hands MapSelect the map / mode / difficulty / rules so no menu pick is needed; records `partyId` for "back to lobby" |
| `server/match/ReturnService` | match | BACK TO LOBBY: teleports the asking player (and party members who also chose it) to the lobby place, with `{p = partyId}` so the party re-forms |
| `client/Lobby/*` | lobby | party panel, invite button (`CanSendGameInviteAsync` → `PromptGameInvite` with LaunchData), map table UI, quick-match banner, outlines, ready / start |

## Open servers list (memory store) — replaces the earlier quick-match queue

- One `MemoryStoreSortedMap` `OpenServers`. Key = partyId (`<lobby JobId>:<n>`), value =
  `{host, mode, map, opt, count, max, job, place}`, expiration 30 s. A lobby server writes each of its parties that has
  FILL on and a free slot every 5 s, and removes the key when FILL goes off, the party fills, starts or empties.
- JOIN A SERVER reads up to 100 entries (`GetRangeAsync`) on open and on REFRESH (rate-limited per player, 1 / 3 s),
  filtered by mode on the server and sent to the client.
- **JOIN** on an entry: same lobby server → join directly (server re-checks FILL and room). Another lobby server →
  `TeleportAsync(LOBBY_PLACE, {player}, options{ServerInstanceId = job, TeleportData = {p = partyId}})`; on arrival
  InviteService puts them into that party if it is still open and not full, else they get a party of one.
- **QUICK PLAY** = server picks the fullest entry of that mode with room (`PartyLogic.pickQuick`), then joins as above;
  none → create a party with FILL on.
- Budget: one write per open party every 5 s and one read per list open — far inside `1000 + 120 × users` per minute (S94).

## Security and validation [ROBLOX]

- Clients send intent only: `Invite()`, `RequestJoin(userId)`, `Respond(bool)`, `Leave()`, `Kick(userId)`,
  `SetReady(bool)`, `Pick(ticket)`, `SetFill(bool)`, `Start()`, `Create()`, `ListOpen(mode)`, `JoinOpen(partyId)`,
  `QuickPlay(mode)`, `BackToLobby()`.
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
- **Studio:** with no published places the lobby shows the party and the map table, but START / JOIN A SERVER / QUICK PLAY across servers say
  "Publish the game to start matches" instead of failing.

## Build status (2026-12-07)

Built: steps 1, 2, 3 (greybox), 4 (PartyService with invite arrival, PLAY / YOUR SERVER / JOIN A SERVER screens,
LobbyHud), 5 (LaunchService) and 6 (OpenServersService) as code. Not yet tested in Studio. START, cross-server JOIN and
BACK TO LOBBY wait for the place ids (`LobbyConfig.LOBBY_PLACE_ID`, `MATCH_PLACE_ID`). Not built: the walk-up "press E
→ join party" request (v1 uses invites, FILL and the server list instead). Build: `rojo build maps/lobby/lobby.project.json
-o builds/lobby.rbxlx`; greybox: `python -I maps/lobby/tools/build_greybox.py`.

## Build order (after approval)

1. `PartyLogic` + `MatchTicket` + `LobbyConfig` with Lune unit tests (pure, no Roblox).
2. Match side: `MatchJoin` (match place reads a ticket, falls back to today's menu) + `ReturnService`.
3. Lobby greybox (level-designer: `maps/lobby/`, hub ~80×80 studs, Map Table, Gate pad, Quick Match board, invite board).
4. `PartyService` + `InviteService` + party UI (testable in Studio with 2–3 local players).
5. `LaunchService` (needs the published experience + Match place id).
6. `OpenServersService` (needs published; Team Test with 2 accounts).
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
