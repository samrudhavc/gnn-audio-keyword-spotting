import os
import glob
import yaml
import dotmap
import lightning as L
import torch
import multiprocessing as mp

from pathlib import Path
from lightning.pytorch.loggers import CSVLogger
from lightning.pytorch.callbacks import ModelCheckpoint, LearningRateMonitor

from models.recognition import LNRecognition
from data.spiking_digits import SpikingDigits


# Existing best float checkpoint from the completed float-training run.
# Override this path with FLOAT_CHECKPOINT=/path/to/checkpoint.ckpt if needed.
FLOAT_CHECKPOINT = os.environ.get(
    "FLOAT_CHECKPOINT",
    "checkpoints/float_gpu/best_model_float_gpu-epoch=81-val_acc=0.9375.ckpt",
)

CALIBRATED_DIR = Path("checkpoints/calibrated_gpu")
CALIBRATED_LAST = CALIBRATED_DIR / "last.ckpt"


def make_trainer(logger, callbacks, max_epochs):
    return L.Trainer(
        accelerator="gpu",
        devices=1,
        max_epochs=max_epochs,
        precision="32-true",
        log_every_n_steps=10,
        gradient_clip_val=0.0,
        logger=logger,
        callbacks=callbacks,
        deterministic=False,
        benchmark=True,
    )


def main():
    # --------------------------------------------------
    # GPU CHECK
    # --------------------------------------------------
    if not torch.cuda.is_available():
        raise RuntimeError(
            "CUDA GPU is not available. Check the Docker GPU configuration."
        )

    print("\nGPU:", torch.cuda.get_device_name(0))
    print("CUDA version:", torch.version.cuda)
    print("PyTorch version:", torch.__version__)
    torch.set_float32_matmul_precision("high")

    # --------------------------------------------------
    # CONFIGURATION AND DATA
    # --------------------------------------------------
    with open("configs/digits.yaml", "r") as f:
        cfg = dotmap.DotMap(yaml.load(f, Loader=yaml.FullLoader))

    dm = SpikingDigits(cfg)
    dm.setup()

    # --------------------------------------------------
    # LOGGING
    # --------------------------------------------------
    local_logger = CSVLogger(
        save_dir="training_logs",
        name="shd_calibrated_gpu",
    )
    lr_monitor = LearningRateMonitor(logging_interval="step")

    # ==================================================
    # 1. LOAD FLOAT MODEL AND CREATE CALIBRATED MODEL
    # ==================================================
    print("\n" + "#" * 80)
    print("CREATING CALIBRATED / QAT MODEL FROM EXISTING FLOAT CHECKPOINT")
    print("#" * 80)

    float_checkpoint_path = Path(FLOAT_CHECKPOINT)
    if not float_checkpoint_path.is_file():
        raise FileNotFoundError(
            f"Float checkpoint not found: {float_checkpoint_path}\n"
            "Set FLOAT_CHECKPOINT to the correct best float checkpoint path."
        )

    print("Loading float checkpoint:", float_checkpoint_path)

    qat_model = LNRecognition.load_from_checkpoint(
        str(float_checkpoint_path),
        weights_only=False,
    )

    # Apply the repository's calibration procedure before QAT training.
    qat_model.model.calibrate()

    # ==================================================
    # 2. CALIBRATED / QAT TRAINING (RESUME IF POSSIBLE)
    # ==================================================
    print("\n" + "#" * 80)
    print("TRAINING CALIBRATED / QAT MODEL ON GPU")
    print("#" * 80)

    CALIBRATED_DIR.mkdir(parents=True, exist_ok=True)

    qat_checkpoint = ModelCheckpoint(
        dirpath=str(CALIBRATED_DIR),
        filename="best_model_calibrated_gpu-{epoch:02d}-{val_acc:.4f}",
        monitor="val_acc",
        mode="max",
        save_top_k=1,
        save_last=True,
    )

    qat_trainer = make_trainer(
        logger=local_logger,
        callbacks=[lr_monitor, qat_checkpoint],
        max_epochs=20,
    )

    resume_path = str(CALIBRATED_LAST) if CALIBRATED_LAST.is_file() else None

    if resume_path:
        print("Resuming calibrated/QAT training from:", resume_path)
    else:
        print("No last calibrated checkpoint found.")
        print("Starting calibrated/QAT training from the calibrated float model.")

    qat_trainer.fit(
        qat_model,
        datamodule=dm,
        ckpt_path=resume_path,
    )

    best_qat_path = qat_checkpoint.best_model_path

    # If callback state did not provide a best path, locate the saved best
    # checkpoint in this run's calibrated checkpoint directory.
    if not best_qat_path or not Path(best_qat_path).is_file():
        candidates = glob.glob(
            str(CALIBRATED_DIR / "best_model_calibrated_gpu-*.ckpt")
        )
        if candidates:
            best_qat_path = max(candidates, key=os.path.getmtime)

    if not best_qat_path or not Path(best_qat_path).is_file():
        raise RuntimeError(
            "No best calibrated checkpoint was found after QAT training."
        )

    print("\nBest calibrated checkpoint:", best_qat_path)

    # ==================================================
    # 3. EVALUATE BEST CALIBRATED MODEL
    # ==================================================
    print("\n" + "#" * 80)
    print("TESTING BEST CALIBRATED / QAT MODEL")
    print("#" * 80)

    best_qat_model = LNRecognition.load_from_checkpoint(
        best_qat_path,
        weights_only=False,
    )
    qat_trainer.test(best_qat_model, datamodule=dm)

    # ==================================================
    # 4. QUANTIZED MODEL EVALUATION
    # ==================================================
    print("\n" + "#" * 80)
    print("QUANTIZED MODEL EVALUATION")
    print("#" * 80)

    best_qat_model.model.quantize()
    qat_trainer.test(best_qat_model, datamodule=dm)

    print("\nCalibration, QAT training, and evaluation completed.")


if __name__ == "__main__":
    mp.set_start_method("spawn", force=True)
    L.seed_everything(42, workers=True)
    main()
