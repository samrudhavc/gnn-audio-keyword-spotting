import argparse
from pathlib import Path

import torch
import yaml
import dotmap
import lightning as L

from models.recognition import LNRecognition
from data.spiking_digits import SpikingDigits


def load_checkpoint_file(path):
    """Load a Lightning checkpoint without changing the original file."""
    path = Path(path)

    if not path.is_file():
        raise FileNotFoundError(f"Checkpoint not found: {path}")

    return torch.load(
        path,
        map_location="cpu",
        weights_only=False,
    )


def load_normal_model(checkpoint_path, cfg):
    """Load a normal float or calibrated Lightning checkpoint."""
    model = LNRecognition.load_from_checkpoint(
        str(checkpoint_path),
        config=cfg,
        map_location="cpu",
        weights_only=False,
    )
    return model


def load_saved_quantized_model(
    quantized_checkpoint_path,
    calibration_checkpoint_path,
    cfg,
):
    """
    Reconstruct the quantized architecture using the calibrated checkpoint,
    then load the saved quantized weights and quantization parameters.
    """

    print("\nLoading calibrated checkpoint to construct the model...")

    model = LNRecognition(config=cfg)

    calibrated_checkpoint = load_checkpoint_file(
        calibration_checkpoint_path
    )

    model.load_state_dict(
        calibrated_checkpoint["state_dict"],
        strict=True,
    )

    print("Calibrated weights loaded successfully.")

    print("\nConstructing quantized layers...")

    model.model.quantize()

    print("Quantized architecture constructed.")

    print("\nLoading saved quantized checkpoint...")

    quantized_checkpoint = load_checkpoint_file(
        quantized_checkpoint_path
    )

    incompatible = model.load_state_dict(
        quantized_checkpoint["state_dict"],
        strict=True,
    )

    print("Saved quantized state loaded successfully.")
    print(f"Missing keys     : {incompatible.missing_keys}")
    print(f"Unexpected keys  : {incompatible.unexpected_keys}")

    return model


def main():

    parser = argparse.ArgumentParser(
        description="Evaluate float, calibrated, or quantized GNN checkpoints."
    )

    parser.add_argument(
        "--checkpoint",
        required=True,
        help="Checkpoint to evaluate.",
    )

    parser.add_argument(
        "--mode",
        required=True,
        choices=[
            "float",
            "calibrated",
            "quantized",
            "quantize-calibrated",
        ],
        help=(
            "float: evaluate float checkpoint; "
            "calibrated: evaluate calibrated checkpoint; "
            "quantized: load and evaluate an already-quantized checkpoint; "
            "quantize-calibrated: quantize a calibrated checkpoint before evaluation."
        ),
    )

    parser.add_argument(
        "--calibration-checkpoint",
        default=None,
        help=(
            "Calibrated checkpoint used to construct the quantized architecture. "
            "Required when mode=quantized."
        ),
    )

    args = parser.parse_args()

    checkpoint_path = Path(args.checkpoint)

    print("\n========== CHECKPOINT INFORMATION ==========")

    if not checkpoint_path.is_file():
        raise FileNotFoundError(
            f"Checkpoint not found: {checkpoint_path}"
        )

    print(f"Checkpoint : {checkpoint_path}")
    print(f"Size       : {checkpoint_path.stat().st_size:,} bytes")
    print(f"Mode       : {args.mode}")
    print(f"CUDA       : {torch.cuda.is_available()}")

    if torch.cuda.is_available():
        print(f"GPU        : {torch.cuda.get_device_name(0)}")

    if args.mode == "quantized" and not args.calibration_checkpoint:
        parser.error(
            "--calibration-checkpoint is required for quantized mode."
        )

    # Load configuration.
    config_path = Path("configs/digits.yaml")

    with config_path.open("r") as file:
        cfg = dotmap.DotMap(yaml.safe_load(file))

    # Prepare dataset.
    print("\n========== DATASET SETUP ==========")

    dm = SpikingDigits(cfg)
    dm.setup()

    # Load model.
    print("\n========== MODEL LOADING ==========")

    if args.mode == "quantized":

        model = load_saved_quantized_model(
            quantized_checkpoint_path=checkpoint_path,
            calibration_checkpoint_path=args.calibration_checkpoint,
            cfg=cfg,
        )

    else:

        model = load_normal_model(
            checkpoint_path,
            cfg,
        )

        if args.mode == "quantize-calibrated":
            print("\nApplying quantization to calibrated checkpoint...")
            model.model.quantize()

        else:
            print("\nNo quantization operation requested.")

    model.eval()

    # Evaluate.
    print("\n========== TEST EVALUATION ==========")

    trainer = L.Trainer(
        accelerator="gpu" if torch.cuda.is_available() else "cpu",
        devices=1,
        logger=False,
        enable_checkpointing=False,
        deterministic=True,
    )

    results = trainer.test(
        model,
        datamodule=dm,
        verbose=True,
    )

    print("\n========== EVALUATION COMPLETED ==========")
    print(f"Checkpoint : {checkpoint_path}")
    print(f"Mode       : {args.mode}")
    print(f"Results    : {results}")


if __name__ == "__main__":
    main()
