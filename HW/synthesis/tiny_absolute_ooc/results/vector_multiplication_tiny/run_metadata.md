# `vector_multiplication_tiny` OOC synthesis provenance

- Golden RTL commit: `46c462ed1dfd25086ad23c46fab61f271ab4cd83`
- Tag: `tiny-absolute-rtl-verified-v1`
- Date: 2026-12-27
- Vivado: 2025.2, build 6299465
- FPGA part: `xczu7ev-ffvc1156-2-e`
- Constraint: `clock_10ns.xdc`, 10.000 ns clock on `clk`
- Threads: 1 (`set_param general.maxThreads 1`)
- Actual Conv1 parameters: `INPUT_DIM=4`, `PRECISION_IN=16`, `PRECISION_WEIGHT=16`, `PRECISION_OUT=8`, `MULTIPLIER=229`, `ZERO_POINT=123`; Conv1 does not override the RTL defaults
- Command: `HW/synthesis/tiny_absolute_ooc/run_ooc.sh vector_multiplication_tiny`
- Tcl command: `synth_design -top vector_multiplication_tiny -part xczu7ev-ffvc1156-2-e -mode out_of_context -flatten_hierarchy rebuilt`
- Runtime: 50 s for synthesis; 1:28.87 total command wall time
- Peak RSS: 3,726,916 KiB; swap operations: 0
- Result: `synth_design` completed with zero errors, zero warnings, and zero critical warnings
- Report-stage warnings: missing OOC `HD.CLK_SRC` location and incomplete OOC connectivity DRC coverage
- Timing caveat: no constrained setup path; input-to-register path has no input delay
- Full temporary output: `/tmp/tiny_absolute_ooc_runs/vector_multiplication_tiny_20261227_163111/`

Persistent files in this directory are the utilization, timing, RAM, and DRC
reports, `/usr/bin/time -v` output, and the Vivado synthesis log. No generated
project cache, checkpoint, or netlist is retained here.
