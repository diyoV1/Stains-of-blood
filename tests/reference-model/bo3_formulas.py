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


def move_speed_roll_range_for_round(n_round: int) -> tuple[int, int]:
    """Range used for zombies spawned in round n_round (UQ-026). Round 1 uses the init value 1
    (research/ai/zombie-ai.md section 7); later rounds use the value set when the previous round ended."""
    if n_round <= 1:
        return 1, 36
    return move_speed_roll_range(n_round - 1)


def classify_speed(roll: int) -> str:
    if roll <= 35:
        return "walk"
    if roll <= 70:
        return "run"
    return "sprint"


def _gsc_rem(a: int, b: int) -> int:
    """Integer remainder with C semantics (sign follows the dividend).
    HYPOTHESIS: GSC '%' on ints behaves like C. For the round-up helpers the
    result is the same under C or Python (floor) modulo — both give a ceiling —
    so this assumption does not change any output."""
    r = abs(a) % abs(b)
    return -r if a < 0 else r


def round_up_score(score: float, value: int = 10) -> int:
    """research/economy/points-economy.md, UQ-013.
    [DECOMP] S01 _zm_utility.gsc :: round_up_score(score, value).
    Steps: truncate to int toward zero FIRST, then raise to the next multiple of
    `value` unless already a multiple (i.e. integer ceiling). `value` has no
    default in the script — every call site passes 10. Note the int() comes
    before the ceiling, so 10.9 -> 10 (not 20) while 12 -> 20."""
    s = int(score)  # Python int() truncates toward zero, like GSC int()
    new = s - _gsc_rem(s, value)
    if new < s:
        new += value
    return new


def round_up_to_ten(score: int) -> int:
    """[DECOMP] S01 _zm_utility.gsc :: round_up_to_ten(score).
    Same ceiling as round_up_score(score, 10) but WITHOUT the int() step. Every
    call site already wraps its argument in int(), so float input is never
    seen; GSC '%' on floats is UNKNOWN, hence we refuse floats here."""
    if not isinstance(score, int):
        raise TypeError("round_up_to_ten: callers always pass int(); float semantics UNKNOWN")
    new = score - _gsc_rem(score, 10)
    if new < score:
        new += 10
    return new


def _award(raw_points: float, scalar: float = 1) -> int:
    """Order of operations in _zm_score.gsc :: player_add_points (default path,
    no hooks): raw -> round_up_score(raw, 10) -> * scalar (zombie_point_scalar,
    1 or 2 for double points). Then add_to_player_score applies
    round_up_score(points, 10) again before adding (a no-op for integer
    scalars; matters only for a non-integer map scalar)."""
    player_points = scalar * round_up_score(raw_points, 10)
    return round_up_score(player_points, 10)


HIT_EVENT_POINTS = {
    "damage": 10,                 # zombie_score_damage_normal
    "damage_light": 10,           # zombie_score_damage_light
    "damage_ads": int(10 * 1.25),  # = 12 before rounding
}


def hit_points(event: str = "damage", scalar: float = 1) -> int:
    """Points credited for one damaging hit event."""
    return _award(HIT_EVENT_POINTS[event], scalar)


def kill_points(hit_location: str | None, melee: bool = False, scalar: int = 1) -> int:
    """research/economy/points-economy.md (event 'death', no insta-kill, no split)."""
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
    return _award(base + bonus, scalar)


def score_after_penalty(score: int, percent: float) -> int:
    """_zm_score.gsc :: player_reduce_points for 'downed' (0.05) /
    'no_revive_penalty' (0.1): lost = round_up_to_ten(int(score * percent));
    new score = max(0, score - lost)."""
    lost = round_up_to_ten(int(score * percent))
    return max(0, score - lost)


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

    # Rounding helpers (UQ-013) — hand-computed worked examples from the
    # decompiled helper bodies. These are self-consistency checks of OUR
    # model against the hand trace, not an independent source.
    rounding_cases = [
        (0, 0), (1, 10), (9, 10), (10, 10), (11, 20), (12, 20), (19, 20),
        (20, 20), (50, 50), (100, 100), (-5, 0), (-15, -10), (-10, -10),
        (12.5, 20), (10.9, 10), (-0.5, 0),
    ]
    for x, exp in rounding_cases:
        got = round_up_score(x, 10)
        if got != exp:
            failures.append(f"round_up_score({x}, 10): model {got} != hand trace {exp}")
    for x in (0, 1, 9, 10, 11, 61, -15):
        if round_up_to_ten(x) != round_up_score(x, 10):
            failures.append(f"round_up_to_ten({x}) disagrees with round_up_score")
    points_cases = [
        (hit_points("damage"), 10), (hit_points("damage_light"), 10),
        (hit_points("damage_ads"), 20),
        (hit_points("damage", 2), 20), (hit_points("damage_ads", 2), 40),
        (kill_points(None), 50), (kill_points("head"), 100),
        (kill_points(None, scalar=2), 100), (kill_points("head", scalar=2), 200),
        (kill_points("neck"), 70), (kill_points(None, melee=True), 130),
        (score_after_penalty(1234, 0.05), 1164),  # int(61.7)=61 -> 70
        (score_after_penalty(1000, 0.05), 950),   # 50 already a multiple
        (score_after_penalty(5, 0.05), 5),        # int(0.25)=0 -> 0 lost
        (score_after_penalty(25, 0.1), 15),       # int(2.5)=2 -> 10 lost
    ]
    for got, exp in points_cases:
        if got != exp:
            failures.append(f"points: model {got} != hand trace {exp}")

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
    print("Hit points damage/light/ads (x1 | x2):",
          "/".join(str(hit_points(e)) for e in HIT_EVENT_POINTS), "|",
          "/".join(str(hit_points(e, 2)) for e in HIT_EVENT_POINTS))

    if known:
        print(f"\n{len(known)} documented discrepancy(ies) — not failures:")
        for k in known:
            print("  ~", k)

    for r, exp in ((1, (1, 36)), (2, (4, 39)), (10, (36, 71))):
        if move_speed_roll_range_for_round(r) != exp:
            failures.append(f"speed range R{r}: {move_speed_roll_range_for_round(r)} != {exp}")

    if failures:
        print(f"\n{len(failures)} mismatch(es):")
        for f in failures:
            print("  -", f)
        return 1
    print("\nAll cross-checks passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
