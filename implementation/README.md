# Implementation

Empty by design. Gameplay code starts only after the owner approves the architecture (D-003) and the first prototype (roadmap Phase 4).

Planned Rojo layout:
```
implementation/
  server/   -> ServerScriptService   (services, bootstrap)
  client/   -> StarterPlayerScripts  (controllers)
  shared/   -> ReplicatedStorage     (RoundFormulas, Config, types)
```
