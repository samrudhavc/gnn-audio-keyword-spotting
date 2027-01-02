#!/usr/bin/env python3
"""Independent exact arithmetic checks for Tiny absolute graph features.

This script uses Python integer divmod as the reference. It reads, but never
writes, the immutable HW/verification/tiny_absolute_graph fixtures.
"""
from __future__ import annotations

import argparse
import json
import random
from collections import Counter
from pathlib import Path

TIME_WINDOW = 1_000_000
NUM_CHANNELS = 700
TIME_WIDTH = 20
CHANNEL_WIDTH = 10
MAX_NEIGHBORS = 21
Q16_SCALE = 65_535
VARIABLE_K = 25
SEED = 0x3C1_2027
DATASETS = ("directed", "random", "sample_0", "sample_1", "sample_2")
EXPECTED = {
    "directed": (32, 5, 220),
    "random": (4_671, 20, 19_427),
    "sample_0": (11_273, 1, 159_422),
    "sample_1": (9_386, 1, 136_625),
    "sample_2": (10_424, 1, 138_353),
}


def repo_root() -> Path:
    for p in Path(__file__).resolve().parents:
        if (p / "HW/verification/tiny_absolute_graph/metadata.json").is_file():
            return p
    raise RuntimeError("cannot locate repository root from this script")


def div_rne(numerator: int, denominator: int) -> tuple[int, int, bool]:
    if denominator <= 0:
        raise ValueError("RNE denominator must be positive")
    q, r = divmod(numerator, denominator)
    tie = 2 * r == denominator
    if 2 * r > denominator or (tie and (q & 1)):
        q += 1
    return q, r, tie


def half_up_mean(total: int, count: int) -> int:
    if count == 0:
        return 0
    return (total + (count >> 1)) // count


def q16_exact(mean: int, denominator: int) -> tuple[int, int, bool]:
    q, r, tie = div_rne(mean * Q16_SCALE, denominator)
    return min(65_535, max(0, q)), r, tie


def restoring_divide(x: int, d: int, quotient_width: int) -> tuple[int, int]:
    """Greedy shifted-denominator quotient construction, exact for q-width."""
    if d <= 0 or x < 0:
        raise ValueError("invalid restoring divider operands")
    rem = x
    quotient = 0
    for bit in range(quotient_width - 1, -1, -1):
        shifted = d << bit
        if rem >= shifted:
            rem -= shifted
            quotient |= 1 << bit
    if rem >= d:
        raise AssertionError("quotient width insufficient")
    return quotient, rem


def reciprocal_floor_divide(x: int, d: int) -> tuple[int, int]:
    """Q25 floor reciprocal plus at-most-one exact residual correction."""
    if d <= 0 or x < 0 or x >= (1 << VARIABLE_K):
        raise ValueError("operand outside reciprocal proof domain")
    if d == 1:
        return x, 0
    reciprocal = (1 << VARIABLE_K) // d
    q0 = (x * reciprocal) >> VARIABLE_K
    residual = x - q0 * d
    # Floor reciprocal is never high and is less than one quotient low.
    if residual >= d:
        q0 += 1
        residual -= d
    if not 0 <= residual < d:
        raise AssertionError("single correction did not recover exact remainder")
    return q0, residual


def constant_reciprocal(mean: int, denominator: int, input_width: int,
                        fraction_bits: int) -> tuple[int, int, bool]:
    """One-product reciprocal estimate, then exact residual/RNE correction."""
    if not 0 <= mean < (1 << input_width):
        raise ValueError("constant reciprocal input outside declared width")
    coefficient = ((1 << fraction_bits) * Q16_SCALE) // denominator
    q0 = (mean * coefficient) >> fraction_bits
    numerator = mean * Q16_SCALE
    residual = numerator - q0 * denominator
    if residual >= denominator:
        q0 += 1
        residual -= denominator
    if not 0 <= residual < denominator:
        raise AssertionError("constant reciprocal correction failed")
    tie = 2 * residual == denominator
    q = q0
    if 2 * residual > denominator or (tie and (q0 & 1)):
        q += 1
    return min(65_535, q), residual, tie


