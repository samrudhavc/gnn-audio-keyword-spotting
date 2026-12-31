# Phase 3A.6 — Integrated pipelined Tiny synthesis summary

## Baseline and method

The timing worktree was on branch fedora_tiny_timing_dev at
1a6ed2b39145cb7a26ec6261d585148b23fc0cb4. The
tiny-absolute-bram-integrated-verified-v1 tag resolves to that commit and the
golden tag resolves to 46c462ed1dfd25086ad23c46fab61f271ab4cd83. Phase 3A.5
protected and fixture checksum manifests passed before synthesis; its integration
manifest passed. No source, model parameter, or reference fixture changed.
Standalone pipelined Conv2/3/4 DCP hashes were rechecked against the Phase 3A.4
summary and matched.

Synthesis used Vivado 2025.2 build 6299465, xczu7ev-ffvc1156-2-e,
tiny_graph_pool_absolute_pipelined, synth_design -mode out_of_context
-flatten_hierarchy rebuilt, a 10 ns clk, one thread, a 6 GiB virtual-memory
limit, repository-local temporary storage, and a 600-second timeout. The exact
source and trained-memory input hashes are in
results/synthesis/run_20261229_164807/synthesis_inputs.sha256. Run metadata,
preflight, synthesis log, resource telemetry, checkpoint, and reports are
preserved beside it.

The in-memory synthesis project loaded the golden absolute graph frontend,
Conv1, parameterized context memory, pipelined INT8 engine, mean pool, and the
new isolated integrated top. It used the four verified Tiny weight memories
and Phase 3A.5 profile parameters. No testbench, old generalized INT8 engine,
host software, or reference vectors were included. The only method change from
the BRAM integrated baseline was replacing Conv2–Conv4 with the already
verified pipelined engine and isolated top.

Synth design took 283 seconds; the full synthesis session took 305.16 seconds.
Vivado reported zero synthesis errors and zero critical warnings, with four
synthesis warnings. The checkpoint was written immediately after synthesis.
A separate report-only session reopened it and exited successfully in 140.44
seconds. The 10,120,045-byte DCP SHA-256 is
82e20f9f9f1fee8eeae6ab709f9644117708bcc0e0836928f611f7599eb44262.

## Integrated utilization

| Resource | Pipelined integrated | BRAM integrated baseline | Change |
|---|---:|---:|---:|
| CLB LUTs | 30,852 | 31,961 | −1,109 (−3.47%) |
| LUT logic | 30,148 | 31,257 | −1,109 |
| LUTRAM | 704 | 704 | 0 |
| Registers / FFs | 13,852 | 12,919 | +933 (+7.22%) |
| RAMB36E2 | 14 | 14 | 0 |
| RAMB18E2 | 1 | 1 | 0 |
| BRAM36 equivalents | 14.5 | 14.5 | 0 |
| URAM | 0 | 0 | 0 |
| DSP48E2 | 43 | 43 | 0 |
| CARRY8 | 2,396 | 2,450 | −54 (−2.20%) |

Vivado's reported capacities are 230,400 CLB LUTs, 460,800 registers,
312 RAMB36 tiles, 1,728 DSP48E2, and 28,800 CARRY8. Usage is 13.39%, 3.01%,
4.65% BRAM36-equivalent, 2.49%, and 8.32%, respectively.

All three context payloads remained BRAM-backed:
- Conv2, 700 × 64 bits: two RAMB36E2.
- Conv3, 700 × 128 bits: four RAMB36E2.
- Conv4, 700 × 256 bits: seven RAMB36E2 plus one RAMB18E2.

The design uses one additional RAMB36E2 beyond those context payload slices.
The RAM report lists it under generated name
partial_sum_reg_reg[2][7]_i_75; the report does not justify further semantic
attribution. No URAM was inferred. The weight-memory mapping is preserved in
the RAM and hierarchy reports; no weight ROM BRAM is counted here.

## Setup and hold timing

The 10 ns clock-only OOC setup summary reports:
- WNS: **−8.928 ns**.
- TNS: **−5,229.615 ns**.
- Setup failing endpoints: **653 / 32,828**.
- Worst hold slack: **+0.051 ns**; zero failing hold endpoints.
- Unconstrained internal endpoints: **0**.
- Input ports without input delays: **34**.
- Output ports without output delays: **3,032**.

The global worst setup path is in mean-pool output arithmetic:

pool_stage/sums_reg[51][21]/C →
pool_stage/out_features_reg[0][0]/D

It has 18.909 ns data delay (6.677 ns logic and 12.232 ns estimated unplaced
routing), 98 logic levels, including 62 CARRY8s. Pooling is now the integrated
timing bottleneck after the pipelined Conv2–Conv4 replacement.

| Scope | Worst slack | Data delay | Logic / estimated route | Levels | Representative endpoints |
|---|---:|---:|---:|---:|---|
| Absolute graph feature | −8.131 ns | 17.812 ns | 3.147 / 14.665 ns | 77 | num_edges_reg[2] to quotient5 DSP input |
| Broad Conv1 stage (includes graph frontend) | −8.131 ns | 17.812 ns | 3.147 / 14.665 ns | 77 | Same graph-feature path |
| Conv2 | +2.569 ns | 7.412 ns | 2.607 / 4.805 ns | 35 | edge dt register to position-time register |
| Conv3 | +2.301 ns | 7.680 ns | 2.902 / 4.778 ns | 35 | slot register to position-channel register |
| Conv4 | +2.117 ns | 7.864 ns | 2.831 / 5.033 ns | 34 | slot register to position-channel register |
| Mean pool | −8.928 ns | 18.909 ns | 6.677 / 12.232 ns | 98 | sums register to pooled output register |

