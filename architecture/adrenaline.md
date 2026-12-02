# Adrenaline Shot: design (D-021)

Status: **APPROVED (owner request 2026-12-02, "do the first 6")**. An original consumable, not based on a BO3 item. Every value is `[ROBLOX] HYPOTHESIS` tuning, in `implementation/shared/AdrenalineConfig.luau`.

## 1. What it does
Press **G** (gamepad: D-pad up). A short inject motion plays. Health goes up by `HEAL` at once. When the inject ends, the player gets a speed and stamina **boost** for `BOOST_TIME`, followed by a short **crash** (a little slower). Then everything returns to normal. You carry up to `MAX_CARRIED` and get `START_COUNT` on every spawn (until pickups or a shop exist). After a use, the next one is blocked for `COOLDOWN`.

## 2. Who owns what
| Part | Owner | Notes |
|---|---|---|
| Count, cooldown, phase timing, healing, speed/stamina multipliers | **Server** `AdrenalineService` | Clients only send `UseAdrenaline()` (no arguments). |
| Rules (can use? which phase now? which multipliers?) | Shared pure `AdrenalineLogic` | Unit-tested under Lune. |
| Inject motion, screen pulse, sharper colours, FOV push, heartbeat slot, HUD count | Client `AdrenalineController` | Presentation only. |

## 3. Network
- `AdrenalineRemotes.UseAdrenaline` (RemoteEvent, client → server, reliable, no arguments). Validation order: no arguments → has a character → alive (`LifeState`, Humanoid health) → at least `USE_MIN_INTERVAL` since the last request → `count > 0` → cooldown over → not already in a phase. A failure is counted and logged, never a kick.
- Server-written Player attributes: `AdrenalineCount`, `AdrenalineMax`, `AdrenalinePhase` (`"Inject"` | `"Boost"` | `"Crash"` | nil), `AdrenalinePhaseEnd` and `AdrenalineReadyAt` (both `Workspace:GetServerTimeNow()` seconds).
- Speed and stamina go through the existing `MoveSpeedMult` / `MoveStaminaMult` attributes. `MovementController` already reads them, and `MovementGuard` already widens its limit by `MoveSpeedMult`, so the boosted speed passes the movement check.
- `WeaponService` refuses shots while `AdrenalinePhase == "Inject"` (reject reason `injecting`).

## 4. Timeline
`use → Inject (INJECT_TIME, heal applied at the start) → Boost (BOOST_TIME: speed ×BOOST_SPEED_MULT, stamina max ×BOOST_STAMINA_MULT, stamina refilled on the client) → Crash (CRASH_TIME: speed ×CRASH_SPEED_MULT) → normal`. Death or respawn ends the phase at once and resets the multipliers.

## 5. Limitations and trade-offs
- `AdrenalineService` is, for now, the **only writer** of `MoveSpeedMult` / `MoveStaminaMult`. When perks or other effects also need them, a `PlayerStateService` must combine the multipliers (it is in the service list in `game-systems.md`).
- Stamina is client-side by design (D-014), so the stamina refill is client-trusted. That is acceptable: the guard still checks speed.
- No art assets (D-016): the syringe is built from parts, and the inject and heartbeat sound slots stay empty until audio is approved.
- Alternatives considered: a Roblox `Tool` (rejected: it conflicts with our weapon slots and input), or healing over time (rejected: the owner asked for an instant heal).
