#!/usr/bin/env python3
"""Verify the Phase 3B.5 actual pooled captures with the unchanged host C model."""
import json
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
CAPTURES = HERE / "results" / "pool_captures"
HOST = ROOT / "HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/full_regression/tiny_classifier_host"
REFERENCE = ROOT / "HW/verification/tiny_absolute_pool/classifier_reference.json"
BASELINE = ROOT / "HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/full_regression/pipelined_host_classifier.json"
RESULTS = HERE / "results" / "host_classifier"
OUTPUT = RESULTS / "phase3b5_host_classifier.json"
TOLERANCE = 1e-4


def max_abs_delta(actual, expected):
    if len(actual) != len(expected):
        raise AssertionError(f"length mismatch {len(actual)} != {len(expected)}")
    return max((abs(float(a) - float(b)) for a, b in zip(actual, expected)), default=0.0)


def run_host(values):
    result = subprocess.run(
        [str(HOST)], input=" ".join(map(str, values)) + "\n", text=True,
        capture_output=True, check=True,
    )
    return json.loads(result.stdout)


def main():
    if not HOST.is_file() or not REFERENCE.is_file() or not BASELINE.is_file():
        raise SystemExit("host executable or protected classifier reference is missing")
    refs = json.loads(REFERENCE.read_text())
    baseline = json.loads(BASELINE.read_text())
    report = {"tolerance": TOLERANCE, "checks": 0, "errors": 0, "samples": {}}
    max_deltas = {source: {stage: 0.0 for stage in ("dequantized", "fc1", "relu", "logits")}
                  for source in ("integer", "pytorch")}
    for name in ("sample_0", "sample_1", "sample_2"):
        capture = CAPTURES / f"{name}_pipelined_pool.mem"
        lines = capture.read_text().splitlines()
        if len(lines) != 1:
            raise AssertionError(f"{name}: expected one pooled vector, got {len(lines)} lines")
        packed = int(lines[0], 16)
        pooled = [(packed >> (8 * channel)) & 0xff for channel in range(64)]
        reference = refs[name]
        per_sample = {"label": reference["label"], "pooled_bytes": 64,
                      "pooled_byte_mismatches_vs_integer": 0,
                      "pooled_byte_mismatches_vs_pytorch": 0,
                      "stage_max_abs_deltas": {"integer": {}, "pytorch": {}}}
        for source in ("integer", "pytorch"):
            expected = reference[f"{source}_conv"]
            mismatches = sum(a != b for a, b in zip(pooled, expected["pooled"]))
            if mismatches:
                raise AssertionError(f"{name}: {mismatches} pooled-byte mismatches vs {source}")
            per_sample[f"pooled_byte_mismatches_vs_{source}"] = mismatches
        report["checks"] += 64

        actual = run_host(pooled)
        for stage in ("dequantized", "fc1", "relu", "logits"):
            for source in ("integer", "pytorch"):
                delta = max_abs_delta(actual[stage], reference[f"{source}_conv"][stage])
                per_sample["stage_max_abs_deltas"][source][stage] = delta
                max_deltas[source][stage] = max(max_deltas[source][stage], delta)
                report["checks"] += len(actual[stage])
                if delta >= TOLERANCE:
                    raise AssertionError(f"{name} {source} {stage}: max delta {delta} >= {TOLERANCE}")

        protected_prediction = baseline["samples"][name]["prediction"]
        predictions = {"actual_host": actual["prediction"],
                       "protected_phase3a": protected_prediction,
                       "integer_reference": reference["integer_conv"]["prediction"],
                       "pytorch_reference": reference["pytorch_conv"]["prediction"]}
        report["checks"] += 2
        if len(set(predictions.values())) != 1:
            raise AssertionError(f"{name}: prediction mismatch {predictions}")
        per_sample.update({"prediction": actual["prediction"],
                           "prediction_matches_label": actual["prediction"] == reference["label"],
                           "predictions": predictions,
                           "max_logit_abs_delta": max(
                               per_sample["stage_max_abs_deltas"]["integer"]["logits"],
                               per_sample["stage_max_abs_deltas"]["pytorch"]["logits"]),
                           "actual_logits": actual["logits"]})
        report["samples"][name] = per_sample

    report["max_abs_stage_deltas"] = max_deltas
    report["max_logit_abs_delta"] = max(max_deltas["integer"]["logits"], max_deltas["pytorch"]["logits"])
    RESULTS.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    print(f"wrote {OUTPUT}")


if __name__ == "__main__":
    main()