def slot_offset(slot: int) -> int:
    return slot * 10 if slot <= 10 else (slot - 21) * 10


def read_hex_lines(path: Path) -> list[int]:
    return [int(line.strip(), 16) for line in path.read_text().splitlines() if line.strip()]


def run_variable_domain() -> dict:
    rng = random.Random(SEED)
    tests = 0
    boundary_tests = 0
    random_tests = 100_000
    max_total = 0
    max_dividend = 0
    divisor_hist = Counter()
    # Exercise quotient and remainder boundaries for every legal nonzero count.
    for d in range(1, MAX_NEIGHBORS + 1):
        max_sum = d * TIME_WINDOW
        qmax = TIME_WINDOW
        sums = {0, min(1, max_sum), max_sum, max(0, max_sum - 1)}
        qs = {0, 1, 2, qmax // 2, qmax - 1, qmax}
        rs = {0, 1, d // 2, (d + 1) // 2 - 1, (d + 1) // 2, d - 1}
        for q in qs:
            for r in rs:
                s = q * d + r - (d >> 1)
                if 0 <= s <= max_sum:
                    sums.add(s)
        for total in sorted(sums):
            x = total + (d >> 1)
            q_ref, r_ref = divmod(x, d)
            q_rest, r_rest = restoring_divide(x, d, 20)
            q_recip, r_recip = reciprocal_floor_divide(x, d)
            rounded = half_up_mean(total, d)
            if (q_rest, r_rest) != (q_ref, r_ref):
                raise AssertionError(("restoring boundary", d, total, q_ref, r_ref, q_rest, r_rest))
            if (q_recip, r_recip) != (q_ref, r_ref):
                raise AssertionError(("reciprocal boundary", d, total, q_ref, r_ref, q_recip, r_recip))
            if rounded != q_ref:
                raise AssertionError(("mean rounding identity", d, total, rounded, q_ref))
            tests += 1
            boundary_tests += 1
            max_total = max(max_total, total)
            max_dividend = max(max_dividend, x)
            divisor_hist[d] += 1
    for _ in range(random_tests):
        d = rng.randint(1, MAX_NEIGHBORS)
        total = rng.randint(0, d * TIME_WINDOW)
        x = total + (d >> 1)
        q_ref, r_ref = divmod(x, d)
        q_rest, r_rest = restoring_divide(x, d, 20)
        q_recip, r_recip = reciprocal_floor_divide(x, d)
        if (q_rest, r_rest) != (q_ref, r_ref) or (q_recip, r_recip) != (q_ref, r_ref):
            raise AssertionError(("random variable division", d, total))
        if half_up_mean(total, d) != q_ref:
            raise AssertionError(("random mean rounding", d, total))
        tests += 1
        max_total = max(max_total, total)
        max_dividend = max(max_dividend, x)
        divisor_hist[d] += 1
    if max_dividend >= (1 << VARIABLE_K):
        raise AssertionError("Q25 reciprocal proof bound exceeded")
    # Check the remainder-based half-up identity over every remainder for each d.
    identity_checks = 0
    for d in range(1, MAX_NEIGHBORS + 1):
        for q in (0, 1, 2, TIME_WINDOW - 1):
            for r in range(d):
                total = q * d + r
                if total <= d * TIME_WINDOW:
                    if half_up_mean(total, d) != q + (2 * r >= d):
                        raise AssertionError(("remainder rounding identity", d, q, r))
                    identity_checks += 1
    return {
        "seed": SEED,
        "denominators_all_covered": list(range(1, MAX_NEIGHBORS + 1)),
        "boundary_cases": boundary_tests,
        "deterministic_random_cases": random_tests,
        "variable_divider_comparisons": tests,
        "remainder_rounding_identity_checks": identity_checks,
        "maximum_tested_sum": max_total,
        "maximum_tested_adjusted_dividend": max_dividend,
        "maximum_adjusted_dividend_bound": MAX_NEIGHBORS * TIME_WINDOW + (MAX_NEIGHBORS // 2),
        "divisor_case_counts": {str(k): divisor_hist[k] for k in range(1, MAX_NEIGHBORS + 1)},
        "all_cases_within_q25_bound": True,
    }


def run_constant_domains() -> dict:
    specs = (("timestamp", 1_000_000, TIME_WIDTH, 20),
             ("channel", 700, CHANNEL_WIDTH, 10))
    out = {}
    for name, denominator, width, k in specs:
        coefficient = ((1 << k) * Q16_SCALE) // denominator
        values = 1 << width
        ties_even = ties_odd = 0
        for mean in range(values):
            got, rem, tie = constant_reciprocal(mean, denominator, width, k)
            expected, _, expected_tie = q16_exact(mean, denominator)
            if got != expected:
                raise AssertionError(("constant reciprocal mismatch", name, mean, expected, got))
            if tie != expected_tie:
                raise AssertionError(("tie metadata mismatch", name, mean))
            if tie:
                # q before RNE determines tie parity; reconstruct exactly.
                qfloor = (mean * Q16_SCALE) // denominator
                if qfloor & 1: ties_odd += 1
                else: ties_even += 1
        out[name] = {
            "denominator": denominator,
            "representable_mean_values_exhausted": values,
            "fraction_bits_K": k,
            "reciprocal_coefficient_floor": coefficient,
            "coefficient_width_bits": coefficient.bit_length(),
            "exact_matches": values,
            "ties_with_even_floor_quotient": ties_even,
            "ties_with_odd_floor_quotient": ties_odd,
            "saturated_values": sum(q16_exact(v, denominator)[0] == 65_535 for v in range(values)),
        }
    return out


def check_graph_fixtures(root: Path) -> dict:
    fixture_root = root / "HW/verification/tiny_absolute_graph"
    events_checked = connected_total = feature_values = zero_events = 0
    max_count = max_sum_t = max_sum_f = max_event_t = max_event_f = 0
    count_hist = Counter()
    exact_mismatch = historical_mismatch = pytorch_mismatch = 0
    dataset_results = {}
    all_times = []
    for dataset in DATASETS:
        expected_events, expected_samples, expected_edges = EXPECTED[dataset]
        base = fixture_root / dataset
        events = read_hex_lines(base / "events.mem")
        edges = read_hex_lines(base / "edges.mem")
        exact_features = read_hex_lines(base / "features.mem")
        historical = read_hex_lines(base / "features_historical.mem")
        pytorch = read_hex_lines(base / "features_pytorch.mem")
        if not (len(events) == len(edges) == len(exact_features) == len(historical) == len(pytorch) == expected_events):
            raise AssertionError(("fixture row count", dataset))
        sample_count = connected = empty = local_max_count = local_max_sum_t = local_max_sum_f = 0
        local_feature_mismatch = local_hist_mismatch = local_pt_mismatch = 0
        for i, packed_event in enumerate(events):
            if (packed_event & 1) != 1:
                raise AssertionError(("invalid input event", dataset, i))
            timestamp = (packed_event >> 12) & ((1 << TIME_WIDTH) - 1)
            channel = (packed_event >> 2) & ((1 << CHANNEL_WIDTH) - 1)
            is_last = (packed_event >> 1) & 1
            if timestamp > TIME_WINDOW or channel >= NUM_CHANNELS:
                raise AssertionError(("fixture event outside intended range", dataset, i, timestamp, channel))
            edge_word = edges[i]
            total_t = total_f = count = 0
            for slot in range(MAX_NEIGHBORS):
                item = (edge_word >> (17 * slot)) & ((1 << 17) - 1)
                if item & 1:
                    dt = (item >> 1) & 0xFFFF
                    if dt > 20_000 or dt > timestamp:
                        raise AssertionError(("connected dt outside contract", dataset, i, slot, dt, timestamp))
                    source_t = timestamp - dt
                    source_f = channel + slot_offset(slot)
                    if not 0 <= source_f < NUM_CHANNELS:
                        raise AssertionError(("connected source channel outside contract", dataset, i, slot, source_f))
                    total_t += source_t
                    total_f += source_f
                    count += 1
            if count > MAX_NEIGHBORS:
                raise AssertionError(("neighbor count bound", dataset, i, count))
            if count == 0:
                empty += 1
            count_hist[count] += 1
            mean_t = half_up_mean(total_t, count)
            mean_f = half_up_mean(total_f, count)
            q_t, _, _ = q16_exact(mean_t, TIME_WINDOW)
            q_f, _, _ = q16_exact(mean_f, NUM_CHANNELS)
            word = (q_t << 16) | q_f
            local_feature_mismatch += word != exact_features[i]
            local_hist_mismatch += word != historical[i]
            local_pt_mismatch += word != pytorch[i]
            local_max_count = max(local_max_count, count)
            local_max_sum_t = max(local_max_sum_t, total_t)
            local_max_sum_f = max(local_max_sum_f, total_f)
            connected += count
            sample_count += is_last
            events_checked += 1
            feature_values += 2
            max_event_t = max(max_event_t, timestamp)
            max_event_f = max(max_event_f, channel)
            all_times.append(timestamp)
        if sample_count != expected_samples or connected != expected_edges:
            raise AssertionError(("fixture aggregate", dataset, sample_count, connected))
        dataset_results[dataset] = {
            "events": len(events), "samples": sample_count,
            "connected_edges": connected, "feature_values_checked": len(events) * 2,
            "zero_neighbor_events": empty, "maximum_neighbor_count": local_max_count,
            "maximum_timestamp_sum": local_max_sum_t,
            "maximum_channel_sum": local_max_sum_f,
            "exact_integer_reference_mismatches": local_feature_mismatch,
            "historical_cpp_feature_mismatches": local_hist_mismatch,
            "pytorch_feature_mismatches": local_pt_mismatch,
        }
        connected_total += connected
        zero_events += empty
        max_count = max(max_count, local_max_count)
        max_sum_t = max(max_sum_t, local_max_sum_t)
        max_sum_f = max(max_sum_f, local_max_sum_f)
        exact_mismatch += local_feature_mismatch
        historical_mismatch += local_hist_mismatch
        pytorch_mismatch += local_pt_mismatch
    if events_checked != 35_786 or connected_total != 454_047 or sum(EXPECTED[d][1] for d in DATASETS) != 28:
        raise AssertionError(("aggregate fixture inventory", events_checked, connected_total))
    return {
        "datasets": dataset_results,
        "aggregate": {
            "events": events_checked, "samples": 28,
            "connected_edges": connected_total,
            "feature_values_checked": feature_values,
            "zero_neighbor_events": zero_events,
            "maximum_neighbor_count": max_count,
            "maximum_observed_timestamp_sum": max_sum_t,
            "maximum_observed_channel_sum": max_sum_f,
            "maximum_event_timestamp": max_event_t,
            "maximum_event_channel": max_event_f,
            "denominator_histogram": {str(k): count_hist[k] for k in sorted(count_hist)},
            "exact_integer_reference_mismatches": exact_mismatch,
            "historical_cpp_feature_mismatches": historical_mismatch,
            "pytorch_feature_mismatches": pytorch_mismatch,
        },
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--json", type=Path, help="optional summary output path")
    args = parser.parse_args()
    root = repo_root()
    variable = run_variable_domain()
    constants = run_constant_domains()
    fixtures = check_graph_fixtures(root)
    result = {
        "reference": "integer Python divmod; protected RTL contract",
        "seed": SEED,
        "variable_division": variable,
        "constant_normalization_exhaustive": constants,
        "immutable_graph_fixtures": fixtures,
        "proof_scope": {
            "variable_reciprocal": "For x < 2^25, floor(x*floor(2^25/d)/2^25) is either floor(x/d) or one less; residual >= d corrects the latter. This proves all d=1..21 and legal sums after checking the bound.",
            "constant_normalization": "Exhaustive over every representable mean bit pattern for the 20-bit timestamp and 10-bit channel inputs, using K=20 and K=10 respectively; reciprocal coefficient underestimation is less than one output quotient unit.",
            "fixtures": "All protected fixture events, edge slots, exact feature words, event/sample counts, and edge totals were read and checked; no fixture was regenerated.",
        },
    }
    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
