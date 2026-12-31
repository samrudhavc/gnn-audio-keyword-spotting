#!/usr/bin/env python3
"""Run the existing host FP32 classifier on actual BRAM-cascade pool captures."""
import json
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
CAPTURE = HERE / "results" / "full_regression"
REFERENCE = ROOT / "HW/verification/tiny_absolute_pool/classifier_reference.json"
HOST = HERE / "results" / "full_regression" / "tiny_classifier_host"
OUTPUT = HERE / "results" / "full_regression" / "pipelined_host_classifier.json"
TOLERANCE = 1e-4


def run_host(values):
    result = subprocess.run(
        [str(HOST)], input=" ".join(map(str, values)) + "\n", text=True,
        capture_output=True, check=True,
    )
    return json.loads(result.stdout)


def max_abs_delta(a, b):
    if len(a) != len(b):
        raise AssertionError(f"length mismatch {len(a)} != {len(b)}")
    return max((abs(float(x) - float(y)) for x, y in zip(a, b)), default=0.0)


def main():
    if not HOST.is_file():
        raise SystemExit(f"host classifier executable missing: {HOST}")
    refs = json.loads(REFERENCE.read_text())
    report = {"samples": {}, "checks": 0, "errors": 0, "tolerance": TOLERANCE}
    overall = {"integer": {}, "pytorch": {}}
    for name in ("sample_0", "sample_1", "sample_2"):
        path = CAPTURE / f"{name}_pipelined_rtl.mem"
        packed = int(path.read_text().strip(), 16)
        pooled = [(packed >> (8 * c)) & 255 for c in range(64)]
        ref = refs[name]
        integer = ref["integer_conv"]
        pytorch = ref["pytorch_conv"]
        integer_pool_deltas = [a - b for a, b in zip(pooled, integer["pooled"])]
        pytorch_pool_deltas = [a - b for a, b in zip(pooled, pytorch["pooled"])]
        report["checks"] += 64
        if any(integer_pool_deltas):
            raise AssertionError(f"{name}: pipelined pooled bytes differ from integer reference")
        got = run_host(pooled)
        stage_deltas = {"integer": {}, "pytorch": {}}
        for stage in ("dequantized", "fc1", "relu", "logits"):
            for source, expected in (("integer", integer), ("pytorch", pytorch)):
                error = max_abs_delta(got[stage], expected[stage])
                stage_deltas[source][stage] = error
                overall[source][stage] = max(overall[source].get(stage, 0.0), error)
                report["checks"] += len(got[stage])
                if error >= TOLERANCE:
                    raise AssertionError(f"{name} {source} {stage}: max delta={error}")
        report["checks"] += 2
        if got["prediction"] != integer["prediction"]:
            raise AssertionError(f"{name}: pipelined host/integer prediction mismatch")
        if got["prediction"] != pytorch["prediction"]:
            raise AssertionError(f"{name}: pipelined host/PyTorch prediction mismatch")
        report["samples"][name] = {
            "label": ref["label"],
            "prediction": got["prediction"],
            "prediction_matches_label": got["prediction"] == ref["label"],
            "pooled_byte_mismatches_vs_integer": sum(x != 0 for x in integer_pool_deltas),
            "pooled_byte_mismatches_vs_pytorch": sum(
                a != b for a, b in zip(pooled, pytorch["pooled"])
            ),
            "max_pooled_abs_delta_vs_pytorch": max(map(abs, pytorch_pool_deltas), default=0),
            "max_abs_stage_deltas": stage_deltas,
            "logits": got["logits"],
        }
    report["max_abs_stage_deltas"] = overall
    OUTPUT.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    print(f"wrote {OUTPUT}")


if __name__ == "__main__":
    main()
