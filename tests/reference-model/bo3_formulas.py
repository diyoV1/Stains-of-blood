#!/usr/bin/env python3
"""
Reference model of BO3 Zombies core formulas (default values, no map overrides).

These are OUR paraphrases of behaviour documented in research/ — not copies of
Treyarch code. Each function cites the research doc that holds the evidence.
Luau implementations must reproduce these numbers exactly (including int()
truncation, which in GSC truncates toward zero; all values here are >= 0 so
Python's int() matches).

Run:  python3 tests/reference-model/bo3_formulas.py
"""
from __future__ import annotations

import math

# ---- Default tunables (research/zombies/*.md, research/economy/*.md) --------
ZOMBIE_HEALTH_START = 150
ZOMBIE_HEALTH_INCREASE = 100
ZOMBIE_HEALTH_MULTIPLIER = 0.1
ZOMBIE_MAX_AI = 24          # base of the per-round total
ZOMBIE_AI_PER_PLAYER = 6
ZOMBIE_AI_LIMIT = 24        # alive at once
ZOMBIE_MOVE_SPEED_MULT = 4
INT32_MAX = 2**31 - 1       # HYPOTHESIS: GSC ints are 32-bit signed


def zombie_health(round_number: int) -> int:
    """research/zombies/zombie-health.md"""
    health = ZOMBIE_HEALTH_START
    for i in range(2, round_number + 1):
        if i >= 10:
            old = health
            new = health + int(health * ZOMBIE_HEALTH_MULTIPLIER)
            if new > INT32_MAX:  # models the overflow guard: keep old value
                return old
            health = new
            continue
        health = int(health + ZOMBIE_HEALTH_INCREASE)
    return health


def _default_max_zombie_func(max_num: int, n_round: int) -> int:
    if n_round < 2:
        return int(max_num * 0.25)
    if n_round < 3:
        return int(max_num * 0.3)
    if n_round < 4:
        return int(max_num * 0.5)
    if n_round < 5:
        return int(max_num * 0.7)
    if n_round < 6:
        return int(max_num * 0.9)
    return max_num


def zombie_count_for_round(n_round: int, n_players: int) -> int:
    """research/zombies/round-management.md"""
    total = ZOMBIE_MAX_AI
    multiplier = n_round / 5
    if multiplier < 1:
        multiplier = 1
    if n_round >= 10:
        multiplier *= n_round * 0.15
    if n_players == 1:
        total += int(0.5 * ZOMBIE_AI_PER_PLAYER * multiplier)
    else:
        total += int((n_players - 1) * ZOMBIE_AI_PER_PLAYER * multiplier)
    return _default_max_zombie_func(total, n_round)


def zombie_spawn_delay(n_round: int, n_players: int) -> float:
    """research/zombies/spawning-and-zones.md"""
    n_round = min(n_round, 60)
    delay = {1: 2.0, 2: 1.5, 3: 0.89, 4: 0.67}[n_players]
    for _ in range(1, n_round):
        delay *= 0.95
        if delay <= 0.1:
            return 0.1
    return delay


def move_speed_roll_range(n_round_completed: int) -> tuple[int, int]:
    """research/ai/zombie-ai.md — level.zombie_move_speed = round * 4, roll in [s, s+35)."""
    s = n_round_completed * ZOMBIE_MOVE_SPEED_MULT
    return s, s + 35


def classify_speed(roll: int) -> str:
    if roll <= 35:
        return "walk"
    if roll <= 70:
        return "run"
    return "sprint"


def round_up_to_ten(x: float) -> int:
    """HYPOTHESIS on exact helper semantics: ceil to next multiple of 10."""
    return int(math.ceil(x / 10.0) * 10)


def kill_points(hit_location: str | None, melee: bool = False, scalar: int = 1) -> int:
    """research/economy/points-economy.md (event 'death')."""
    base = 50
    if melee:
        bonus = 80
    elif hit_location in ("head", "helmet"):
        bonus = 50
    elif hit_location == "neck":
        bonus = 20
    elif hit_location in ("torso_lower", "torso_upper"):
        bonus = 10
    else:
        bonus = 0
    return scalar * round_up_to_ten(base + bonus)


def barricade_reward_cap(n_round: int) -> int:
    return min(50 * n_round, 500)


