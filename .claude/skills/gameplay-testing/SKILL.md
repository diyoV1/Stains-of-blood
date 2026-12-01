---
name: gameplay-testing
description: Test procedure for Stains of Blood systems — reference-model parity with documented BO3 formulas, Luau unit tests, owner-run Studio solo and multi-client playtests, exploit tests against every remote, and performance measurement. Use after every implementation step and before marking any system done.
---

# Gameplay Testing

## Description
How to prove a system matches its spec and research values, survives edge cases and multiplayer churn, can't be exploited, and stays within the performance budget.

## When to activate
- After each implementation hand-off.
- After changing a tested system or a research value it depends on.
- Before a phase exit (roadmap criteria).

## Step-by-step workflow
1. **Reference model:** `python3 tests/reference-model/bo3_formulas.py` must exit 0; note documented discrepancies.
2. **Parity:** Luau pure modules produce identical numbers for the standard edge set.
3. **Unit tests:** run the Lune test suite for pure modules.
4. **Static checks:** `stylua --check implementation`, `selene implementation`.
5. **Solo playtest plan:** exact numbered steps for the owner in Studio; record observed results.
6. **Multi-client plan:** Studio *Test → Clients and Servers*, 2–4 clients: join/leave mid-round, simultaneous purchases, revive races, downed during round end.
7. **Exploit tests:** for each remote in the spec, send wrong types, NaN, huge/negative numbers, spam, out-of-range targets, actions while downed; all must be rejected.
8. **Performance:** max zombies alive, 4 clients; record server frame time and script activity.
9. Write the report from `templates/test-plan.md`.

## Relevant references
- Oracle: `tests/reference-model/bo3_formulas.py` (formulas from `research/zombies/*`, `research/economy/*`).
- Remote attack list: the spec's validation table and `architecture/networking.md`.
- Phase exit criteria: `project-management/roadmap.md`.

## Technical guidelines
- Standard edge set: rounds 1, 2, 5, 6, 9, 10, 11, 30, 60, 100, 255; players 1, 2, 3, 4 (solo has its own multiplier).
- Expected values must cite spec/research; never wiki tables from other games.
- A solo pass is not a pass — multiplayer and exploit sections are mandatory for networked systems.
- Studio multi-client on Linux via Vinegar is unconfirmed (UQ-019); if it fails, run that section on the Windows machine.
- Re-run the full reference model whenever it changes.

## Expected deliverables
`tests/<system>-test-report.md` with cases (ID, steps, expected, actual, result), exploit results, performance numbers, defects by severity, and a verdict: PASS / PASS WITH ISSUES / FAIL.
