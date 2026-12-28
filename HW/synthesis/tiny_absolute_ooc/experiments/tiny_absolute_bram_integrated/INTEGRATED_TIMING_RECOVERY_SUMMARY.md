# Integrated timing and DRC recovery

## Result

The previous run directory `results/synthesis/run_20261228_204702/` had no
post-synthesis checkpoint. Its Tcl log ended while `report_timing_summary`
was updating timing parameters, after `synth_design` had completed. The
recovery therefore repeated synthesis once, saved a checkpoint immediately
after synthesis, and generated timing/DRC reports in separate Vivado sessions.
The previous directory was left unchanged.

The persistent recovery directory is
`results/synthesis/recovery_20261228_210512/`. Its synthesized design is
`tiny_graph_pool_absolute_bram_synth.dcp` (9.5 MiB, SHA-256
`9ee78128a023a080312c86a68f4b704fc8ceed6a302a7cfb53eb0a22ae9a1b26`).
Synthesis and both report-only sessions exited successfully under the
600-second limit. No functional RTL, weights, checkpoints, or classifier
parameters were changed.

## Exact configuration and safeguards

- Branch / golden baseline: `fedora_hw_dev`, commit
  `46c462ed1dfd25086ad23c46fab61f271ab4cd83`, tag
  `tiny-absolute-rtl-verified-v1`.
- Vivado 2025.2, build 6299465; target `xczu7ev-ffvc1156-2-e`.
- Top: `tiny_graph_pool_absolute_bram`; 10.000 ns clock on `clk`.
- One Vivado process at a time, one synthesis thread, 6 GiB virtual-address
  ceiling, 600-second per-session timeout, and run-local repository `TMPDIR`.
- Synthesis preflight: 11,397,216 KiB available RAM, 8,337,420 KiB free swap,
  54,703,256 KiB repository free space; no Vivado/XSim process was active.
  Btrfs did not expose inode counters (`df -Pi` returned zero counters).
- Report-only and Conv1-core report sessions each repeated a fresh preflight;
  their records are `report_preflight.txt` and `conv1_preflight.txt`.
- The XDC has a clock only. No arbitrary top-level I/O delays were added.

The synthesis command was `run_integrated_recovery.sh synth
<run-directory>`, which launched Vivado batch mode with
`synth_integrated_checkpoint.tcl` under `ulimit -v 6291456` and a 600-second
timeout. The report command was `run_integrated_recovery.sh report
<run-directory>`; the targeted Conv1 query used
`run_integrated_recovery.sh conv1 <run-directory>`. Both report sessions
opened the saved DCP and did not run synthesis.

The underlying synthesis invocation was:

```bash
ulimit -v 6291456
timeout --signal=TERM --kill-after=30s 600s vivado -mode batch -nojournal -nolog \
  -source synth_integrated_checkpoint.tcl -tclargs <absolute-run-directory>
```

The synthesis session took 4:56.85 wall time; Vivado reported 274 seconds for
`synth_design`. `/usr/bin/time -v` recorded 3,593,284 KiB peak RSS and no
process swap operations. Vivado telemetry reported 4,298.914 MB synthesis
peak and 10,793.559 MB overall VSS. The host-global swap counters increased
by 48 pages in and 1,589 pages out from the synthesis preflight. The
report-only run recorded 84 additional pages in; the Conv1 report session
recorded no additional pages in or out. These are host-global counters, not
per-process attribution. Synthesis logged 30 warnings, zero critical warnings
and zero errors. Report-only sessions took 1:27.90 and 0:44.57, with peak RSS of
3,771,380 KiB and 3,716,624 KiB respectively; both exited 0.

## Timing results (synthesized, pre-route)

| Metric | Result |
|---|---:|
| Clock period | 10.000 ns |
| WNS | -16.042 ns |
| TNS | -28,759.766 ns |
| Setup failing endpoints | 2,445 / 30,807 |
| Unconstrained internal endpoints | 0 |
| Worst hold slack / total hold violation | +0.051 ns / 0 ns |
| Hold failing endpoints | 0 |
| Worst setup data path | 25.937 ns |
| Logic / estimated route portion | 10.306 ns / 15.631 ns |
| Logic levels | 128 |
| Clock skew / uncertainty | -0.009 ns / 0.035 ns |

