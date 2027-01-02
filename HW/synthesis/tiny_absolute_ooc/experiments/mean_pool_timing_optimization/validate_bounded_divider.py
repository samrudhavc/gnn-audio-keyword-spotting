#!/usr/bin/env python3
"""Independent integer validation of an 8-step bounded Tiny mean divider.

This checks a proposed algorithm only; it is not RTL simulation and does not
claim exhaustive coverage of every sum/count pair.
"""
from __future__ import annotations

import random

MAX_EVENTS = 16_384
MAX_FEATURE = 255


def bounded_divmod(value: int, denominator: int) -> tuple[int, int]:
    """Eight restoring quotient-bit steps for 0 <= value <= 255*denominator."""
    remainder = value
    quotient = 0
    for bit in range(7, -1, -1):
        shifted = denominator << bit
        if remainder >= shifted:
            remainder -= shifted
            quotient |= 1 << bit
    return quotient, remainder


def round_even(q: int, r: int, denominator: int) -> int:
    return q + int(2 * r > denominator or (2 * r == denominator and (q & 1)))


def check(value: int, denominator: int) -> None:
    assert 1 <= denominator <= MAX_EVENTS
    assert 0 <= value <= MAX_FEATURE * denominator
    q_ref, r_ref = divmod(value, denominator)
    q_hw, r_hw = bounded_divmod(value, denominator)
    assert (q_hw, r_hw) == (q_ref, r_ref), (value, denominator, q_ref, r_ref, q_hw, r_hw)
    rounded = round_even(q_hw, r_hw, denominator)
    # Exact nearest-even oracle, using only quotient/remainder integers.
    exact = q_ref + int(2 * r_ref > denominator or (2 * r_ref == denominator and (q_ref & 1)))
    assert rounded == exact
    assert 0 <= q_hw <= 255 and 0 <= r_hw < denominator
    assert 0 <= rounded <= 255
    if denominator & 1:
        assert 2 * r_hw != denominator


def main() -> None:
    checks = 0
    quotient_cases = (0, 1, 2, 127, 128, 253, 254, 255)
    for denominator in range(1, MAX_EVENTS + 1):
        remainders = sorted({0, 1, denominator // 2, (denominator + 1) // 2, denominator - 1})
        for quotient in quotient_cases:
            for remainder in remainders:
                if quotient == 255 and remainder != 0:
                    continue
                check(quotient * denominator + remainder, denominator)
                checks += 1
        # Explicit sample endpoints for every supported nonzero denominator.
        for value in (0, MAX_FEATURE * denominator):
            check(value, denominator)
            checks += 1

    tie_cases = 0
    for denominator in range(2, MAX_EVENTS + 1, 2):
        remainder = denominator // 2
        for quotient in (2, 3, 254):
            value = quotient * denominator + remainder
            check(value, denominator)
            rounded = round_even(*divmod(value, denominator), denominator)
            assert rounded == quotient + (quotient & 1)
            tie_cases += 1
            checks += 1

    rng = random.Random(0x3B1_2026)
    random_cases = 100_000
    for _ in range(random_cases):
        denominator = rng.randint(1, MAX_EVENTS)
        value = rng.randint(0, MAX_FEATURE * denominator)
        check(value, denominator)
        checks += 1

    max_sum = MAX_FEATURE * MAX_EVENTS
    assert max_sum == 4_177_920 and max_sum < (1 << 22)
    assert MAX_EVENTS < (1 << 15)
    assert (MAX_EVENTS - 1) < (1 << 14)
    assert 2 * (MAX_EVENTS - 1) < (1 << 15)
    assert MAX_EVENTS << 7 < (1 << 22)
    assert bounded_divmod(max_sum, MAX_EVENTS) == (255, 0)

    print(f"bounded divider checks={checks} errors=0")
    print(f"denominators_checked={MAX_EVENTS} representative_q/r_cases plus endpoints")
    print(f"explicit_nearest_even_ties={tie_cases} deterministic_random_cases={random_cases}")
    print(f"maximum_sum={max_sum} quotient_at_max=(255,0)")
    print("coverage=sampled quotient/remainder boundaries for every denominator; not exhaustive over all sums")


if __name__ == "__main__":
    main()
