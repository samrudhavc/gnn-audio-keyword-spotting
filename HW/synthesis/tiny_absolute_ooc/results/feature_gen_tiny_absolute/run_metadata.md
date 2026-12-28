# `feature_gen_tiny_absolute` OOC synthesis provenance

- Golden RTL commit: `46c462ed1dfd25086ad23c46fab61f271ab4cd83`
- Tag: `tiny-absolute-rtl-verified-v1`
- Date: 2026-12-27
- Vivado: 2025.2, build 6299465
- FPGA part: `xczu7ev-ffvc1156-2-e`
- Constraint: `clock_10ns.xdc`, 10.000 ns clock on `clk`
- Threads: 1 (`set_param general.maxThreads 1`)
- Command: `HW/synthesis/tiny_absolute_ooc/run_ooc.sh feature_gen_tiny_absolute`
- Tcl command: `synth_design -top feature_gen_tiny_absolute -part xczu7ev-ffvc1156-2-e -mode out_of_context -flatten_hierarchy rebuilt`
- Runtime: 82 s for synthesis; 2:01.94 total command wall time
- Peak RSS: 3,814,360 KiB; swap operations: 0
- Result: synthesis completed, zero synthesis errors and zero critical warnings
- Full temporary output: `/tmp/tiny_absolute_ooc_runs/feature_gen_tiny_absolute_20261227_161106/`

Persistent files in this directory are the utilization, timing, RAM, and DRC
reports, `/usr/bin/time -v` output, and the Vivado synthesis log. No generated
project cache, checkpoint, or netlist is retained here.
