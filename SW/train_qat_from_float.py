from pathlib import Path

import torch
import yaml
import dotmap
import lightning as L

from lightning.pytorch.callbacks import ModelCheckpoint, LearningRateMonitor
from lightning.pytorch.loggers import CSVLogger

from models.recognition import LNRecognition
from data.spiking_digits import SpikingDigits


def main():
    # --------------------------------------------------
    # 1. GPU AND REPRODUCIBILITY
    # --------------------------------------------------
    if not torch.cuda.is_available():
        raise RuntimeError("CUDA GPU is not available.")

    L.seed_everything(42, workers=True)
    torch.set_float32_matmul_precision("high")

    print("GPU:", torch.cuda.get_device_name(0))
    print("PyTorch:", torch.__version__)
    print("CUDA:", torch.version.cuda)

    # --------------------------------------------------
    # 2. PATHS
    # --------------------------------------------------
    float_path = Path(
        "checkpoints/local_reference/best_model_float_reference.ckpt"
    )

    calibrated_dir = Path(
        "checkpoints/calibrated_from_local_float"
    )

    quantized_dir = Path(
        "checkpoints/quantized_from_local_float"
    )

    calibrated_dir.mkdir(parents=True, exist_ok=True)
    quantized_dir.mkdir(parents=True, exist_ok=True)

    if not float_path.is_file() or float_path.stat().st_size == 0:
        raise FileNotFoundError(
            f"Reference float checkpoint is missing or empty: {float_path}"
        )

    print("\nReference float checkpoint:", float_path)
    print("Size:", float_path.stat().st_size, "bytes")

    # --------------------------------------------------
    # 3. CONFIGURATION AND DATA
    # --------------------------------------------------
    with open("configs/digits.yaml", "r") as f:
        cfg = dotmap.DotMap(yaml.load(f, Loader=yaml.FullLoader))

    dm = SpikingDigits(cfg)
    dm.setup()

    # --------------------------------------------------
    # 4. LOAD FLOAT MODEL AND ENABLE CALIBRATION
    # --------------------------------------------------
    print("\nLoading reference float model...")

    qat_model = LNRecognition.load_from_checkpoint(
        str(float_path),
        weights_only=False,
    )

    print("\nEnabling calibration mode...")
    qat_model.model.calibrate()

    # --------------------------------------------------
    # 5. TRAIN CALIBRATED / QAT MODEL
    # --------------------------------------------------
    logger = CSVLogger(
        save_dir="training_logs",
        name="qat_from_local_float",
    )

    lr_monitor = LearningRateMonitor(logging_interval="step")

    qat_checkpoint = ModelCheckpoint(
        dirpath=str(calibrated_dir),
        filename="best_model_calibrated-{epoch:02d}-{val_acc:.4f}",
        monitor="val_acc",
        mode="max",
        save_top_k=1,
        save_last=True,
    )

    trainer = L.Trainer(
        accelerator="gpu",
        devices=1,
        max_epochs=20,
        precision="32-true",
        log_every_n_steps=10,
        gradient_clip_val=0.0,
        logger=logger,
        callbacks=[lr_monitor, qat_checkpoint],
        deterministic=False,
        benchmark=True,
    )

    print("\nStarting QAT training for 20 epochs...")
    trainer.fit(qat_model, datamodule=dm)

    best_qat_path = qat_checkpoint.best_model_path

    if not best_qat_path:
        raise RuntimeError("No calibrated checkpoint was saved.")

    print("\nBest calibrated checkpoint:", best_qat_path)

    # --------------------------------------------------
    # 6. EVALUATE CALIBRATED MODEL
    # --------------------------------------------------
    print("\nEvaluating best calibrated model...")

    calibrated_model = LNRecognition.load_from_checkpoint(
        best_qat_path,
        weights_only=False,
    )

    trainer.test(calibrated_model, datamodule=dm)

    # --------------------------------------------------
    # 7. QUANTIZE AND SAVE COMPLETE LIGHTNING MODEL
    # --------------------------------------------------
    print("\nQuantizing calibrated model...")

    calibrated_model.model.quantize()

    print("\nEvaluating quantized model...")
    trainer.test(calibrated_model, datamodule=dm)

    quantized_path = quantized_dir / "best_model_quantized_from_float.ckpt"

    print("\nSaving complete Lightning checkpoint...")
    trainer.save_checkpoint(str(quantized_path))

    print("\nQuantized checkpoint saved:", quantized_path)
    print("Size:", quantized_path.stat().st_size, "bytes")

    print("\nQAT and quantization workflow completed.")


if __name__ == "__main__":
    main()
