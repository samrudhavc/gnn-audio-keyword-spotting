
import yaml
import dotmap
import torch
import lightning as L

from models.recognition import LNRecognition
from data.spiking_digits import SpikingDigits

CHECKPOINTS = [
    "checkpoints/calibrated_gpu/best_model_calibrated_gpu-epoch=00-val_acc=0.8709.ckpt",
    "checkpoints/calibrated_gpu/best_model_calibrated_gpu-epoch=01-val_acc=0.8636.ckpt",
]

def main():

    if not torch.cuda.is_available():
        raise RuntimeError("CUDA GPU unavailable")

    with open("configs/digits.yaml", "r") as f:
        cfg = dotmap.DotMap(yaml.load(f, Loader=yaml.FullLoader))

    dm = SpikingDigits(cfg)
    dm.setup()

    trainer = L.Trainer(
        accelerator="gpu",
        devices=1,
        precision="32-true",
        logger=False,
        enable_checkpointing=False,
    )

    for path in CHECKPOINTS:

        print("\n" + "=" * 70)
        print("EVALUATING:", path)
        print("=" * 70)

        model = LNRecognition.load_from_checkpoint(
            path,
            weights_only=False,
        )

        print("\nCALIBRATED MODEL TEST")
        trainer.test(model, datamodule=dm)

        print("\nQUANTIZED MODEL TEST")

        model.model.quantize()

        trainer.test(model, datamodule=dm)

    print("\nBoth checkpoint evaluations completed.")


if __name__ == "__main__":
    L.seed_everything(42, workers=True)
    main()