# ---- Independent cross-checks --------------------------------------------
# Health table published by community sources (BO1-era guides, same formula):
#   https://gamingreality.com/2011/02/call-of-duty-black-ops-zombie-mode.html
#   https://callofdutyzombies.com/topic/137395-zombie-charts
COMMUNITY_HEALTH = {
    1: 150, 2: 250, 9: 950, 10: 1045, 11: 1150, 12: 1264, 13: 1391, 14: 1530,
    15: 1683, 16: 1851, 17: 2036, 18: 2240, 19: 2464, 20: 2710, 30: 7030,
    40: 18234, 50: 47295, 60: 122673, 70: 318183, 100: 5552108,
}

# Zombie counts R1-9 for 1-4 players (Zombacus data, reproduced in
# https://jackhanke.github.io/posts/zombies) and their R>=10 closed forms.
COMMUNITY_COUNTS = [
    [6, 8, 13, 18, 24, 27, 28, 28, 29],
    [7, 9, 15, 21, 27, 31, 32, 33, 34],
    [9, 10, 18, 25, 32, 38, 40, 43, 45],
    [10, 12, 21, 29, 37, 45, 49, 52, 56],
]


def community_count_r10plus(r: int, n: int) -> int:
    if n == 1:
        return 24 + math.floor(0.5 * 0.18 * r * r)
    return 24 + math.floor((n - 1) * 0.18 * r * r)


def main() -> int:
    failures: list[str] = []      # real disagreements -> test fails
    known: list[str] = []         # documented discrepancies (see unresolved-questions.md)

    # Health: R1-R10 must match exactly. From R11 the community table is
    # consistently a few points HIGHER, growing with the round. Our model
    # truncates each step (int(h * 0.1)) as the decompiled BO3 script does;
    # the community table looks like un-truncated/rounded growth. Logged as
    # UQ-001; resolve by in-game observation.
    for r, expected in COMMUNITY_HEALTH.items():
        got = zombie_health(r)
        if got == expected:
            continue
        if r <= 10:
            failures.append(f"health R{r}: model {got} != community {expected}")
        elif got < expected and (expected - got) / expected < 0.01:
            known.append(f"health R{r}: model {got} vs community {expected} (UQ-001)")
        else:
            failures.append(f"health R{r}: model {got} != community {expected}")

    for n in range(1, 5):
        for r in range(1, 10):
            got = zombie_count_for_round(r, n)
            exp = COMMUNITY_COUNTS[n - 1][r - 1]
            if got != exp:
                failures.append(f"count R{r} {n}p: model {got} != community {exp}")
        for r in range(10, 101):
            got = zombie_count_for_round(r, n)
            exp = community_count_r10plus(r, n)
            # The community closed form 0.18*r^2 is algebraically equal to the
            # script's (r/5)*(r*0.15)*6 but loses exactness in floating point,
            # so it lands 1 below at exact-integer boundaries (e.g. R30). We
            # re-checked with 32-bit floats: the script form still gives our
            # value. Treat a +1 difference as a known artefact (UQ-002).
            if got == exp:
                continue
            if got - exp == 1:
                known.append(f"count R{r} {n}p: model {got} vs closed-form {exp} (UQ-002)")
            else:
                failures.append(f"count R{r} {n}p: model {got} != community {exp}")

    print("Sample values (defaults, no map overrides):")
    print(" round | health   | zombies 1p/2p/3p/4p | spawn delay 1p/4p")
    for r in (1, 2, 5, 6, 9, 10, 15, 20, 30, 50, 100):
        counts = "/".join(str(zombie_count_for_round(r, n)) for n in range(1, 5))
        print(f" {r:5d} | {zombie_health(r):8d} | {counts:19s} | "
              f"{zombie_spawn_delay(r, 1):.3f}/{zombie_spawn_delay(r, 4):.3f}")
    print("Health stops growing at round:",
          next(r for r in range(10, 1000) if zombie_health(r) == zombie_health(r + 1)),
          "(HYPOTHESIS: assumes 32-bit overflow guard)")
    print("Kill points body/torso/neck/head/melee:",
          kill_points(None), kill_points("torso_upper"), kill_points("neck"),
          kill_points("head"), kill_points(None, melee=True))

    if known:
        print(f"\n{len(known)} documented discrepancy(ies) — not failures:")
        for k in known:
            print("  ~", k)

    if failures:
        print(f"\n{len(failures)} mismatch(es):")
        for f in failures:
            print("  -", f)
        return 1
    print("\nAll cross-checks passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
