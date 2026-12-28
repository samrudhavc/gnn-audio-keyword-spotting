# `convolution_tiny_conv1` OOC run metadata

- Date: 2026-12-27
- Golden functional commit: `46c462ed1dfd25086ad23c46fab61f271ab4cd83`
- Golden tag: `tiny-absolute-rtl-verified-v1`
- Vivado: 2025.2, build 6299465
- Part: `xczu7ev-ffvc1156-2-e`
- Synthesis mode: out of context, rebuilt hierarchy
- Threads: 1 (`general.maxThreads 1`)
- XDC: `HW/synthesis/tiny_absolute_ooc/clock_10ns.xdc`, 10 ns clock
- Memory ceiling: 6 GiB virtual address space
- Timeout: 300 s; neither limit was reached
- RTL inputs, in compile order: `HW/src/mnist_pkg.sv`,
  `HW/src/vector_multiplication_tiny.sv`,
  `HW/src/convolution_tiny_conv1.sv`
- Top generic: `WEIGHTS_PATH="/home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main/HW/mem_tiny/conv_1_weights.mem"`
- Weight SHA256: `97a4408eef2cd89f61a731dde14533833aca2c997016d8bf96357e3b7d1ffb69`
- Weight hash matched golden commit: yes
- Vivado confirmed `$readmemh` loaded the selected file: yes
- Exact runner invocation:

  ```text
  HW/synthesis/tiny_absolute_ooc/run_ooc.sh convolution_tiny_conv1 /tmp/tiny_absolute_ooc_runs/convolution_tiny_conv1_20261227
  ```

- `synth_design` elapsed: 126 s
- Whole process elapsed: 2:50.04
- Peak RSS: 3,865,948 KiB
- Swap operations: 0
- Shell exit status: 0
- Synthesis diagnostics: 24 warnings, 0 critical warnings, 0 errors
- DRC: 96 checks; DSP pipeline advisories DPIP-2/DPOP-3/DPOP-4, 32 each;
  OOC connectivity checks incomplete

## Measured result

| LUT | Logic LUT | LUTRAM LUT | FF | BRAM36/18 | URAM | DSP48E2 |
|---:|---:|---:|---:|---:|---:|---:|
| 6650 | 6210 | 440 | 1726 | 0/0 | 0 | 32 |

- WNS: -5.157 ns
- TNS: -615.197 ns
- Failing setup endpoints: 128 / 5,811
- Unconstrained internal endpoints: 0
- Top-level inputs lacking input delay: 422
- Top-level outputs lacking output delay: 455
- Worst path: `slot_reg[4]/C` → `macs[0].mac/output_matrix_reg[0]/D`
- Worst path delay: 15.138 ns (logic 6.443 ns, route estimate 8.695 ns)
- Worst path logic levels: 69
- Inferred context: two 700×16 arrays mapped to distributed RAM; preliminary
  mapping lists 33 RAM64M8 per array, while final cell usage reports 55
  RAM64M8 total (440 LUTRAM LUTs) after optimization
- Inferred weight ROM: none; initialized weights were consumed as constants
- MAC hierarchy: eight instances, four DSP48E2 each (32 total)
- CARRY8 count: 496

The timing result is an OOC synthesis estimate with a 10 ns clock only. The
422 missing input delays and 455 missing output delays mean external I/O
paths are not budgeted. The report explicitly says timing constraints are
not met. No placement, routing, board interface constraints, or timing
closure is claimed.

The essential Vivado reports and log are copied beside this file. Full
generated project/cache files remain in `/tmp` and are not part of the
preserved result set.
