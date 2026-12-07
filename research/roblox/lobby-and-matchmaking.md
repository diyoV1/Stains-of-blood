# Lobby, party invites and matchmaking on Roblox

> Status: DRAFT · Last updated: 2026-12-07 · Author/agent: main session
> Overall confidence: STRONGLY SUPPORTED (official Roblox docs + Roblox staff announcement); design parts HYPOTHESIS

## 1. Subject
How a Roblox experience can (a) let a player invite friends into a lobby, (b) show the party together before a match,
(c) send the party to its own match server, and (d) put solo players into a random match. Not a BO3 mechanic: BO3
uses the console/PC party system and online matchmaking [HYPOTHESIS, not researched: owner asked for a Roblox lobby].

## 2. Explanation
A Roblox "experience" (universe) can hold several **places**. The usual pattern is a **lobby place** (the start place,
where players arrive, meet and form parties) and a **match place** (where the game runs). The lobby server moves a
group of players to a match server with `TeleportService:TeleportAsync`. Giving the teleport a fresh
**ReservedServerId** creates a private server that only teleports with that same id can reach, so a party gets its own
match. Friends are brought in with Roblox's invite prompt; an accepted invite lands the friend in the inviter's server.
For random matches, lobby servers share a queue in **MemoryStoreService** (fast, short-lived storage shared by every
server of the experience).

## 3. Evidence
- `TeleportAsync(placeId, players, options)` is server-only; client `Teleport()` is deprecated — [ROBLOX] STRONGLY SUPPORTED — S88.
- `TeleportOptions.ReservedServerId`: developer-chosen id (e.g. `HttpService:GenerateGUID(false)`); the first teleport
  with a new id creates the server, later teleports with the same id go to it. `ShouldReserveServer` and
  `ReservedServerAccessCode` are deprecated. Only one routing option may be set; setting more than one errors — [ROBLOX] STRONGLY SUPPORTED — S88, S89.
- `ServerInstanceId` targets a specific server (its `JobId`) — [ROBLOX] STRONGLY SUPPORTED — S89.
- Teleport data (`SetTeleportData`, read with `Player:GetJoinData()`) is visible to the client and not secure; use data
  stores / memory stores for anything that matters — [ROBLOX] STRONGLY SUPPORTED — S88.
- Teleports can throw (wrap in `pcall`, retry) and can also fail later without throwing; `TeleportInitFailed` fires
  with a `TeleportResult` (e.g. `Flooded`, `Failure`) — [ROBLOX] STRONGLY SUPPORTED — S88.
- `TeleportAsync` works in Studio **Test** and **Team Test** without publishing, but only between places that share the
  start place's GameId (so the places must exist in one experience); `VipServerId` teleports fail in testing — [ROBLOX] STRONGLY SUPPORTED — S88.
- `SocialService:GetPlayersByPartyId()` / `GetPartyAsync` exist for Roblox's own party feature — [ROBLOX] STRONGLY SUPPORTED — S88, S90 (behaviour not studied).
- Invites: check `CanSendGameInviteAsync` (in `pcall`), then `PromptGameInvite(player, ExperienceInviteOptions)`;
  `LaunchData` ≤ 200 chars, read with `GetJoinData()`, may take a few seconds to appear; ability varies by platform/player — [ROBLOX] STRONGLY SUPPORTED — S67, S90.
- Since Dec 2023 a friend joining from an invite bypasses matchmaking and lands in the **inviter's server**; a full
  server shows a join queue. If the inviter has teleported to a non-start place, the friend only follows if direct
  joins to that place are allowed, otherwise lands in the start place with a banner — [ROBLOX] STRONGLY SUPPORTED — S91 (Roblox announcement + staff reply).
- If the inviter's "Who can join me" privacy is "No one", accepting fails ("Followed user has left") — [COMMUNITY] HYPOTHESIS — S92 (bug report).
- `GetJoinData().ReferredByPlayerId` identifies the inviter — [COMMUNITY] HYPOTHESIS — S93 (third-party issue citing docs); confirm in a live test.
- MemoryStoreService: sorted map, queue, hash map; shared by all servers; Studio data is separate from live data —
  [ROBLOX] STRONGLY SUPPORTED — S94.
- Memory store quotas (per experience): memory 64 KB + 1.2 KB × users; requests 1000 + 120 × concurrent users per
  minute; value ≤ 32 KB; ~30,000 request units/min per partition (one queue or sorted map = one partition) — [ROBLOX] STRONGLY SUPPORTED — S94.
- `MemoryStoreQueue`: `AddAsync(value, expiration, priority)`; `ReadAsync(count ≤ 100, allOrNothing, waitTimeout)`
  reads atomically and hides the items from other readers for the invisibility timeout (default 30 s) until
  `RemoveAsync(id)` — [ROBLOX] STRONGLY SUPPORTED — S95.
- Data stores are per experience, so the profile store (`ProfileConfig.STORE_NAME = "SoB_Profile_v1"`) is readable from
  both places — [ROBLOX] HYPOTHESIS (standard Roblox behaviour, not re-read this session).

## 4. Sources and URLs
S67, S88–S95 (see `research/sources/source-registry.md`). The TeleportService class page (S90 area) mostly lists
signatures; maximum players per `TeleportAsync` call and teleport rate limits were **not found** in the pages read.

## 5. Relevant code references
- `implementation/server/MapSelect.luau :: resolve` — today the first player's menu pick (remote `Choose`) decides the map; in the match place it would read the choice from the teleport instead.
- `implementation/server/Main.server.luau` — calls `MapSelect.resolve()` before every service.
- `implementation/server/ProfileService.luau` — data store profile; must save before a teleport.
- `implementation/client/MainMenu/*` — the current menu (PLAY → mode → map → difficulty).

## 6. Verified behaviour
None yet (no live or Studio teleport test in this project).

## 7. Assumptions
- Party size 4 for zombies (BO3 co-op is 4 players [HYPOTHESIS, not re-checked]); PvP up to 8 [HYPOTHESIS].
- The owner will publish the experience (needed for multi-place teleports even in Studio testing).

## 8. Unknowns
- Max players per `TeleportAsync` call and teleport rate limits — UNKNOWN (UQ-047).
- Exact behaviour of Roblox's native party (`GetPartyAsync`) and whether to use it — UNKNOWN (UQ-048).

## 9. Roblox implementation considerations
BO3 (console party → online lobby → match) → purpose: play with friends, or find strangers quickly → Roblox
difference: servers are separate instances, players move between them only by teleport, and invites follow the
inviter's server → proposal: lobby place + match place, reserved match servers, memory-store quick-match queue
(`architecture/lobby.md`) → trade-offs: needs publishing; more moving parts (teleport failures, queue cleanup);
D-065's "all maps in one place" stays true for the match place.
