import argparse
import yaml
import dotmap
import torch
import lightning as L

from models.recognition import LNRecognition
from data.spiking_digits import SpikingDigits


CHECKPOINTS = {
    "float": "checkpoints/float_gpu/best_model_float_gpu-epoch=64-val_acc=0.9314.ckpt",
    "calibrated": "checkpoints/calibrated_gpu/best_model_calibrated_gpu-epoch=01-val_acc=0.8636.ckpt",
    "quantized": "checkpoints/calibrated_gpu/best_model_calibrated_gpu-epoch=01-val_acc=0.8636.ckpt",
}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--mode",
        choices=["float", "calibrated", "quantized"],
        required=True,
    )
    args = parser.parse_args()

    checkpoint_path = CHECKPOINTS[args.mode]

    print("Evaluation mode:", args.mode)
    print("Checkpoint:", checkpoint_path)
    print("CUDA available:", torch.cuda.is_available())

    if not torch.cuda.is_available():
        raise RuntimeError("CUDA is unavailable. Check the Docker GPU configuration.")

    with open("configs/digits.yaml", "r") as f:
        cfg = dotmap.DotMap(yaml.load(f, Loader=yaml.FullLoader))

    dm = SpikingDigits(cfg)
    dm.setup()

    model = LNRecognition.load_from_checkpoint(
        checkpoint_path,
        config=cfg,
        weights_only=False,
    )

    if args.mode == "quantized":
        print("Switching model to quantized mode...")
        model.model.quantize()

    model.eval()

    trainer = L.Trainer(
        accelerator="gpu",
        devices=1,
        logger=False,
        enable_checkpointing=False,
        deterministic=True,
    )

    results = trainer.test(model, datamodule=dm, verbose=True)

    print("\nEvaluation results:")
    print(results)


if __name__ == "__main__":
    main()
