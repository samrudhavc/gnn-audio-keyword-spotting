# Phase 3A.5 — Pipelined INT8 Tiny graph-to-pool integration

Date: 2026-12-29. Vivado 2025.2 GUI-launched XSim. No synthesis was run in this phase.

## Baseline identity and preservation

- Worktree: branch `fedora_tiny_timing_dev`, HEAD `1a6ed2b39145cb7a26ec6261d585148b23fc0cb4`.
- `tiny-absolute-bram-integrated-verified-v1` peels to that BRAM baseline commit.
- `tiny-absolute-rtl-verified-v1` peels to `46c462ed1dfd25086ad23c46fab61f271ab4cd83`.
- The original `fedora_hw_dev` worktree was not used.
- Golden graph/Conv1/pooling RTL, generalized BRAM engine, parameterized context memory, existing BRAM integrated top, weights, checkpoints, and classifier parameters were not modified.
- Phase 3A.4 Conv2/Conv3/Conv4 DCPs and reports remain in the timing optimization experiment; their hashes still match its synthesis summary.

`BASELINE_PROTECTED_SHA256SUMS.txt` and `REFERENCE_FIXTURE_SHA256SUMS.txt` both passed after integration. The pipelined engine SHA-256 remains `72b622582ec595558ca94880c9d2e486ba9464848626e4571b5cbc889ebf2bd2`. New integration source hashes are in `INTEGRATION_SHA256SUMS.txt`.

## Hierarchy and parameters

The isolated `tiny_graph_pool_absolute_pipelined` top connects live transactions:

```text
edges_gen_tiny + feature_gen_tiny_absolute
  -> golden Conv1
  -> pipelined BRAM Conv2
  -> pipelined BRAM Conv3
  -> pipelined BRAM Conv4
  -> unchanged tiny_mean_pool
```

The verification bench instantiates the previously verified BRAM cascade beside the new cascade. Each is scored in transaction order against the same independent fixtures; valid pulses do not need to coincide. Thus each cascade independently matches the integer oracle, and the new cascade matches the verified BRAM result through that common oracle.

| Layer | Feature + position inputs | Outputs | Input / weight / output ZP | Input scale Q32 | Multiplier Q32 | Context |
|---|---:|---:|---:|---:|---:|---:|
| Conv2 | 8 + 2 | 16 | 123 / 131 / 147 | 261778656 | 62865412 | 700 × 64 bits |
| Conv3 | 16 + 2 | 32 | 147 / 114 / 135 | 302987200 | 45890364 | 700 × 128 bits |
| Conv4 | 32 + 2 | 64 | 135 / 119 / 118 | 263328320 | 48936452 | 700 × 256 bits |

The top loads the existing `HW/mem_tiny/conv_{1,2,3,4}_weights.mem` files. Signed arithmetic, positional encoding, accumulation, requantization, rounding, saturation, aggregation, context clearing, and pooling are unchanged.

## Full fixture regression

Both cascades produced all expected stage and pool transactions. Metadata, ordering, stage feature bytes, edge vectors, pooled vectors, error flags, ready/busy complements, and transaction counts were checked. All runs reached `$finish` and reported zero errors.

| Fixture | Samples | Events | Connected edges | Outputs at each Conv stage per cascade | Pool outputs per cascade | Checks | Errors | Simulated cycles |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Directed | 5 | 32 | 220 | 32 | 5 | 47,687 | 0 | 37,643 |
| Randomized | 20 | 4,671 | 19,427 | 4,671 | 20 | 5,061,494 | 0 | 3,872,338 |
| SHD sample 0 | 1 | 11,273 | 159,422 | 11,273 | 1 | 26,149,265 | 0 | 23,296,852 |
| SHD sample 1 | 1 | 9,386 | 136,625 | 9,386 | 1 | 22,254,395 | 0 | 19,879,393 |
| SHD sample 2 | 1 | 10,424 | 138,353 | 10,424 | 1 | 23,056,175 | 0 | 20,418,559 |
| **Total** | **28** | **35,786** | **454,047** | **35,786** | **28** | **76,569,016** | **0** | **67,504,785** |

Byte comparison accounting per cascade/reference path: Conv1 286,288; Conv2 572,576; Conv3 1,145,152; Conv4 2,290,304; pooling 1,792; total 4,296,112. Baseline plus pipelined cascade totals 8,592,224 reference-byte comparisons. The new cascade’s four edge vectors were checked for every event (143,144 event/edge-vector comparisons); the BRAM top exposes and checks its final edge vector. Metadata and ordering were checked at all four stages in both cascades.

Across fixtures the top-level ready traces differed for 5,876,712 cycles, expected from the added pipeline latency and not treated as an error. Each top’s ready/busy complement was checked. Driver acceptance intervals are stimulus-dependent because the fixture driver serializes offers; they are not throughput measurements.

## Latency observations

Latency is from common input acceptance to stage output. Table values are average cycles `BRAM baseline / pipelined`.

