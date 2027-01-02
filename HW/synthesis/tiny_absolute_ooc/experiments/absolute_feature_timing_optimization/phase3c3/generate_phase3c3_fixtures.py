#!/usr/bin/env python3
"""Generate new compact Phase 3C.3 arithmetic vectors from integer divmod."""
from __future__ import annotations
import json
import random
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE / 'fixtures'
SEED = 0x3C1_2027
RANDOM_CASES = 100_000
MAX_D = 21
TIME_MAX = 1_000_000
CHANNEL_MAX = 699
K_T = 25
K_F = 14


def mean(total: int, d: int) -> tuple[int, int]:
    if d == 0:
        return 0, 0
    return divmod(total + (d >> 1), d)


def recips(d: int) -> tuple[int, int]:
    return (1 << K_T) // d, (1 << K_F) // d


def encode(st: int, sf: int, d: int) -> tuple[str, dict]:
    qt, rt = mean(st, d)
    qf, rf = mean(sf, d)
    if d:
        assert 0 <= st <= d * TIME_MAX
        assert 0 <= sf <= d * CHANNEL_MAX
        assert st + d // 2 < (1 << K_T)
        assert sf + d // 2 < (1 << K_F)
    word = (st << 59) | (sf << 45) | (d << 40) | (qt << 20) | (qf << 10) | (rt << 5) | rf
    info = {'d': d, 'sum_t': st, 'sum_f': sf, 'q_t': qt, 'r_t': rt,
            'q_f': qf, 'r_f': rf}
    return f'{word:021x}', info


def c31_timestamp_cases() -> list[tuple[int, int]]:
    """Recreate the exact C3.1 514 boundary + 100000 seeded random cases."""
    rng = random.Random(SEED)
    rows: list[tuple[int, int]] = []
    boundary_count = 0
    for d in range(1, MAX_D + 1):
        max_sum = d * TIME_MAX
        sums = {0, min(1, max_sum), max_sum, max(0, max_sum - 1)}
        qs = {0, 1, 2, TIME_MAX // 2, TIME_MAX - 1, TIME_MAX}
        rs = {0, 1, d // 2, (d + 1) // 2 - 1, (d + 1) // 2, d - 1}
        for q in qs:
            for r in rs:
                total = q * d + r - (d >> 1)
                if 0 <= total <= max_sum:
                    sums.add(total)
        for total in sorted(sums):
            rows.append((d, total))
            boundary_count += 1
    if boundary_count != 514:
        raise AssertionError(f'C3.1 boundary count changed: {boundary_count}')
    for _ in range(RANDOM_CASES):
        d = rng.randint(1, MAX_D)
        rows.append((d, rng.randint(0, d * TIME_MAX)))
    assert len(rows) == 100_514
    return rows


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    base = c31_timestamp_cases()
    rng_f = random.Random(SEED ^ 0xC0FFEE)
    rows: list[tuple[int, int, int, str]] = []
    # Preserve the exact C3.1 timestamp sequence and pair each test with an
    # independently sampled legal channel sum, so the RTL's two lanes run on
    # every row. The channel lane therefore also receives 100514 cases.
    for d, st in base:
        sf = rng_f.randint(0, d * CHANNEL_MAX)
        rows.append((st, sf, d, 'c31_timestamp_and_channel'))

    channel_boundary_count = 0
    for d in range(1, MAX_D + 1):
        max_sum = d * CHANNEL_MAX
        sums = {0, min(1, max_sum), max_sum, max(0, max_sum - 1)}
        qs = {0, 1, 2, 349, 698, 699}
        rs = {0, 1, d // 2, (d + 1) // 2 - 1, (d + 1) // 2, d - 1}
        for q in qs:
            for r in rs:
                total = q * d + r - (d >> 1)
                if 0 <= total <= max_sum:
                    sums.add(total)
        for j, sf in enumerate(sorted(sums)):
            st = d * TIME_MAX if (j & 1) else 0
            rows.append((st, sf, d, 'channel_boundary'))
            channel_boundary_count += 1

    # Explicit zero-neighbor behavior. No other d=0/nonzero-sum input is legal.
    rows.append((0, 0, 0, 'zero_neighbor'))

    encoded = []
    correction = {'timestamp_needed': 0, 'timestamp_not_needed': 0,
                  'channel_needed': 0, 'channel_not_needed': 0}
    max_products = {'timestamp': 0, 'channel': 0}
    unique = set()
    for st, sf, d, _kind in rows:
        line, rec = encode(st, sf, d)
        encoded.append(line)
        unique.add((st, sf, d))
        if d > 1:
            xt, xf = st + d // 2, sf + d // 2
            mt, mf = recips(d)
            pt, pf = xt * mt, xf * mf
            max_products['timestamp'] = max(max_products['timestamp'], pt)
            max_products['channel'] = max(max_products['channel'], pf)
            qt0, qf0 = pt >> K_T, pf >> K_F
            correction['timestamp_needed' if xt - qt0 * d >= d else 'timestamp_not_needed'] += 1
            correction['channel_needed' if xf - qf0 * d >= d else 'channel_not_needed'] += 1
    (OUT / 'mean_phase3c3_cases.mem').write_text('\n'.join(encoded) + '\n')
    (OUT / 'phase3c3_fixture_coverage.json').write_text(json.dumps({
        'seed': SEED,
        'c31_timestamp_cases_recreated': len(base),
        'c31_boundary_cases_recreated': 514,
        'c31_random_cases_recreated': RANDOM_CASES,
        'paired_channel_cases_for_each_c31_record': len(base),
        'additional_channel_boundary_cases': channel_boundary_count,
        'zero_neighbor_records': 1,
        'total_mean_fixture_records': len(rows),
        'unique_sum_count_tuples': len(unique),
        'repeated_records': len(rows) - len(unique),
        'denominators_covered': list(range(22)),
        'minimum_and_maximum_legal_sum_each_denominator': True,
        'all_rounding_remainder_boundaries_in_c31_timestamp_cases': True,
        'all_rounding_remainder_boundaries_in_channel_additions': True,
        'reciprocal_correction_coverage': correction,
        'maximum_legal_reciprocal_products': max_products,
        'representable_input_word_maxima_not_driven': {
            'sum_t_25bit': (1 << 25) - 1,
            'sum_f_14bit': (1 << 14) - 1,
            'reason': 'outside the documented legal sum/count contract; simulation-only DUT assertions reject these inputs'},
        'reference': 'Python integers, divmod, positive half-up mean; no RTL-derived expected values',
    }, indent=2) + '\n')
    print(f'mean_records={len(rows)} unique={len(unique)} repeated={len(rows)-len(unique)} '
          f'c31_timestamp_records={len(base)} channel_boundary_records={channel_boundary_count}')

if __name__ == '__main__':
    main()
