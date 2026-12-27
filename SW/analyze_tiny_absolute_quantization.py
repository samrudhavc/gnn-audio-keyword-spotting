"""Exhaustively compare absolute-feature input quantization over legal means."""
from __future__ import annotations

import json
import sys
from pathlib import Path

import dotmap
import torch
import yaml

ROOT = Path(__file__).resolve().parent
OUT = ROOT.parent / "HW/verification/tiny_pool/absolute_quantization_exhaustive.json"
sys.path.insert(0, str(ROOT))
from models.recognition import LNRecognition


def divide_even(numerator: torch.Tensor, denominator: int) -> torch.Tensor:
    q = torch.div(numerator, denominator, rounding_mode="floor")
    r = numerator - q * denominator
    return q + ((2 * r > denominator) |
                ((2 * r == denominator) & ((q & 1) != 0))).to(torch.int64)


def inspect_axis(name: str, maximum: int, denominator: int, scale: torch.Tensor):
    means = torch.arange(maximum + 1, dtype=torch.int64)
    features = (means.to(torch.float32) / float(denominator)).to(torch.float32)
    expected = (features / scale).clamp(0, 65535).round().to(torch.int64)
    # Same rational expression used by the current feature_gen_tiny function.
    rational = divide_even(means * 65535, denominator).clamp(0, 65535)
    recovered = torch.round(features.to(torch.float64) * denominator).to(torch.int64)
    mismatch = torch.where(expected != rational)[0]
    return {
        "feature": name,
        "valid_mean_min": 0,
        "valid_mean_max": maximum,
        "denominator": denominator,
        "values_checked": int(means.numel()),
        "float32_mean_recovery_mismatches": int((recovered != means).sum()),
        "rtl_rational_mismatch_count": int(mismatch.numel()),
        "mismatch_delta_counts": {
            str(int(d)): int((expected[mismatch] - rational[mismatch] == d).sum())
            for d in torch.unique(expected[mismatch] - rational[mismatch]).tolist()
        },
        "mismatches": [
            {"mean": int(i), "pytorch_quantized": int(expected[i]),
             "rtl_rational": int(rational[i])}
            for i in mismatch.tolist()
        ],
        "boundary_vectors": [
            {"mean": int(i), "pytorch": int(expected[i]), "rtl": int(rational[i])}
            for i in sorted(set([0, 1, maximum // 2, maximum - 1, maximum]))
        ],
        "maximum_absolute_quantized_difference": int(
            (expected - rational).abs().max()
        ),
    }


def main():
    torch.set_num_threads(1)
    cfg = dotmap.DotMap(yaml.safe_load((ROOT / "configs/digits_tiny_aug_absolute.yaml").read_text()))
    checkpoint = torch.load(ROOT / "checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt",
                            map_location="cpu", weights_only=False)
    model = LNRecognition(cfg)
    for i in range(1, 5):
        conv = getattr(model.model, f"conv{i}")
        conv.qlinear = torch.nn.Linear(conv.input_dim, conv.output_dim, bias=True)
    model.load_state_dict(checkpoint["state_dict"], strict=True)
    conv = model.model.conv1
    scale = conv.observer_input.scale.detach().cpu()
    if int(conv.qscale_in) != 65537 or int(conv.observer_input.zero_point) != 0:
        raise RuntimeError("checkpoint Conv1 input quantization parameters changed")
    out = {
        "checkpoint_sha256": __import__("hashlib").sha256(
            (ROOT / "checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt").read_bytes()
        ).hexdigest(),
        "qscale_in_q32": int(conv.qscale_in),
        "zero_point": int(conv.observer_input.zero_point),
        "float32_scale": float(scale),
        "rtl_integer_formula": "round_to_nearest_even(mean * 65535 / denominator), clamp 0..65535",
        "axes": [
            inspect_axis("absolute_mean_timestamp", 1_000_000, 1_000_000, scale),
            inspect_axis("absolute_mean_channel", 699, 700, scale),
        ],
    }
    OUT.write_text(json.dumps(out, indent=2) + "\n")
    for axis in out["axes"]:
        print(axis["feature"], axis["values_checked"],
              "mismatches", axis["rtl_rational_mismatch_count"],
              "recovery mismatches", axis["float32_mean_recovery_mismatches"], flush=True)
    print("wrote", OUT, flush=True)


if __name__ == "__main__":
    main()
