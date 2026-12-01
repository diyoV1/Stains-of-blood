---
name: luau-development
description: Coding standards and workflow for implementing approved Stains of Blood designs in strict, modular Luau — project layout, service lifecycle, config and citations, testing with Lune, formatting with StyLua and linting with Selene. Use whenever writing or editing Luau code in implementation/.
---

# Luau Development

## Description
How we write Luau so a solo developer can maintain it: small typed modules, pure testable logic, explicit service lifecycle, tunables with research citations, and tooling that must pass before hand-off.

## When to activate
- Implementing a system whose spec is APPROVED in `project-management/decisions.md`.
- Editing or refactoring any `.luau` file.

## Step-by-step workflow
1. Confirm the spec is APPROVED; re-read it and the research values it cites.
2. Write the **pure logic** module in `implementation/shared/` (no `game:GetService`), plus tests that reproduce `tests/reference-model/` outputs.
3. Write the **server service** in `implementation/server/` wiring logic to Roblox.
4. Write **client controllers** in `implementation/client/` for presentation/input only.
5. Add tunables to the shared `Config` module with citation comments.
6. Run `stylua --check implementation` and `selene implementation`; fix everything.
7. Run tests; sync with `rojo serve` and smoke-test in Studio.
8. Commit small; hand off to `qa-engineer`; update `progress.md`.

## Relevant references
- Luau: https://luau.org · Roblox engine API: https://create.roblox.com/docs/reference/engine
- Project config: `default.project.json` (Rojo), `.luaurc` (strict mode), `stylua.toml`, `selene.toml`, `rokit.toml` (pinned tools: Rojo 7.7.1, StyLua 2.6.0, Selene 0.33.0, Lune 0.11.2).
- Oracle: `tests/reference-model/bo3_formulas.py`.

## Technical guidelines
- `--!strict` at the top of every file (also set in `.luaurc`); export types for public APIs.
- Naming: `PascalCase` modules and types, `camelCase` functions/locals, `UPPER_SNAKE_CASE` constants.
- Services expose `init()` (no yielding, set up state) and `start()` (connect events, start loops); a single bootstrap Script calls all `init` then all `start` in documented order.
- Use `task.spawn / task.defer / task.delay / task.wait`; never legacy `spawn`, `delay`, `wait`.
- Track every `RBXScriptConnection` and disconnect on teardown; no per-NPC infinite loops — use a central scheduler.
- Reproduce BO3 integer behaviour exactly (`math.floor` where BO3 uses `int()` on non-negative values).
- Server modules never live in ReplicatedStorage; clients never compute authoritative results.
- Config comment format: `-- 24 — research/zombies/spawning-and-zones.md — STRONGLY SUPPORTED`.
- Test runner (D-007, APPROVED): our own minimal describe/it/expect harness kept in `tests/`, run with `lune run`. No external test library without a new owner decision.

## Expected deliverables
Code under `implementation/`, tests under `tests/`, passing StyLua/Selene, and a hand-off note: implements (spec + decision ID) · files · test command + result · known limitations.
