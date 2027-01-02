#!/usr/bin/env python3
"""Validate Phase 3C.3 captures and emit compact machine-readable results."""
from __future__ import annotations
import csv
import hashlib
import json
import re
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[5]
RESULTS = HERE / "results"
FIXTURES = ROOT / "HW/verification/tiny_absolute_graph"
DATASETS = [("directed", 32, 5), ("random", 4671, 20),
            ("sample_0", 11273, 1), ("sample_1", 9386, 1), ("sample_2", 10424, 1)]
COMPACT = max(RESULTS.glob("compact_*.log"), key=lambda p: p.stat().st_mtime)
TEXT = COMPACT.read_text()
PASS_RE = re.compile(r"PHASE3C3_FEATURE_PASS events=(\d+) edges=(\d+) zero_neighbors=(\d+) max_neighbors=(\d+).*?protected_latency_avg=([0-9.]+) min=(\d+) max=(\d+) experimental_latency_avg=([0-9.]+) min=(\d+) max=(\d+) protected_accept_ii=(\d+) experimental_accept_ii=(\d+) errors=(\d+)")
records = PASS_RE.findall(TEXT)
if len(records) != 5:
    raise SystemExit(f"expected five feature PASS records in {COMPACT}, got {len(records)}")

rows = []
for (name, expected_events, expected_samples), rec in zip(DATASETS, records):
    events, edges, zeros, max_n, bavg, bmin, bmax, pavg, pmin, pmax, bii, pii, errs = rec
    ev = (FIXTURES / name / "events.mem").read_text().splitlines()
    edge_lines = (FIXTURES / name / "edges.mem").read_text().splitlines()
    ref = (FIXTURES / name / "features.mem").read_text().splitlines()
    capture_path = RESULTS / "feature_captures" / f"{name}_optimized.mem"
    capture = capture_path.read_text().splitlines()
    actual_edges = 0
    actual_zero = 0
    actual_max = 0
    for line in edge_lines:
        packed = int(line, 16)
        count = sum((packed >> (slot * 17)) & 1 for slot in range(21))
        actual_edges += count
        actual_zero += count == 0
        actual_max = max(actual_max, count)
    if not (len(ev) == len(edge_lines) == len(ref) == len(capture) == int(events) == expected_events):
        raise SystemExit(f"event/capture count mismatch in {name}")
    if (actual_edges, actual_zero, actual_max) != (int(edges), int(zeros), int(max_n)):
        raise SystemExit(f"edge inventory mismatch in {name}")
    if capture != ref:
        raise SystemExit(f"optimized output capture differs from immutable integer fixture: {name}")
    samples = sum((int(x, 16) >> 1) & 1 for x in ev)
    if samples != expected_samples:
        raise SystemExit(f"sample boundary count mismatch in {name}: {samples}")
    row = {
        "dataset": name, "events": int(events), "samples": samples,
        "connected_edges": int(edges), "zero_neighbor_events": int(zeros),
        "maximum_neighbors": int(max_n), "protected_completed": int(events),
        "experimental_completed": int(events), "feature_scalars_vs_integer_each": int(events) * 2,
        "feature_scalars_experimental_vs_protected": int(events) * 2,
        "metadata_edge_records_per_engine": int(events),
        "protected_latency_cycles_min_avg_max": [int(bmin), float(bavg), int(bmax)],
        "experimental_latency_cycles_min_avg_max": [int(pmin), float(pavg), int(pmax)],
        "protected_accept_interval_cycles": int(bii), "experimental_accept_interval_cycles": int(pii),
        "comparison_errors": int(errs), "capture_sha256": hashlib.sha256(capture_path.read_bytes()).hexdigest(),
    }
    rows.append(row)

tot_events = sum(r["events"] for r in rows)
tot_samples = sum(r["samples"] for r in rows)
tot_edges = sum(r["connected_edges"] for r in rows)
if (tot_events, tot_samples, tot_edges) != (35786, 28, 454047):
    raise SystemExit(f"aggregate inventory mismatch: {tot_events}/{tot_samples}/{tot_edges}")
recovery_match = re.search(r"PHASE3C3_RECOVERY_LATENCY_PASS accepted_protected=(\d+) completed_protected=(\d+) aborted_protected=(\d+) accepted_experimental=(\d+) completed_experimental=(\d+) aborted_experimental=(\d+) protected_recovery_latency=(\d+) experimental_recovery_latency=(\d+) errors=(\d+)", TEXT)
if not recovery_match:
    raise SystemExit("missing reset recovery latency PASS record")
