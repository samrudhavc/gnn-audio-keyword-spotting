# `convolution_tiny_int8` Conv2 OOC run metadata

- Date: 2026-12-27
- Golden functional commit/tag: `46c462ed1dfd25086ad23c46fab61f271ab4cd83` /
  `tiny-absolute-rtl-verified-v1`
- Vivado: 2025.2, build 6299465
- Part: `xczu7ev-ffvc1156-2-e`
- Requested profile: `conv2`
- RTL top: `convolution_tiny_int8`
- RTL dependencies: `HW/src/mnist_pkg.sv`, `HW/src/convolution_tiny_int8.sv`
- Constraint: `HW/synthesis/tiny_absolute_ooc/clock_10ns.xdc` (10 ns clock)
- Threads: 1
- Virtual-memory ceiling: 6 GiB; timeout: 300 s
- Exact runner command:

  ```text
  HW/synthesis/tiny_absolute_ooc/run_ooc.sh convolution_tiny_int8 /tmp/tiny_absolute_ooc_runs/convolution_tiny_int8_conv2_20261227 HW/synthesis/tiny_absolute_ooc/clock_10ns.xdc conv2
  ```

## Confirmed generic values

Vivado elaboration bound these exact values:

| Generic | Conv2 value |
|---|---:|
| `INPUT_FEATURES` | 8 |
| `OUTPUT_FEATURES` | 16 |
| `INPUT_ZERO` | 123 |
| `WEIGHT_ZERO` | 131 |
| `OUTPUT_ZERO` | 147 |
| `INPUT_SCALE_Q32` | 261778656 |
| `MULTIPLIER_Q32` | 62865412 |
| `WEIGHTS_PATH` | `/home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main/HW/mem_tiny/conv_2_weights.mem` |

Conv2 memory SHA256 is
`792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183`, matching
the golden commit. Vivado logged a successful `$readmemh`. The 16×10 matrix is
packed as 16 rows × 2 64-bit words = 32 words: eight feature bytes in the
first word; the second word holds the signed 32-bit bias and two positional
weight bytes at bits 55:48 and 63:56. The exporter’s packing convention agrees
with the RTL indexing.

## Outcome: synthesis did not complete

This was the only Conv2 launch. It did not reach final technology mapping or
report generation, so no final LUT, FF, BRAM, URAM, DSP, timing, hierarchical
utilization, or DRC result is available. Do not treat preliminary synthesis
statistics as final resource counts.

- Elaboration confirmed every parameter and the actual weight file.
- Vivado warned that `context_features_reg` may become 44,800 registers.
- Preliminary weight-ROM mapping listed `weight_words` (32×64) as LUT-based.
- A wide multiplier warning recommended three pipeline levels; none were
  present in the current RTL.
- The preliminary DSP table showed three multiplier/accumulate operator
  shapes; these are not a final DSP count.
- Vivado entered timing optimization and then printed
  `tcmalloc: allocation failed 8192`, followed by abnormal termination and a
  segmentation fault (signal 11).
- Full process elapsed: 3:40.65 (the 300-second timeout did not fire).
- Peak RSS: 5,493,808 KiB; swap operations: 0; shell exit status: 139.
- Vivado phase telemetry reached 4,661 MiB by the end of RTL elaboration and
  4,697 MiB at the end of cross-boundary optimization, then entered timing
  optimization. That phase crashed before completion, so no later phase
  telemetry was emitted. The whole-process RSS peak is higher, but its exact
  phase is not logged.
- The partial log contains 25 warning lines (mostly package parameter
  notices), 0 critical-warning lines, and 0 error lines before the crash.
- Kernel journal inspection for the run interval found no OOM-kill or
  `Killed process` entry. Therefore a kernel OOM kill is not established. The
  RSS peak is below 6 GiB, but RSS is not the address-space size controlled by
  `ulimit -v`; peak virtual size was not recorded. The address-space ceiling
  may have contributed, but available evidence does not establish that it
  was reached. Expansion of context into 44,800 registers likely increased
  netlist and optimization complexity. The 40/72-bit arithmetic and wide
  multipliers also add logic, but evidence does not isolate either as the
  direct cause. The only confirmed terminal failure is the allocator message
  and segmentation fault during timing-optimization processing.

Partial Vivado log, resource-use output, and both helper/main crash reports
are preserved beside this metadata. No identical retry was made.
