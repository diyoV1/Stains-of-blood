# Implementation

Phase 4 in progress (owner go-ahead D-010). Done: step 1 — `shared/Config.luau` (cited tunables) and `shared/RoundFormulas.luau` (pure round maths). Tests: `lune run tests/unit/run.luau`.

Rojo layout (`default.project.json`):
```
implementation/
  server/   -> ServerScriptService.Server                 (services, bootstrap)
  client/   -> StarterPlayer.StarterPlayerScripts.Client  (controllers)
  shared/   -> ReplicatedStorage.Shared                   (RoundFormulas, Config, types)
```
`.gitkeep` and `*.md` files are ignored by Rojo (`globIgnorePaths`).
