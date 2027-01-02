#!/usr/bin/env python3
"""Generate compact independent integer fixtures for Phase 3C.2 RTL tests."""
from __future__ import annotations
import json
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parent / "fixtures"
SEED = 0x3C2_2027
TIME_D = 1_000_000
CHAN_D = 700
MAX_D = 21


def recip(k: int, d: int) -> int:
    return (1 << k) // d


def div_contract(total: int, d: int) -> tuple[int, int]:
    if d == 0:
        return 0, 0
    return divmod(total + d // 2, d)


def q16(mean: int, d: int) -> tuple[int, int, int, bool]:
    q, r = divmod(mean * 65535, d)
    tie = (2 * r == d)
    out = q + int(2 * r > d or (tie and (q & 1)))
    return q, r, min(65535, out), tie


def mean_cases() -> tuple[list[tuple[int, int, int, int, int, int, int]], dict]:
    rng = random.Random(SEED)
    rows: dict[tuple[int, int, int], tuple[int, int, int, int]] = {}
    correction = {"timestamp": {"needed": 0, "not_needed": 0},
                  "channel": {"needed": 0, "not_needed": 0}}
    for d in range(0, MAX_D + 1):
        if d == 0:
            rows[(0, 0, 0)] = (0, 0, 0, 0)
            continue
        tmax, fmax = d * TIME_D, d * 699
        tsum = {0, min(1, tmax), tmax, max(0, tmax - 1)}
        fsum = {0, min(1, fmax), fmax, max(0, fmax - 1)}
        for q in {0, 1, 2, TIME_D // 2, TIME_D - 1, TIME_D}:
            for r in {0, 1, d // 2, d - 1}:
                s = q * d + r - d // 2
                if 0 <= s <= tmax:
                    tsum.add(s)
        for q in {0, 1, 2, 349, 698, 699}:
            for r in {0, 1, d // 2, d - 1}:
                s = q * d + r - d // 2
                if 0 <= s <= fmax:
                    fsum.add(s)
        for st in tsum:
            for sf in fsum:
                rows[(st, sf, d)] = (*div_contract(st, d), *div_contract(sf, d))
        for _ in range(96):
            st = rng.randint(0, tmax)
            sf = rng.randint(0, fmax)
            rows[(st, sf, d)] = (*div_contract(st, d), *div_contract(sf, d))

    ordered = sorted(rows.items(), key=lambda item: (item[0][2], item[0][0], item[0][1]))
    encoded = []
    for tag, ((st, sf, d), (qt, rt, qf, rf)) in enumerate(ordered):
        if d and (st > d * TIME_D or sf > d * 699):
            raise AssertionError("invalid variable-divider fixture")
        if d > 1:
            xt, xf = st + d // 2, sf + d // 2
            q0t = (xt * recip(25, d)) >> 25
            q0f = (xf * recip(14, d)) >> 14
            nt = xt - q0t * d >= d
            nf = xf - q0f * d >= d
            correction["timestamp"]["needed" if nt else "not_needed"] += 1
            correction["channel"]["needed" if nf else "not_needed"] += 1
        # 84 bits: sum_t[25], sum_f[14], count[5], q_t[20], q_f[10], r_t[5], r_f[5].
        word = (st << 59) | (sf << 45) | (d << 40) | (qt << 20) | (qf << 10) | (rt << 5) | rf
        encoded.append(f"{word:021x}")
    return ordered, {"rows": encoded, "reciprocal_correction_cases": correction}


def normalization_cases() -> tuple[list[tuple[int, int]], dict]:
    rng = random.Random(SEED ^ 0x55AA)
    pairs = {(0, 0), (1, 1), (TIME_D - 1, CHAN_D - 1),
             (TIME_D, CHAN_D), (TIME_D + 1, CHAN_D + 1),
             ((1 << 20) - 1, (1 << 10) - 1)}
    pairs.update((x, y) for x in (0, 1, 2, TIME_D // 2, TIME_D - 1,
                                   TIME_D, TIME_D + 1, (1 << 20) - 1)
                 for y in (0, 1, 2, CHAN_D // 2, CHAN_D - 1,
                           CHAN_D, CHAN_D + 1, (1 << 10) - 1))
    tie_examples = {"timestamp_even_floor": [], "timestamp_odd_floor": [],
                    "channel_even_floor": [], "channel_odd_floor": []}
    for mean in range(1 << 20):
        q, r = divmod(mean * 65535, TIME_D)
        if 2 * r == TIME_D:
            name = "timestamp_odd_floor" if q & 1 else "timestamp_even_floor"
            if len(tie_examples[name]) < 4:
                tie_examples[name].append(mean)
    for mean in range(1 << 10):
        q, r = divmod(mean * 65535, CHAN_D)
        if 2 * r == CHAN_D:
            name = "channel_odd_floor" if q & 1 else "channel_even_floor"
            if len(tie_examples[name]) < 4:
                tie_examples[name].append(mean)
    for mt in sum((v for k, v in tie_examples.items() if k.startswith("timestamp")), []):
        for mf in (0, CHAN_D, (1 << 10) - 1):
            pairs.add((mt, mf))
    for mf in sum((v for k, v in tie_examples.items() if k.startswith("channel")), []):
        for mt in (0, TIME_D, (1 << 20) - 1):
            pairs.add((mt, mf))
    for _ in range(1500):
        pairs.add((rng.randrange(1 << 20), rng.randrange(1 << 10)))

    ordered = sorted(pairs)
    encoded = []
    corrections = {"timestamp": 0, "channel": 0}
    ties = {"timestamp_even_floor": 0, "timestamp_odd_floor": 0,
            "channel_even_floor": 0, "channel_odd_floor": 0}
    for mt, mf in ordered:
        qt, rt, ot, tt = q16(mt, TIME_D)
        qf, rf, of, tf = q16(mf, CHAN_D)
        corrections["timestamp"] += ((mt * 68718) >> 20) < qt
        corrections["channel"] += ((mf * 95868) >> 10) < qf
        if tt:
            ties["timestamp_odd_floor" if qt & 1 else "timestamp_even_floor"] += 1
        if tf:
            ties["channel_odd_floor" if qf & 1 else "channel_even_floor"] += 1
        # 126 bits in field order documented in tb_tiny_absolute_q16_normalization.sv.
        word = (mt << 106) | (mf << 96) | (qt << 79) | (rt << 59) | (qf << 42) | (rf << 32) | (ot << 16) | of
        encoded.append(f"{word:032x}")
    meta = {"rows": encoded, "tie_examples": tie_examples,
            "fixture_tie_counts": ties, "reciprocal_correction_rows": corrections}
    return ordered, meta


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    mean_rows, mean_meta = mean_cases()
    norm_rows, norm_meta = normalization_cases()
    (OUT / "mean_reciprocal_cases.mem").write_text("\n".join(mean_meta.pop("rows")) + "\n")
    (OUT / "q16_normalization_cases.mem").write_text("\n".join(norm_meta.pop("rows")) + "\n")
    summary = {
        "seed": SEED,
        "mean_fixture_rows": len(mean_rows),
        "mean_denominators": list(range(22)),
        "mean_reciprocal_correction_coverage": mean_meta["reciprocal_correction_cases"],
        "normalization_fixture_rows": len(norm_rows),
        "normalization_ties": norm_meta["fixture_tie_counts"],
        "normalization_tie_means": norm_meta["tie_examples"],
        "normalization_reciprocal_correction_rows": norm_meta["reciprocal_correction_rows"],
        "mean_format_bits": 84,
        "normalization_format_bits": 126,
        "reference": "Python integer divmod and exact positive half-up / nearest-even rules",
    }
    (OUT / "fixture_coverage.json").write_text(json.dumps(summary, indent=2) + "\n")
    print(json.dumps(summary, indent=2))

if __name__ == "__main__":
    main()