The worst setup path is within Conv4, from
`conv4_stage/slot_reg[4]/C` to
`conv4_stage/maxima_reg[24][0]/CE`. The data path includes the serial wide
integer arithmetic and max-update cone. The path report is a synthesis
estimate with unplaced routing estimates; it is not routed timing.

Representative hierarchy queries from this integrated checkpoint:

| Scoped path query | Worst slack | Data path | Logic / route | Levels | Representative path |
|---|---:|---:|---:|---:|---|
| Absolute graph feature | -8.131 ns | 17.812 ns | 3.147 / 14.665 ns | 77 | `num_edges_reg[2]` to Q16 quantization DSP input |
| Graph edge generator | +7.248 ns | 2.733 ns | 1.013 / 1.720 ns | 10 | Edge context scan/control |
| Conv1 core | -5.078 ns | 15.059 ns | 6.403 / 8.656 ns | 68 | `slot_reg[4]` to MAC `output_matrix_reg[0]/D` |
| Conv2 | -8.405 ns | 18.300 ns | 7.653 / 10.647 ns | 87 | `edges_reg_reg[3][dt][0]` to `maxima_reg[10][0]/CE` |
| Conv3 | -12.133 ns | 22.028 ns | 9.039 / 12.989 ns | 107 | `slot_reg[4]` to `maxima_reg[10][0]/CE` |
| Conv4 | -16.042 ns | 25.937 ns | 10.306 / 15.631 ns | 128 | `slot_reg[4]` to `maxima_reg[24][0]/CE` |
| Mean pooling | -8.928 ns | 18.909 ns | 6.677 / 12.232 ns | 98 | Pool accumulation to output path |
| Top-level control | +8.336 ns | 1.559 ns | 0.379 / 1.180 ns | 5 | Conv1 outstanding control to graph edge-array CE |

These scoped reports identify internal arithmetic/control paths. They do not
show a cross-module control path as the global worst path. The Conv1-specific
query was run separately because the earlier broad `conv1_stage` scope also
included the graph-feature child. Its exact report is `timing_conv1_core.rpt`.

`check_timing` found 34 input ports without input-delay constraints and 3,032
output ports without output-delay constraints. These are OOC interface
coverage gaps, not unconstrained internal register endpoints. The synthesized
checkpoint contains the expected 10 ns `clk`. Clock-delay/skew estimates are
limited by the OOC `HD.CLK_SRC` warning. No timing closure is claimed.

## Utilization and BRAM mapping

| Resource | Used | Device capacity | Utilization |
|---|---:|---:|---:|
| CLB LUTs | 31,961 | 230,400 | 13.87% |
| Logic LUTs | 31,257 | 230,400 | 13.57% |
| Distributed RAM LUTs | 704 | 101,760 | 0.69% |
| Flip-flops | 12,919 | 460,800 | 2.80% |
| CARRY8 | 2,450 | 28,800 | 8.51% |
| RAMB36E2 | 14 | 312 | 4.49% |
| RAMB18E2 | 1 | 624 | 0.16% |
| BRAM36 equivalents | 14.5 | 312 | 4.65% |
| URAM | 0 | 96 | 0% |
| DSP48E2 | 43 | 1,728 | 2.49% |

All generalized context payloads remained BRAM-backed: Conv2 uses two
RAMB36E2, Conv3 four RAMB36E2, and Conv4 seven RAMB36E2 plus one RAMB18E2.
The reports show one further RAMB36E2 outside those context payloads; its
meaning is not attributed because the report does not establish it. The
weight-word ROMs are LUT-mapped. Graph and Conv1 context contributes the
reported distributed RAM LUTs.