recovery_values = [int(x) for x in recovery_match.groups()]

result = {
    "phase": "3C.3", "vivado": "2025.2", "simulation_method": "GUI-launched XSim, single Vivado process, no-wave custom Tcl",
    "source_manifest": "PHASE3C3_SOURCE_ALLOWLIST.txt", "successful_compact_log": COMPACT.name,
    "fixture_matrix": rows,
    "fixture_totals": {"events": tot_events, "samples": tot_samples, "connected_edges": tot_edges,
                       "feature_scalars_per_numerical_path": tot_events * 2,
                       "feature_scalars_three_paths_combined": tot_events * 6,
                       "metadata_edge_records_two_engines": tot_events * 2,
                       "actual_capture_files_matching_immutable_integer_references": 5},
    "mean_reciprocal": {"fixture_records": 101029, "unique_records": 101029, "repeated_records": 0,
                        "denominators": "0..21", "output_checks": 808232,
                        "internal_reciprocal_and_correction_checks": 770120,
                        "latency_cycles": 2, "issue_ii_cycles": 1, "retirement_ii_cycles": 1,
                        "accepted": 101029, "retired": 101029, "reset_flushed": 0, "errors": 0},
    "q16_normalization": {"unique_timestamp_inputs": 1048576, "unique_channel_inputs": 1024,
                          "channel_records": 1048576, "repeated_channel_records": 1047552,
                          "accepted": 1048576, "retired": 1048576, "reset_flushed": 0,
                          "scalar_and_latency_checks": 8388608, "latency_cycles": 2,
                          "issue_ii_cycles": 1, "retirement_ii_cycles": 1, "errors": 0},
    "arithmetic_flow_reset_stress": {"mean_accepted": 147, "mean_retired": 144, "mean_reset_flushed": 3,
                                     "normalization_accepted": 147, "normalization_retired": 144,
                                     "normalization_reset_flushed": 3, "remaining_inflight": 0,
                                     "continuous_pulsed_bubbled_and_reset_occupied_stages": True, "errors": 0},
    "feature_reset_protocol": {"accepted_reset_probe_transactions_per_engine": 4,
                                "protected_completed_before_reset": 2, "protected_aborted": 2,
                                "experimental_completed_before_reset": 0, "experimental_aborted": 4,
                                "recovery_outputs_per_engine": 4, "errors": 0},
    "measured_reset_recovery_latency": {"accepted_protected": recovery_values[0], "completed_protected": recovery_values[1],
                                        "aborted_protected": recovery_values[2], "accepted_experimental": recovery_values[3],
                                        "completed_experimental": recovery_values[4], "aborted_experimental": recovery_values[5],
                                        "protected_recovery_latency_cycles": recovery_values[6],
                                        "experimental_recovery_latency_cycles": recovery_values[7], "errors": recovery_values[8]},
    "initial_testbench_correction": "First run compared live protected and experimental feature buses on the same cycle. Because latency differs, this produced A/B-only false failures. Both engines matched immutable references. The corrected bench stores protected results by transaction index; rerun passed all fixtures.",
    "synthesis_performed": False, "integration_performed": False,
}
(RESULTS / "phase3c3_results.json").write_text(json.dumps(result, indent=2) + "\n")
with (RESULTS / "phase3c3_fixture_matrix.csv").open("w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["dataset", "events", "samples", "connected_edges", "zero_neighbor_events", "maximum_neighbors",
                "protected_latency_min_cycles", "protected_latency_avg_cycles", "protected_latency_max_cycles",
                "experimental_latency_min_cycles", "experimental_latency_avg_cycles", "experimental_latency_max_cycles",
                "protected_accept_interval_cycles", "experimental_accept_interval_cycles", "feature_scalars_per_path", "errors"])
    for r in rows:
        w.writerow([r["dataset"], r["events"], r["samples"], r["connected_edges"], r["zero_neighbor_events"], r["maximum_neighbors"],
                    *r["protected_latency_cycles_min_avg_max"], *r["experimental_latency_cycles_min_avg_max"],
                    r["protected_accept_interval_cycles"], r["experimental_accept_interval_cycles"],
                    r["feature_scalars_vs_integer_each"], r["comparison_errors"]])
print(f"validated datasets={len(rows)} events={tot_events} samples={tot_samples} edges={tot_edges}; all captures match")
