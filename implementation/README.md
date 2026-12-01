# Implementation

Empty by design. Gameplay code starts only after the owner approves the architecture (D-003) and the first prototype (roadmap Phase 4).

Rojo layout (`default.project.json`):
```
implementation/
  server/   -> ServerScriptService.Server                 (services, bootstrap)
  client/   -> StarterPlayer.StarterPlayerScripts.Client  (controllers)
  shared/   -> ReplicatedStorage.Shared                   (RoundFormulas, Config, types)
```
`.gitkeep` and `*.md` files are ignored by Rojo (`globIgnorePaths`).
