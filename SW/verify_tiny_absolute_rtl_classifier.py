"""Compare RTL-captured absolute-feature pooled outputs with the host C head."""
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WORK = ROOT / "HW/verification/tiny_pool"
ABS = ROOT / "HW/verification/tiny_absolute_pool"
HOST = WORK / "build/tiny_classifier_host"


def run_classifier(values):
    proc = subprocess.run(
        [str(HOST)], input=" ".join(map(str, values)) + "\n", text=True,
        capture_output=True, check=True,
    )
    return json.loads(proc.stdout)


def main():
    reference = json.loads((ABS / "classifier_reference.json").read_text())
    results = {"samples": {}, "checks": 0, "errors": 0}
    max_deltas = {"integer": {}, "pytorch": {}}
    for sample in ("sample_0", "sample_1", "sample_2"):
        path = WORK / "rtl_output_reference" / f"{sample}.mem"
        packed = int(path.read_text().strip(), 16)
        pooled = [(packed >> (8 * c)) & 0xFF for c in range(64)]
        entry = reference[sample]
        integer = entry["integer_conv"]
        pytorch = entry["pytorch_conv"]
        pooled_diff = [a - b for a, b in zip(pooled, integer["pooled"])]
        if any(pooled_diff):
            raise AssertionError(f"{sample}: RTL/integer pooled mismatch {pooled_diff}")
        got = run_classifier(pooled)
        stage_max = {"integer": {}, "pytorch": {}}
        for stage in ("dequantized", "fc1", "relu", "logits"):
            for model_name, model_ref in (("integer", integer), ("pytorch", pytorch)):
                diffs = [a - b for a, b in zip(got[stage], model_ref[stage])]
                err = max(map(abs, diffs), default=0.0)
                stage_max[model_name][stage] = err
                max_deltas[model_name][stage] = max(
                    max_deltas[model_name].get(stage, 0.0), err
                )
                if err >= 1e-4:
                    raise AssertionError(f"{sample} {model_name} {stage}: max error {err}")
                results["checks"] += len(diffs)
        if got["prediction"] != integer["prediction"]:
            raise AssertionError(f"{sample}: C/integer prediction mismatch")
        if got["prediction"] != pytorch["prediction"]:
            raise AssertionError(f"{sample}: C/PyTorch prediction mismatch")
        results["checks"] += 2
        results["samples"][sample] = {
            "label": entry["label"],
            "prediction": got["prediction"],
            "rtl_integer_pooled_mismatches": sum(x != 0 for x in pooled_diff),
            "rtl_pytorch_pooled_mismatches": sum(
                a != b for a, b in zip(pooled, pytorch["pooled"])
            ),
            "max_abs_deltas": stage_max,
            "logits": got["logits"],
        }
    results["max_abs_deltas"] = max_deltas
    out = WORK / "absolute_rtl_host_classifier.json"
    out.write_text(json.dumps(results, indent=2) + "\n")
    print(json.dumps(results, indent=2))
    print(f"wrote {out}")


if __name__ == "__main__":
    main()
