# Experimental BRAM-backed Conv2 OOC synthesis metadata

- Run ID: `run_20261228_01`
- Tool: Vivado 2025.2, build 6299465
- Target: `xczu7ev-ffvc1156-2-e`
- Top: `convolution_tiny_int8_bram`
- Golden commit/tag: `46c462ed1dfd25086ad23c46fab61f271ab4cd83` / `tiny-absolute-rtl-verified-v1`
- Constraint: `HW/synthesis/tiny_absolute_ooc/clock_10ns.xdc`, 10.000 ns clock
- Threads: 1 (`set_param general.maxThreads 1`)
- Limits: `ulimit -v 6291456` KiB (6 GiB address-space limit), `timeout ... 300s`
- TMPDIR: this result directory's `tmp/` (repository-local)
- Shell command: `bash HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/run_conv2_bram_synth.sh run_20261228_01`
- Elapsed full command: 2:15.88; `synth_design` reported 93 s
- `/usr/bin/time -v` peak RSS: 3,777,568 KiB; swap operations: 0; exit status: 0
- Vivado `synth_design` peak PSS: 3,547.843 MB; peak VSS: 5,799.973 MB. Whole-process peak VSS was not recorded by `/usr/bin/time`.
- Final status: synthesis completed; 0 synthesis errors, 0 critical warnings. The synthesis summary reports 24 warnings, mainly package parameters treated as localparams. Timing report/DRC add OOC warnings for unset `HD.CLK_SRC` and incomplete connectivity-based DRC coverage.

## Exact Conv2 configuration and files

- Prior-layer feature count: 8
- Position feature count: 2; message dimensions: 10
- Output features: 16
- Input / weight / output zero points: 123 / 131 / 147
- Input Q32 scale: 261778656
- Requantization Q32 multiplier: 62865412
- Context payload: 700 × 64 = 44,800 bits; validity: 700 bits
- Weight file: `HW/mem_tiny/conv_2_weights.mem`
- Weight SHA256: `792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183`
- Experimental context RTL SHA256: `71b00bd7e88f498941fe9a692bbb90ffb46f73fe649356f2ad45d54f44638d09`
- Experimental Conv2 RTL SHA256: `fb7619f1afc5eee550d55c0e721ed04a50098684e7e0c69d8fdc8115588f3467`
- Golden shared INT8 engine SHA256: `b919abff07c94daacac85eddacbd8a984435ec58c6139cf2a294991ad3c16f81`
- Golden Conv2 wrapper SHA256: `a9cbc186dd8b13c56a7a976a5787e955624c3c808ee68bb010edaba6e33205a5`

Vivado bound all numeric parameters to the requested values and logged successful `$readmemh` of the golden Conv2 memory. The payload memory was not reset and was not expanded into registers.

The run's first version of `synth_conv2_bram.tcl` also read the unchanged
golden `convolution_tiny_int8.sv` source, although the experimental top does
not instantiate it. The final hierarchy report contains only
`convolution_tiny_int8_bram` and `context_mem`, so the extra source contributed
no synthesized cells. The Tcl script has since been corrected to read only
the package, context-memory module, and experimental top. The successful run
was not repeated.

## Reports

`utilization.rpt`, `utilization_hierarchical.rpt`, `ram_utilization.rpt`, `timing_summary.rpt`, `critical_paths.rpt`, `logic_levels.rpt`, `drc.rpt`, `vivado.log`, `resource_usage.txt`, and `run_environment.txt` are the preserved report set. No DCP or bitstream was created.
