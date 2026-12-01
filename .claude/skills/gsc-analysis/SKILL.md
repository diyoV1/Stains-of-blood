---
name: gsc-analysis
description: Read Black Ops III GSC/CSC scripts and turn them into precise, testable behaviour descriptions and reference-model formulas. Use when pinning down a mechanic's real logic from stock, decompiled or community scripts.
---

# GSC Analysis

## Description
How to extract exact behaviour — values, order of operations, timing, truncation, override hooks — from GSC so the Roblox version can match it and tests have an oracle.

## When to activate
- A research doc needs code-level evidence or a value's origin is unclear.
- A formula must be written into `tests/reference-model/bo3_formulas.py`.
- An implementation and the research disagree and the code must be re-read.

## Step-by-step workflow
1. Identify the copy and record it: `[MODTOOLS]` share/raw, `[DECOMP] repo@commit`, or `[COMMUNITY] repo`.
2. Locate the entry point: `grep -n "^function <name>" <file>`; read the whole function.
3. Trace each global to where it is **set**: the `zombie_utility::set_zombie_var(...)` block in `scripts/zm/_zm.gsc`, then any `level.<x>_func` / `_override` hook.
4. Note `int()` truncation, rounding helpers, loop start/end, `wait` values, `endon`/`notify` exits.
5. Write pseudocode in your own words (identifiers and constants allowed).
6. Compute ≥2 worked examples by hand, including a boundary.
7. Add/update the formula and cross-checks in the reference model; run it; record the result.
8. Grade confidence per CLAUDE.md and hand back to the researcher's doc.

## Relevant references
- Key files read so far (S01 @ fe040b1): `scripts/zm/_zm.gsc` (round loop, count, spawn delay, defaults), `_zm_score.gsc` (points), `_zm_spawner.gsc` (damage → points, spawn init), `_zm_zonemgr.gsc` (zones), `_zm_behavior.gsc` (AI conditions/actions), `_zm_blockers.gsc` (barricades), `_zm_laststand.gsc` (revive), `_zm_utility.gsc` (targeting), `scripts/shared/ai/zombie.gsc` (melee), `scripts/shared/ai/zombie_utility.gsc` (health, max-zombie scaling, run speed, failsafe).
- Reference model: `tests/reference-model/bo3_formulas.py`.
- Research docs' "Relevant code references" sections list function names per mechanic.

## Technical guidelines
GSC runtime model (from reading the scripts):
- `function f(a) { … }`; namespaced calls `ns::f()`; entity method calls `ent f();`; `ent thread f();` starts a coroutine.
- `wait n` = seconds; `level notify(#"evt")` / `waittill(#"evt")` = events; `endon(#"evt")` aborts the thread when the event fires.
- `level.zombie_vars["name"]` = tunables; `[[ level.hook ]]()` = override point.
- `/# … #/` = developer-only; decompiled strings appear as `<dev string:xNNN>`.
Pitfalls:
- Off-by-one: e.g. health loop starts at round 2.
- `int()` at intermediate steps changes results (see UQ-001).
- Floating-point simplifications change integer boundaries (see UQ-002) — model the script's operation order, not an algebraic shortcut.
- Decompiler may restructure control flow; flag anything that looks impossible.
- Never paste script bodies into the repo.

## Expected deliverables
```
Function: <path> :: <name>   (copy: …)
Globals / defaults (where set):
Pseudocode:
Edge cases / truncation:
Override hooks:
Worked examples:
Reference-model: <fn> — run: PASS/FAIL
Confidence:
```
plus updates to the research doc's sections 3 and 5.