| Fixture | Conv1 | Conv2 | Conv3 | Conv4 | Final event to pooled-valid | First event to pooled-valid |
|---|---:|---:|---:|---:|---:|---:|
| Directed | 115 / 115 | 265.00 / 296.50 | 541.00 / 604.00 | 1,069.00 / 1,163.50 | 856.80 / 921.60 | 7,457.40 / 7,522.20 |
| Randomized | 115 / 115 | 221.55 / 242.18 | 410.64 / 451.91 | 764.82 / 826.72 | 683.20 / 729.40 | 193,565.35 / 193,611.55 |
| SHD sample 0 | 115 / 115 | 381.27 / 441.84 | 889.81 / 1,010.95 | 1,882.90 / 2,064.60 | 364 / 376 | 23,296,828 / 23,296,840 |
| SHD sample 1 | 115 / 115 | 387.90 / 450.13 | 909.70 / 1,034.15 | 1,929.30 / 2,115.98 | 364 / 376 | 19,879,369 / 19,879,381 |
| SHD sample 2 | 115 / 115 | 367.36 / 424.45 | 848.08 / 962.26 | 1,785.52 / 1,956.80 | 364 / 376 | 20,418,535 / 20,418,547 |

Per-stage min/max values are in each `results/full_regression/*.simulate.log`. Conv1 latency is unchanged. The pool adds 12 cycles between final Conv4 event and pooled-valid for each single-event SHD sample. These are behavioral cycle measurements, not FPGA timing. A saturated top-level throughput test was not run.

## Flow, reset, and backpressure

The final flow/reset run passed 3,480 checks with zero errors:

- 9 input events accepted; 4 completed through Conv4 in both cascades.
- 5 events intentionally aborted by reset: one during graph processing, one while Conv1 was active, and one with arithmetic token state active in each of Conv2, Conv3, and Conv4.
- 2 pooled results accepted; one further pooled sample was reset while its output was held under backpressure.
- Held-valid stayed asserted for 312 busy cycles and was accepted once the paired common-ready interface became available.
- Idle reset, consecutive samples, repeated-channel use, post-reset recovery, pooled-output stability, and ready/busy complement checks passed.

Both compared DUT inputs are gated by a shared ready condition in this test. An initial testbench version allowed the faster baseline to accept held valid before the pipeline was ready; the driver was corrected to model one external ready/valid handshake. No RTL changed. The pool reset case exercised a completed vector held in `HOLD`; a separate reset during the pool’s `DIVIDE` state was not added.

## Actual RTL pooled captures and host classifier

Actual pipelined RTL pooled vectors are saved as `results/full_regression/sample_{0,1,2}_pipelined_rtl.mem`. All 192 pooled bytes matched the integer and PyTorch pooled references exactly. The unchanged C host classifier was compiled into the ignored local results directory and checked against both stage references.

The host comparison passed 1,470 checks with zero errors at tolerance `1e-4`. Maximum absolute differences: dequantized features `4.77e-9`; FC1/ReLU `2.861e-6`; logits `7.658e-6`. Predictions matched the integer and PyTorch references for all three samples:

| Sample | Label | Prediction | Reference agreement | Correct label |
|---|---:|---:|---|---|
| 0 | 10 | 10 | yes | yes |
| 1 | 11 | 18 | yes | no |
| 2 | 7 | 7 | yes | yes |

This is three-sample agreement, not full-test-set hardware accuracy. The separate software full-test result remains 88.2951%; no full SHD RTL simulation or ZCU104 execution is claimed.

## Simulator resources and limits

Runs used Vivado 2025.2 GUI-launched XSim sequentially. XSim kernel peak memory was about 565 MiB. The Vivado GUI process reached about 10.85 GiB in the largest SHD run; physical memory briefly fell to about 0.5 GiB, while swap use stayed at 3.5/8 GiB. The current setup now uses an empty custom waveform script and `xsim.simulate.log_all_signals false`, so the large reference arrays are not added to future WDBs. The full numerical matrix completed before this waveform-only setting was added; the separate SHD capture rerun also completed. A 32-event directed rerun after the no-wave setting passed 47,687 checks with zero errors and wrote its capture without waveform-array warnings. The direct CLI/batch XSim runtime limitation remains.

## Reproduction

From the timing worktree root with Vivado settings and desktop display access:

```bash
source /opt/Xilinx/2025.2/Vivado/settings64.sh
export TMPDIR="$PWD/HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/tmp"
mkdir -p "$TMPDIR"
exp=HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated
vivado -mode gui -source "$exp/run_pipelined_flow_reset_gui.tcl"
vivado -mode gui -source "$exp/run_pipelined_full_regression_gui.tcl"
python3 "$exp/verify_pipelined_pool_host.py"
```

The full runner executes directed, randomized, and SHD 0–2 sequentially, saving per-fixture logs and captures. `run_pipelined_shd_capture_gui.tcl` refreshes only the three SHD pooled captures. `setup_pipelined_gui.tcl` sets `xsim.elaborate.mt_level off` and clears `xsim.elaborate.xelab.more_options`, so no duplicate threading flag is emitted.

## Limitations

- No synthesis, placement, routing, integrated timing, or FPGA deployment was performed in Phase 3A.5.
- The fixture driver serializes event offers; sustained integrated throughput is unmeasured.
- Reset covered graph processing, active Conv1 and each INT8 pipeline, idle, and pooled-output hold; it did not separately reset during pool `DIVIDE`.
- Five fixtures were RTL-simulated, not the full SHD test set.
- The GUI-launched XSim path remains necessary due the documented direct CLI/batch runtime failure.
