# Experimental complete Tiny BRAM-backed integration

This isolated experiment substitutes the parameterized synchronous BRAM
context engine for golden Conv2–Conv4 while retaining the absolute graph
generator, Conv1, pooling, quantization, weights, and numerical behavior.
`tiny_graph_pool_absolute_bram.sv` is the experimental top. Golden RTL and
the specialized BRAM Conv2 experiment are untouched.

## Verification

- `INTEGRATION_SUMMARY.md`: Phase 2M directed and reset/flow baseline.
- `FULL_REGRESSION_SUMMARY.md`: Phase 2N full matrix, latencies, counts,
  parameter/source hashes, actual pooled-vector captures, host classifier
  results, and limitations.
- `logs/`: per-fixture XSim results and Vivado GUI journals/logs.
- `actual_pooled/`: actual BRAM-cascade output vectors for SHD samples 0–2.
- `actual_pooled_host_classifier.json`: host classifier comparison report.
- `INTEGRATED_SYNTHESIS_SUMMARY.md`: single complete-top OOC attempt and its
  measured utilization, BRAM mapping, timeout/report limitations, and
  standalone comparison.
- `run_integrated_ooc.sh`, `synth_integrated_ooc.tcl`: bounded isolated
  synthesis runner and source/parameter setup.

## GUI XSim

Open the isolated project at `gui_project/tiny_absolute_bram_integrated.xpr`
in Vivado 2025.2. In the Tcl console, from the repository root:

```tcl
set root [file normalize .]
set launch 0
source $root/HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/setup_integrated_gui.tcl
tiny_bram_configure_fixture random 4671 20 $root/HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/actual_pooled/random_bram_rtl.mem
launch_simulation -mode behavioral
run all
close_sim
```

After the randomized fixture passes, source
`run_shd_resume_gui.tcl` to run the three SHD fixtures sequentially. It saves
separate fixture logs and captures. `xsim.elaborate.mt_level off` is set by
the setup script; no extra `--mt` is appended. Use the GUI-launched runtime:
the direct CLI/batch XSim native Tcl failure remains documented.

The Phase 2N regression is behavioral only and does not establish board
operation or full SHD hardware classification accuracy. Integrated OOC
synthesis is documented separately below.

To reproduce the host classifier check after building the project-local
binary:

```bash
mkdir -p HW/verification/tiny_pool/build
gcc -std=c11 -O2 -ffp-contract=off -Wall -Wextra -Werror \
  SW/ps_classifier/tiny_classifier.c SW/ps_classifier/tiny_classifier_host.c \
  -lm -o HW/verification/tiny_pool/build/tiny_classifier_host
python3 HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/verify_bram_pool_host.py
```

The checker reads the three captured experimental pooled vectors and
`HW/verification/tiny_absolute_pool/classifier_reference.json`, then writes
`actual_pooled_host_classifier.json`. The source C implementation and
parameter header are already tracked under `SW/ps_classifier/`.

## Integrated OOC synthesis and timing recovery

The original run at `results/synthesis/run_20261228_204702/` completed
`synth_design`, but the 300-second wrapper timed out during timing report
generation. It had no saved post-synthesis DCP, so the timing could not be
recovered from that run. One controlled repeat saved a DCP, followed by
separate report-only Vivado sessions. Full results, timing paths, constraints,
DRC, hashes, resource telemetry, and commands are in
`INTEGRATED_TIMING_RECOVERY_SUMMARY.md` and
`results/synthesis/recovery_20261228_210512/`.

The repeat measured 31,961 LUTs, 12,919 FFs, 14 RAMB36E2, one RAMB18E2, and
43 DSP48E2. All three generalized context memories remained BRAM-backed. At
the 10 ns synthesis clock, WNS is -16.042 ns and TNS is -28,759.766 ns, with
2,445 failing setup endpoints. DRC reported 127 DSP pipelining warnings and
no DRC errors. This is pre-route OOC timing, not timing closure or a board
readiness result.
