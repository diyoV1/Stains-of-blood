#!/usr/bin/env python3
"""Generate tests/unit/fixtures/RoundFormulasExpected.luau from the oracle.

The oracle is tests/reference-model/bo3_formulas.py (owned by gsc-analyst);
this script only imports and calls it, never modifies it.

Run from the repo root:
    python tests/unit/fixtures/generate_round_formulas_fixture.py
Then check formatting:
    stylua --check tests/unit/fixtures/RoundFormulasExpected.luau
"""
from __future__ import annotations

import hashlib
import importlib.util
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[3]
ORACLE = ROOT / "tests" / "reference-model" / "bo3_formulas.py"
OUT = pathlib.Path(__file__).resolve().parent / "RoundFormulasExpected.luau"

MAX_ROUND = 200  # covers the int32 overflow guard (health stops growing at R162)
MAX_ROUND_COMPLETED = 100
MAX_ROLL = 120


def load_oracle():
    spec = importlib.util.spec_from_file_location("bo3_formulas", ORACLE)
    assert spec and spec.loader
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def num(value) -> str:
    # repr() is the shortest string that round-trips a float64 exactly; Luau parses it to the same double.
    return repr(value)


def main() -> None:
    m = load_oracle()
    digest = hashlib.sha256(ORACLE.read_bytes()).hexdigest()[:16]
    out: list[str] = []
    w = out.append
    w("--!strict")
    w("-- GENERATED FILE - do not edit by hand.")
    w("-- Source oracle: tests/reference-model/bo3_formulas.py (sha256 prefix " + digest + ")")
    w("-- Regenerate:    python tests/unit/fixtures/generate_round_formulas_fixture.py")
    w("-- Float values are Python repr() (exact float64 round-trip), compared with exact equality.")
    w("")
    w("return {")
    w(f"\tmaxRound = {MAX_ROUND},")
    w(f"\tmaxRoundCompleted = {MAX_ROUND_COMPLETED},")
    w(f"\tmaxRoll = {MAX_ROLL},")
    w("\t-- Oracle default tunables (module-level constants of bo3_formulas.py)")
    w("\tconstants = {")
    for name in (
        "ZOMBIE_HEALTH_START",
        "ZOMBIE_HEALTH_INCREASE",
        "ZOMBIE_HEALTH_MULTIPLIER",
        "ZOMBIE_MAX_AI",
        "ZOMBIE_AI_PER_PLAYER",
        "ZOMBIE_AI_LIMIT",
        "ZOMBIE_MOVE_SPEED_MULT",
        "INT32_MAX",
    ):
        w(f"\t\t{name} = {num(getattr(m, name))},")
    w("\t},")
    w("\t-- health[round] = zombie_health(round)")
    w("\thealth = {")
    for r in range(1, MAX_ROUND + 1):
        w(f"\t\t{m.zombie_health(r)}, -- R{r}")
    w("\t},")
    w("\t-- counts[round] = { zombie_count_for_round(round, p) for p = 1..4 }")
    w("\tcounts = {")
    for r in range(1, MAX_ROUND + 1):
        row = ", ".join(str(m.zombie_count_for_round(r, p)) for p in range(1, 5))
        w(f"\t\t{{ {row} }}, -- R{r}")
    w("\t},")
    w("\t-- spawnDelay[round] = { zombie_spawn_delay(round, p) for p = 1..4 }")
    w("\tspawnDelay = {")
    for r in range(1, MAX_ROUND + 1):
        row = ", ".join(num(m.zombie_spawn_delay(r, p)) for p in range(1, 5))
        w(f"\t\t{{ {row} }}, -- R{r}")
    w("\t},")
    w("\t-- speedRange[roundCompleted + 1] = { move_speed_roll_range(roundCompleted) } (min, max exclusive)")
    w("\tspeedRange = {")
    for rc in range(0, MAX_ROUND_COMPLETED + 1):
        lo, hi = m.move_speed_roll_range(rc)
        w(f"\t\t{{ {lo}, {hi} }}, -- completed R{rc}")
    w("\t},")
    w("\t-- speedClass[roll + 1] = classify_speed(roll)")
    w("\tspeedClass = {")
    for roll in range(0, MAX_ROLL + 1):
        w(f'\t\t"{m.classify_speed(roll)}", -- roll {roll}')
    w("\t},")
    w("\t-- Community cross-check data held by the oracle, for documented-discrepancy tests (UQ-001, UQ-002).")
    w("\tcommunityHealth = {")
    for r, h in sorted(m.COMMUNITY_HEALTH.items()):
        w(f"\t\t[{r}] = {h},")
    w("\t},")
    w("\t-- { round, players, closed-form community value } where it differs from the script form")
    w("\tcountClosedFormDiffs = {")
    for p in range(1, 5):
        for r in range(10, 101):
            exp = m.community_count_r10plus(r, p)
            if exp != m.zombie_count_for_round(r, p):
                w(f"\t\t{{ {r}, {p}, {exp} }},")
    w("\t},")
    w("}")
    OUT.write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")
    print(f"wrote {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
