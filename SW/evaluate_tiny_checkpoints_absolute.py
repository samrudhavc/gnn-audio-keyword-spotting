"""Full SHD checkpoint evaluation using historical absolute graph features."""
from __future__ import annotations

import hashlib
import json
import sys
import time
from pathlib import Path

import dotmap
import torch
import yaml
from torch.utils.data import DataLoader

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parent
CONFIG = ROOT / "configs/digits_tiny_aug_absolute.yaml"
OUT = REPO / "HW/verification/tiny_pool/absolute_checkpoint_evaluation.json"
CHECKPOINTS = [
    ("float", ROOT / "checkpoints/tiny_aug/float/best_model_tiny_float-epoch=99-train_loss_epoch=0.3478.ckpt", False),
    ("calibrated", ROOT / "checkpoints/tiny_aug/calibrated/best_model_tiny_calibrated-epoch=19-train_loss_epoch=0.2807.ckpt", False),
    ("quantized_saved", ROOT / "checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt", True),
]
sys.path.insert(0, str(ROOT))
from data.spiking_digits import SpikingDigits
from models.recognition import LNRecognition


def load_checkpoint_model(cfg, path: Path, quantized: bool):
    payload = torch.load(path, map_location="cpu", weights_only=False)
    model = LNRecognition(config=cfg)
    if quantized:
        for i in range(1, 5):
            layer = getattr(model.model, f"conv{i}")
            layer.qlinear = torch.nn.Linear(layer.input_dim, layer.output_dim, bias=True)
    model.load_state_dict(payload["state_dict"], strict=True)
    model.eval()
    return model, payload


@torch.inference_mode()
def evaluate(model, loader, ordered_ids):
    labels, predictions, logits_rows = [], [], []
    loss_sum = 0.0
    confusion = torch.zeros((20, 20), dtype=torch.int64)
    started = time.monotonic()
    for batch in loader:
        logits = model(batch)
        y = batch.y.reshape(-1).to(torch.int64).cpu()
        p = logits.argmax(-1).to(torch.int64).cpu()
        loss_sum += float(torch.nn.functional.cross_entropy(
            logits.cpu(), y, reduction="sum"))
        labels.extend(y.tolist())
        predictions.extend(p.tolist())
        logits_rows.extend(logits.detach().cpu().to(torch.float32).tolist())
        for yi, pi in zip(y.tolist(), p.tolist()):
            confusion[yi, pi] += 1
    if len(labels) != len(ordered_ids):
        raise RuntimeError("evaluation sample count changed")
    return {
        "samples": len(labels), "correct": int(confusion.diag().sum()),
        "accuracy": float(confusion.diag().sum()) / len(labels),
        "mean_cross_entropy": loss_sum / len(labels),
        "predicted_class_counts": torch.bincount(torch.tensor(predictions), minlength=20).tolist(),
        "per_class_correct": confusion.diag().tolist(),
        "per_class_total": confusion.sum(1).tolist(),
        "confusion_matrix_rows_true_columns_predicted": confusion.tolist(),
        "sample_ids": ordered_ids, "labels": labels,
        "predictions": predictions, "logits": logits_rows,
        "elapsed_seconds": time.monotonic() - started,
    }


def main():
    torch.set_num_threads(1)
    torch.set_float32_matmul_precision("highest")
    cfg = dotmap.DotMap(yaml.safe_load(CONFIG.read_text()))
    cfg.train.num_workers = 0
    dm = SpikingDigits(cfg)
    dm.setup("test")
    dm.test_data.files = sorted(dm.test_data.files, key=lambda p: int(Path(p).stem))
    ids = [int(Path(p).stem) for p in dm.test_data.files]
    loader = DataLoader(dm.test_data, batch_size=cfg.train.batch_size, shuffle=False,
                        num_workers=0, collate_fn=dm.collate_fn)
    result = {
        "configuration": str(CONFIG.relative_to(ROOT)),
        "feature_implementation": cfg.graph.feature_implementation,
        "test_samples": len(ids), "batch_size": cfg.train.batch_size,
        "dataset_order": "numeric processed sample ID; same IDs for all checkpoints",
        "stages": [],
    }
    stage_logits = {}
    for name, path, quantized in CHECKPOINTS:
        model, payload = load_checkpoint_model(cfg, path, quantized)
        row = evaluate(model, loader, ids)
        row.update({
            "stage": name, "checkpoint": str(path.relative_to(ROOT)),
            "checkpoint_sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "checkpoint_bytes": path.stat().st_size,
            "epoch": payload.get("epoch"), "global_step": payload.get("global_step"),
            "model_eval": not model.training,
            "quantize_flags": {f"conv{i}": bool(getattr(model.model, f"conv{i}").quantize_mode) for i in range(1, 5)},
        })
        stage_logits[name] = torch.tensor(row["logits"], dtype=torch.float64)
        result["stages"].append(row)
        print(name, row["correct"], "/", row["samples"], row["accuracy"],
              "loss", row["mean_cross_entropy"], "elapsed_s", row["elapsed_seconds"], flush=True)
        del model
    agreements = {}
    for a, b in (("float", "calibrated"), ("calibrated", "quantized_saved"),
                 ("float", "quantized_saved")):
        ra = next(r for r in result["stages"] if r["stage"] == a)
        rb = next(r for r in result["stages"] if r["stage"] == b)
        agreements[f"{a}_vs_{b}"] = {
            "prediction_agreement_count": sum(x == y for x, y in zip(ra["predictions"], rb["predictions"])),
            "prediction_agreement_rate": sum(x == y for x, y in zip(ra["predictions"], rb["predictions"])) / len(ids),
            "max_abs_logit_difference": float((stage_logits[a] - stage_logits[b]).abs().max()),
            "mean_abs_logit_difference": float((stage_logits[a] - stage_logits[b]).abs().mean()),
        }
    result["pairwise_comparisons"] = agreements
    OUT.write_text(json.dumps(result, indent=2) + "\n")
    print("wrote", OUT, flush=True)


if __name__ == "__main__":
    main()
