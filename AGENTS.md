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
- Quantized software accuracy: 88.2923%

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

## Important numerical requirements

The modified C++ edge generator uses mean relative temporal differences and mean absolute channel differences.

Do not use the unused Python fallback as the numerical reference.

The software model uses custom MyPointNetConv layers, not a conventional GCN.

Inspect the actual software implementation and checkpoint before implementing arithmetic.

Conv1 parameters:

- Input dimension: 4
- Output dimension: 8
- Input zero point: 0
- Weight zero point: 27166
- Output zero point: 123
- Q32 multiplier: 229

Verify feature ordering, positional encoding, self-loops, rounding, saturation, max aggregation and quantized ReLU.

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

Complete Tiny Graph Convolution Layer 1, including neighbour feature storage, message construction, positional encoding, self-loops, quantized MAC, max aggregation and ReLU.

Complete and verify this layer before proceeding to Conv2.
