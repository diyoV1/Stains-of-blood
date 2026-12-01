---
name: roblox-networking
description: Rules for client-server communication in Stains of Blood — intent-based RemoteEvents, server-side validation tables, rate limits, state replication with attributes, hit validation and anti-exploit patterns. Use when designing, implementing or testing anything that crosses the client/server boundary.
---

# Roblox Multiplayer Networking

## Description
Clients may be modified by exploiters, so the server owns every rule. This skill defines how remotes, validation and replication are designed, coded and attacked.

## When to activate
- Any new or changed RemoteEvent/RemoteFunction.
- Any feature where a player action changes game state (fire, buy, repair, open, revive).
- Deciding how state (round, points, life state) reaches clients.
- Writing exploit tests.

## Step-by-step workflow
1. Name the **intent** the client sends (`FireWeapon`, `Interact`) — never a result (`AddPoints`, `DealDamage(amount)`).
2. Write the validation row: arg types, ranges, required player state, ownership, distance/line of sight, cost, cooldown, rate limit.
3. Implement validation first on the server, then the action; reject silently (log at debug level).
4. Replicate state via attributes on `ReplicatedStorage.GameState` / `Player`; use events only for one-shot effects.
5. Add every remote to `architecture/networking.md` and to QA's exploit list.

## Relevant references
- Project draft remote table: `architecture/networking.md`.
- Roblox remote events guide: https://create.roblox.com/docs/scripting/events/remote (check current version before relying on details).

## Technical guidelines
- The first parameter of `OnServerEvent` is the real sender `Player`; never accept a player argument from the client.
- Validate types with `typeof`, reject NaN/inf, clamp magnitudes, check unit vectors.
- Never `InvokeClient` for gameplay (a client can stall the server thread).
- Use `UnreliableRemoteEvent` only for cosmetic, high-frequency data.
- Keep NPC physics owned by the server (`SetNetworkOwner(nil)`).
- Hitscan pattern (project HYPOTHESIS, to be specified by the architect): client sends origin + direction + shot id; server checks alive/weapon/ammo/fire-rate, origin near the character's head, re-raycasts, then calls DamageService. Lag compensation only after measuring.
- Per-player rate limiters (token bucket) on every remote.

## Expected deliverables
A remote table row for each remote:
`| Remote | Dir | Args (types) | Validation | Rate limit | Server action | Replication/reply |`
plus server validation code paths and matching QA exploit cases.
