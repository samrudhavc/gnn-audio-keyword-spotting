# Constrained I/O timing characterization

- RTL top: `vector_multiplication_tiny`; no wrapper added
- Golden RTL commit: `46c462ed1dfd25086ad23c46fab61f271ab4cd83`
- Vivado: 2025.2, build 6299465
- FPGA part: `xczu7ev-ffvc1156-2-e`
- Threads: 1
- Clock: 10.000 ns on `clk`
- Interface assumptions: every non-clock input has 0 ns minimum / 2 ns maximum input delay; every output has 0 ns minimum / 1 ns maximum output delay
- Constraints: `clock_10ns_mac_io_delays.xdc`
- Command: `HW/synthesis/tiny_absolute_ooc/run_ooc.sh vector_multiplication_tiny /tmp/tiny_absolute_ooc_runs/vector_multiplication_tiny_timing_constrained_20261227 HW/synthesis/tiny_absolute_ooc/clock_10ns_mac_io_delays.xdc`
- Synthesis runtime: 52 s; full command wall time: 1:30.71
- Peak RSS: 3,744,924 KiB; swap operations: 0
- Result: zero synthesis errors, zero synthesis warnings, zero critical warnings; report stage has standard OOC clock-source and DRC-coverage warnings
- WNS / TNS: +1.552 ns / 0.000 ns
- Critical path: `weight_matrix[3][1]` → `output_matrix_reg[0]/D`, 6.459 ns, 32 logic levels
- Unconstrained endpoints: 0 (check_timing reports zero missing input delays, output delays, and unconstrained internal endpoints)
- Resource result: 411 LUTs, 411 logic LUTs, 9 FFs, 0 LUTRAM, 0 BRAM, 0 URAM, 4 DSP48E2
- Full temporary output: `/tmp/tiny_absolute_ooc_runs/vector_multiplication_tiny_timing_constrained_20261227/`

This is an assumed interface timing budget, not a measured ZCU104 I/O budget
or a placed-and-routed timing result. The original clock-only OOC reports and
metadata remain in the parent directory and are unchanged.
