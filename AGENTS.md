# FPGA-Based Real-Time Speech Processing Using Graph Neural Networks

## Project objective

Implement and verify a quantized event-based GCNN accelerator on FPGA. Complete the Tiny architecture first, followed by Base and PL-head variants.

## Environment

- OS: Fedora Linux
- FPGA: Xilinx ZCU104
- Device: xczu7ev-ffvc1156-2-e
- Vivado: 2025.2
- Python environment: .gcnn-audio-env
- Hardware development branch: fedora_hw_dev
- Software training branch: hpc_remote_dev
- Software directory: SW/
- Hardware directory: HW/

## Tiny model

- Dataset: SHD, 20 classes
- Input channels: 700
- Graph temporal radius: 20000 microseconds
- Graph channel radius: 100
- Channel skip: 10
- Maximum candidate neighbours: 21
- Convolution channels: [8, 16, 32, 64]
- Convolution input precision: [16, 8, 8, 8]
- Convolution output precision: 8 bits
- Aggregation: max
- Global pooling: mean
- Classifier: 64 → 64 → 20
- Tracked Tiny quantized checkpoint accuracy with the recovered historical absolute graph features: 88.2951% on all 2,264 SHD test samples (1,999 correct). The newer relative graph features give 7.0671% for this checkpoint and are not the trained representation. The earlier 88.2923% claim is not substantiated; see `HW/verification/tiny_pool/CHECKPOINT_PROVENANCE_INVESTIGATION.md` and `ABSOLUTE_FEATURE_RECOVERY_REPORT.md`.

Checkpoint:
SW/checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt

## Verified hardware

- Standalone Tiny Conv1 MAC: 48 reference outputs passed.
- Standalone edge generator: 51 checks passed.
- Integrated graph generator: 182 checks passed.
- Random graph verification: 4671 events, 19427 edges, 126120 checks, zero errors.
- Real SHD verification: 11273 events, 159422 edges, 304374 checks, zero errors.
- Graph generator latency: 70 cycles at a simulated 100 MHz.

Preserve the verified graph generator modules.

## Numerical representation and implementation status

The tracked Tiny checkpoints were trained with historical **absolute** graph
node features: rounded means of connected-neighbor timestamps and channels,
normalized by the full time window and channel count. The newer relative graph
feature representation does not reproduce checkpoint behavior. Keep both
representations available; use
`SW/configs/digits_tiny_aug_absolute.yaml` and the isolated
`absolute_cpp_53279b9` backend when reproducing the recovered checkpoint
accuracy. Do not use the unused Python graph fallback as a numerical reference.

Conv1 message inputs still contain the existing relative positional features
in addition to the two source-node graph features. The Tiny model uses custom
`MyPointNetConv` layers, not a conventional GCN. Preserve the verified
relative-feature RTL baseline and its fixtures. The isolated absolute-feature
RTL path is in `HW/src/*_absolute.sv` and its detailed results and caveats are
in `HW/verification/tiny_pool/ABSOLUTE_FEATURE_RECOVERY_REPORT.md`.

Conv1 parameters remain: input dimension 4, output dimension 8, input zero
point 0, weight zero point 27166, output zero point 123, and Q32 multiplier
229. Verify feature ordering, positional encoding, one explicit self-loop,
rounding, saturation, max aggregation, quantized ReLU, and sample-boundary
context clearing against the checkpoint-derived integer reference.

## Current verified Tiny state

- Absolute-feature software test accuracy on all 2,264 SHD test samples:
  float 87.8975%, calibrated 88.3834%, saved quantized 88.2951%, and
  hardware-aligned integer 88.2951%; integer/PyTorch prediction agreement is
  2,264/2,264.
- Absolute graph-to-pool RTL simulation: 4,546,955 checks over directed,
  20 randomized samples, and three real SHD samples, with zero mismatches.
- Absolute graph edge-slot scoreboard: 966,232 checks across the same directed,
  randomized, and three SHD fixtures; all 21 edge slots per event, absolute
  features, boundaries, and ready/busy behavior passed with zero errors.
- Cumulative checks across the absolute-feature verification suites: 5,514,662,
  zero errors.
- Standalone absolute feature: 49 checks, zero errors. Active reset and
  backpressure: 148 checks, zero errors. RTL pooled outputs through the host C
  classifier: 1,278 checks, zero errors; maximum logit difference 7.6571e-6.
- Direct CLI and Vivado batch XSim runtime has a native failure documented in
  the recovery report. Vivado 2025.2 GUI project XSim is the verified path.
- These are behavioral results. No full-test RTL simulation, synthesis,
  timing closure, or ZCU104 deployment is claimed.

## Development rules

1. Inspect existing files before making changes.
2. Preserve verified RTL and testbenches.
3. Prefer new Tiny-specific modules over modifying Base modules.
4. Generate numerical references using the trained checkpoint.
5. Run Vivado XSim behavioral simulations locally.
6. Compare RTL outputs against software outputs.
7. Investigate mismatches instead of changing expected values to make tests pass.
8. Record commands, test counts, errors and limitations.
9. Do not retrain models without explicit approval.
10. Do not delete datasets, checkpoints or existing files.
11. Do not install packages or modify system configuration without approval.
12. Do not commit, push or change branches without approval.
13. Never use git add . indiscriminately.
14. Do not claim FPGA timing closure or physical hardware performance based solely on behavioral simulation.

## Current implementation target

Preserve the verified Tiny graph and four-convolution baseline and keep
generated verification artifacts reproducible. Do not start Base, pooling/
classifier hardware, or physical deployment work without an explicit task. Do
not alter verified convolution arithmetic to chase floating-point artifacts.