| Hierarchy | LUTs | FFs | RAMB36 | RAMB18 | DSP48E2 |
|---|---:|---:|---:|---:|---:|
| Absolute graph + Conv1 stage | 9,383 | 4,105 | 0 | 0 | 34 |
| Conv2 generalized BRAM | 4,011 | 1,839 | 2 | 0 | 3 |
| Conv3 generalized BRAM | 5,809 | 2,169 | 4 | 0 | 3 |
| Conv4 generalized BRAM | 9,682 | 2,814 | 7 | 1 | 3 |
| Mean pool | 3,076 | 1,991 | 0 | 0 | 0 |
| Top direct logic | 0 | 1 | 1 | 0 | 0 |

Against the non-overlapping standalone subtotal (32,593 LUTs, 12,913 FFs,
14.5 BRAM36 equivalents, 43 DSPs), integrated synthesis used 632 fewer LUTs
(-1.94%), six more FFs (+0.05%), and the same BRAM/DSP counts. The reports
support the totals but do not isolate the exact cross-hierarchy optimization
that accounts for LUT differences.

## DRC and methodology

The post-synthesis DRC report found 127 checks, all Warning severity: DPIP-2
(41 DSP input-pipeline advisories), DPOP-3 (43 DSP PREG advisories), and
DPOP-4 (43 DSP MREG advisories). No DRC error was reported. Connectivity DRC
coverage is incomplete in this OOC synthesized state. The synthesis log
recorded 30 warnings, zero critical warnings, and zero errors. The first
report-only session logged ten Vivado critical-warning messages because its
hierarchy timing Tcl passed the deprecated `-nets` option. They concern
report syntax, not a design rule; the Tcl now omits that option and the
already-produced reports remain valid. The methodology report also calls out
DSP pipeline opportunities and timing violations. These are
optimization recommendations and timing findings, not proof of a functional
error. Missing I/O timing constraints and absent physical implementation
constraints remain OOC limitations.

## Source integrity

`BASELINE_SHA256SUMS.txt` is the portable checksum manifest for the
graph/feature RTL, Conv1 and
generalized BRAM RTL, pooling RTL, integrated top, all four weight memories,
float/calibrated/quantized Tiny checkpoints, classifier parameters, and
Phase 2N regression evidence/captures. Those hashes matched the recorded
baseline after recovery. The original `recovery_hashes.txt` in the run folder
is retained as machine-local run evidence. The DCP hash is recorded above.
No source or trained parameter hash changed.

## Recovery commands and preserved reports

The exact runner and Tcl scripts are beside this report:
`run_integrated_recovery.sh`, `synth_integrated_checkpoint.tcl`,
`report_integrated_checkpoint.tcl`, and `report_conv1_core_timing.tcl`.
The first script has `synth`, `report`, and `conv1` modes. The two reporting
modes reopen the persistent DCP and do not run `synth_design`.

Important files in the recovery directory include the DCP, both synthesis
and report Vivado logs, flat/hierarchical/RAM utilization, setup and pre-route
hold summaries, 100 worst setup paths, worst hold paths, clock reports,
constraint coverage, exceptions, DRC, methodology, scoped hierarchy timing
reports, run status, preflight records, resource telemetry, and hashes. The
previous timed-out run remains at `run_20261228_204702/` unchanged.

## Recommended optimization order

1. Investigate the Conv4 arithmetic-to-maxima path first (largest measured
   delay and logic depth), preserving exact integer output behavior.
2. Apply the same path-level analysis to Conv3 and Conv2; both exhibit deep
   arithmetic-to-aggregation cones.
3. Characterize the standalone absolute-feature quantization and mean-pool
   division paths using the integrated evidence before choosing whether to
   share, narrow, or pipeline arithmetic.
4. Investigate the Conv1 core path, then re-check interactions with graph
   feature generation and context reads.
5. Re-run complete numerical/regression verification after each future
   functional timing change, then perform placement/routing with a real board
   constraint set before making any hardware timing claim.

The 200 MHz reference target is not met by these pre-route OOC results. No
optimization was implemented in this recovery phase, and neither board
readiness nor timing closure is claimed.