Scoped report_timing -through results overlap and are not additive. Conv2–Conv4
scoped paths are positive-slack at this synthesis estimate. The graph-feature
frontend remains another negative-slack path. No cross-module path is the
global worst path in these reports.

Against the prior BRAM integrated baseline, WNS improved by 7.114 ns, TNS
magnitude decreased by 23,530.151 ns (about 81.8%), and setup failing endpoints
decreased by 1,792 (from 2,445 to 653). Endpoint populations differ
(30,807 versus 32,828). Worst data delay decreased from 25.937 ns to 18.909 ns.
The critical endpoint moved from Conv4 max aggregation to mean-pool output
arithmetic.

These are pre-placement OOC estimates. External I/O delays are absent, and
Vivado warns that OOC HD.CLK_SRC is unset, limiting clock delay/skew estimation.
**Timing closure has not been achieved.** No routed frequency or board
performance is established.

## DRC and warnings

The synthesis transcript reports four warnings and no critical warnings or
errors. report_drc completed with 118 warning checks: 32 DSP input-pipelining
advisories (DPIP-2), 43 PREG output advisories (DPOP-3), and 43 MREG advisories
(DPOP-4). It reports no DRC errors. Some connectivity DRCs are unavailable in
OOC mode. The report-session -nets deprecation critical warning belongs to
reporting, not synthesis.

The clock, timing-constraint coverage, setup and pre-route hold summaries,
100 worst setup paths, scoped hierarchy paths, flat/hierarchical utilization,
RAM utilization, DRC, and methodology reports are preserved in the run
directory.

## Runtime and telemetry

| Session | Elapsed | Peak RSS (/usr/bin/time) | Swap operations |
|---|---:|---:|---:|
| Synthesis + immediate DCP and utilization | 305.16 s | 3,602,244 KiB | 0 |
| Checkpoint-only reports | 140.44 s | 3,749,064 KiB | 0 |

Vivado's synthesis transcript reports a 4,309.879 MiB peak. VSS was not
captured; no VSS figure is claimed. The reporting preflight recorded
10,041,204 KiB available RAM and 3,752,132 KiB free swap. This was below the
earlier recovery runner's 4 GiB free-swap threshold, though RAM exceeded 8 GiB.
The report-only process kept the 6 GiB limit and 600-second timeout and
completed without swap operations. This preflight deviation is recorded.

## Recommended next work

Investigate the pooled sums-to-output quantization/division path first, then
the graph-feature quantization path. Conv2–Conv4 are no longer the global
bottleneck in this report. Preserve exact arithmetic and rounding and rerun
Phase 3A.5 equivalence after a future RTL change. Do not treat these OOC
reports as routed timing.

## Reproduction

The exact runner Tcl is synth_integrated_pipelined_checkpoint.tcl and
report_integrated_pipelined_checkpoint.tcl beside the integrated experiment.
The saved DCP is at
results/synthesis/run_20261229_164807/tiny_graph_pool_absolute_pipelined_synth.dcp.
Check resource preflight before rerunning either session.

## Standalone OOC comparison and preserved checkpoints

The Phase 3A.4 component OOC subtotal is 31,758 LUTs, 13,848 FFs,
14.5 BRAM36-equivalents, and 43 DSP48E2:
- Graph generator: 2,992 LUT / 2,381 FF / 2 DSP.
- Conv1: 6,650 / 1,726 / 32 DSP.
- Pipelined Conv2: 3,939 / 2,058 / 3 DSP / 3 RAMB36.
- Pipelined Conv3: 5,680 / 2,454 / 3 DSP / 4 RAMB36.
- Pipelined Conv4: 9,405 / 3,239 / 3 DSP / 7 RAMB36 + 1 RAMB18.
- Mean pool: 3,092 / 1,990 / no BRAM or DSP.

Against that non-overlapping subtotal, integrated synthesis used 906 fewer LUTs
(−2.85%), four more FFs (+0.03%), the same BRAM, and the same DSP count.
Cross-module optimization, flatten/rebuild, and hierarchy/resource accounting
can change totals; this delta is measured, not assigned to a particular
optimization.

The Phase 3A.4 standalone pipelined DCP checksums remained:
- Conv2: 78e118f04d40fe52dedbc2477e16e6dfb8236466343af85ad12a73f099c222b0
- Conv3: 104e9be453e54791bd5ab99860c6f5875c4471b519705ed35aff43551ceab09d
- Conv4: a417f73055f54569a96b658e579a2457d080f23ff907e7a1f0d52ed550f62441

The new integrated DCP checksum and exact synthesis input hashes are in the run
directory. The protected Phase 3A.5 manifest also rechecked the baseline RTL,
generalized and pipelined engines, all four weights, three checkpoints,
classifier parameters, fixtures, and actual captures.
