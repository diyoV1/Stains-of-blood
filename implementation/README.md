# Implementation

Phase 4 in progress (owner go-ahead D-010). Done: step 1 — `shared/Config.luau` (cited tunables) and `shared/RoundFormulas.luau` (pure round maths); step 2 — `shared/ZombieHealth.luau`, `shared/Signal.luau`, `server/NPCService.luau` (zombie models, pooling, server-side health) and the `server/Main.server.luau` bootstrap. Tests: `lune run tests/unit/run.luau`.

See zombies in Studio: set `DEBUG_SPAWN_ZOMBIES_ON_START = true` in `shared/Config.luau`, sync (`rojo serve`) or build, press Play. Three zombies stand in a row at z = -12 near the origin. Set it back to `false` afterwards.

Rojo layout (`default.project.json`):
```
implementation/
  server/   -> ServerScriptService.Server                 (services, bootstrap)
  client/   -> StarterPlayer.StarterPlayerScripts.Client  (controllers)
  shared/   -> ReplicatedStorage.Shared                   (RoundFormulas, Config, types)
```
`.gitkeep` and `*.md` files are ignored by Rojo (`globIgnorePaths`).
