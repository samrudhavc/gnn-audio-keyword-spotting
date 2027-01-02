# Phase 3B.4 — Pipelined Mean Pool OOC Synthesis

## Result

The exact Phase 3B.3 pipelined pool synthesized and its checkpoint-only reports completed successfully. At the 10 ns OOC constraint, setup WNS is **+7.884 ns**, TNS is zero, and there are **zero failing setup endpoints**. The old 18.859 ns sum-to-output path is no longer present: the worst setup path is 2.011 ns with 9 logic levels and ends at an output register clock-enable pin. This is a post-synthesis OOC estimate, not placement/routing timing or a physical FPGA frequency result.

## Identity and protected artifacts

- Worktree: `~/MAINPROJECT/RepoGNN/gcnn-audio-fpga-timing`
- Branch / HEAD: `fedora_tiny_timing_dev` / `29984618b8c27cd5c2331b519bd9aa4de792ab0c`
- Tags remain at the protected targets: golden `46c462ed1dfd25086ad23c46fab61f271ab4cd83`, BRAM integrated `1a6ed2b39145cb7a26ec6261d585148b23fc0cb4`, pipelined integrated `29984618b8c27cd5c2331b519bd9aa4de792ab0c`.
- Phase 3A7 and Phase 3B.3 manifests passed before synthesis; all 101 Phase 3B.3 entries passed. The trained-parameter, fixture, capture, and protected-source entries are included in those manifests.
- The separate integrated DCP still hashes to `82e20f9f9f1fee8eeae6ab709f9644117708bcc0e0836928f611f7599eb44262` in both the worktree and local backup.
- No functional RTL was modified for this synthesis phase.

### Synthesis source allowlist and hashes

Only the two synthesizable experimental RTL files below were read as RTL. The golden pool file was hash-checked but not added as a source because the experimental top does not instantiate it. Testbenches and full-accelerator modules were excluded.

| Input | SHA-256 |
|---|---|
| `tiny_mean_pool_pipelined.sv` | `3a3bd409a5f7419e2de3c3bc8f27ae3391e4c037e60803c1fa8ce49d5ce64a2f` |
| `tiny_bounded_divider_pipelined.sv` | `1728ad99a673ca09d544e9c1574f2e824347a61263806ff0e7c89001f65da613` |
| `clock_10ns.xdc` | `e40b660c623a53d4bdcb584dc75e36c3a44f7d3a46b5cdfa164154edf04a9af6` |
| Golden `HW/src/tiny_mean_pool.sv` (integrity check only) | `f3af633911597a015274ac82b23ea325ad591bbc8417cfcdbf827d88cddad37c` |

Exact configuration: Vivado 2025.2 build 6299465; part `xczu7ev-ffvc1156-2-e`; top `tiny_mean_pool_pipelined`; `CHANNELS=64`, `MAX_EVENTS=16384`, `COUNT_WIDTH=15`, `SUM_WIDTH=22`, `CHANNEL_WIDTH=6`; `general.maxThreads=1`; `-mode out_of_context -flatten_hierarchy rebuilt`; clock period 10.000 ns. The exact expanded `synth_design` command is preserved in the synthesis log.

## Synthesis and checkpoint

- Run directory: `results/synthesis/run_20270101_phase3b4_pool_retry1/`
- `synth_design` runtime: 82.515 s.
- Full synthesis command wall time: 1:38.64; exit status 0.
- DCP: `results/synthesis/run_20270101_phase3b4_pool_retry1/tiny_mean_pool_pipelined_synth.dcp`
- DCP size: 988,003 bytes.
- DCP SHA-256: `81316862e01dcc324eec49f1ee81e059915bc244304b1c2fa2d1d45025c66cd5`
- Checkpoint writing happened directly after successful `synth_design`; utilization and timing reports were generated later in a separate report-only Vivado session.

The runner used a unique repository-local TMPDIR, process lock, one Vivado process, one synthesis thread, 6,291,456 KiB virtual-address limit, and 600-second timeout. Preflight had 10,889,328 KiB available memory, 8,387,064 KiB free swap, and 54,152,568 KiB free repository space. Btrfs reported inode totals as zero, so its inode count is unavailable; the existing runner’s inode guard treats that as unsupported rather than low availability.

`/usr/bin/time` reported peak process RSS 3,418,864 KiB, zero per-process swaps, and exit status 0. Process-tree telemetry peaked at 6,593,392 KiB aggregate VSS, 3,953,992 KiB aggregate RSS, and 3,564,988 KiB aggregate PSS. System-wide `vmstat` counters changed by +2 KiB `pswpin` and +12,193 KiB `pswpout` during the synthesis session; these counters are system-wide and cannot be attributed solely to Vivado. The report-only session used 44.01 s, peak process RSS 3,652,812 KiB, aggregate process-tree peak VSS/RSS/PSS of 5,196,592/3,662,000/3,646,092 KiB, and no system swap-counter change.

## Resource utilization

| Resource | Golden `tiny_mean_pool` | Pipelined pool | Change |
|---|---:|---:|---:|
| LUTs (logic) | 3,092 | 2,605 | -487 (-15.75%) |
| LUTRAM | 0 | 0 | 0 |
| Flip-flops | 1,990 | 2,389 | +399 (+20.05%) |
| CARRY8 | 515 | 422 | -93 (-18.06%) |
| RAMB36E2 | 0 | 0 | 0 |
| RAMB18E2 | 0 | 0 | 0 |
| URAM | 0 | 0 | 0 |
| DSP48E2 | 0 | 0 | 0 |
| Inferred latches | 0 | 0 | 0 |

Vivado reports device capacities of 230,400 LUTs, 460,800 registers, 28,800 CARRY8, 312 RAMB36 tiles, 624 RAMB18 sites, 96 URAM, and 1,728 DSPs. The pipelined pool uses 1.13% of LUTs, 0.52% of registers, and 1.47% of CARRY8. The divider, accumulator, tags, and output storage map to LUTs, carry chains, and FFs; there is no BRAM, LUTRAM, URAM, or DSP inference.

## Timing and critical-path analysis

| Item | Golden pool | Pipelined pool |
|---|---:|---:|
| Clock period | 10 ns | 10 ns |
| WNS | -8.878 ns | +7.884 ns |
| TNS | -4,545.717 ns | 0 ns |
| Failing setup endpoints | 512 / 3,978 | 0 / 4,767 |
| Worst data-path delay | 18.859 ns | 2.011 ns |
| Worst path logic levels | 97 | 9 |
| Worst-path CARRY8 count | 62 | 3 |
| Worst hold slack / failing endpoints | Not reported in the preserved max-only report | +0.071 ns / 0 of 4,767 |

WNS improves by **16.762 ns**. Worst data-path delay falls by **16.848 ns (89.34%)**. These measurements compare clock-only OOC syntheses, not routed implementation results. Both have missing interface delays: 516 inputs and 515 outputs. The new design has zero unconstrained internal endpoints.

The new worst setup path is:

`sums_reg[41][1]/C` → `out_features_reg[13][0]/CE`

Its 2.011 ns delay is split into 0.786 ns logic and 1.225 ns estimated route. It crosses generated divider-FSM state logic and output-feature enable selection (three CARRY8 cells and LUT/mux logic). The endpoint is a clock-enable pin; the mapped trace is not the old wide quotient/remainder divide cone. Internal path attribution is based on the actual synthesized report, not the RTL operator names alone.

All scoped queries below had nonempty path collections and returned valid timing reports:

| Scope | Worst reported data delay | Worst reported levels |
|---|---:|---:|
| Sum accumulation (`sums_reg` to `sums_reg`) | 0.875 ns | 5 |
| Sum selection / divider operand capture | 0.859 ns | 4 |
| Count to denominator capture | 0.290 ns | 0 |
| Channel issue tag capture | 0.361 ns | 0 |
| Divider remainder stages 0→1 through 7→8 | 1.315, 1.101, 1.103, 1.104, 1.105, 1.106, 1.123, 1.136 ns | 6, then 4 for stages 1–7 |
| Divider denominator contribution to stages 0→1 through 7→8 | 1.257, 1.053, 1.071, 1.089, 1.089, 1.089, 1.104, 1.102 ns | 6, then 4 for stages 1–7 |
| Quotient to rounded output byte | 1.424 ns | 5 |
| Remainder to rounded output byte | 1.871 ns | 7 |
| Denominator to rounded output byte | 1.836 ns | 7 |
| Channel-tag retirement to output enable | 1.009 ns | 3 |
| FSM state to output enable | 0.940 ns | 2 |

The `count_reg`→`issue_channel` and `issue_channel`→output-byte queries produced “No timing paths found”; the final report script records them as unavailable and does not quote slack for them. Count-to-denominator and channel-to-stage-0 scopes are reported separately. The output-valid/backpressure interface has no registered output endpoint; input and output delays remain unspecified in this OOC constraint set.

## Warnings and DRC

- Synthesis errors: 0.
- Synthesis critical warnings: 0.
- Synthesis ordinary warnings: 1. Vivado reports a zero replication count at the explicitly widened input concatenation on divider line 43 because `DIV_WIDTH == SUM_WIDTH` in Tiny. The zero-width replication is ignored; the vectors retain the intended width. No RTL edit was made to suppress the warning.
- DRC report: 0 checks found.
- Methodology report: 1,000 `TIMING-18` warnings for missing input/output delay constraints, consistent with 516 input and 515 output ports in this OOC boundary. This does not indicate unconstrained internal register-to-register paths.
- Vivado also notes that `HD.CLK_SRC` is unset in OOC mode and that connectivity-based DRC coverage is incomplete for an OOC design.

## Comparison to verified pooling behavior

Phase 3B.3 measured golden final-event-to-valid latency of 64 cycles and pipelined latency of 73 cycles (+9 cycles), with a one-cycle channel issue and retirement interval. These behavioral cycle counts do not establish clock frequency. The new OOC timing meets its 10 ns setup objective, but no placement, routing, board deployment, or physical clock measurement was performed.

Adding the standalone resource delta to the saved Phase 3A integrated baseline gives an arithmetic estimate of 30,365 LUTs, 14,251 FFs, 14.5 BRAM36 equivalents, 43 DSPs, and 2,303 CARRY8. This is only an estimate from separate OOC resource reports; cross-module optimization may change those counts. No integrated WNS is predicted by substituting the standalone pool result.

## Artifacts and reproduction

The synthesis and reporting scripts are repository-relative. The DCP and generated reports are under ignored `results/` and are not intended for Git. Key preserved report files in `results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/` include flat/hierarchical utilization, RAM utilization, setup/hold timing summaries, worst setup/hold paths, clocks, timing checks, DRC, methodology, logic-level distribution, sequential-cell inventory, and scoped stage reports.

```bash
bash HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/run_pipelined_pool_ooc.sh synth run_20270101_phase3b4_pool_retry1
bash HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/run_pipelined_pool_ooc.sh report run_20270101_phase3b4_pool_retry1
```

The second command opens the existing DCP and does not invoke `synth_design`. The final runner/Tcl and source hashes should be included in the next experiment checksum manifest; the immutable Phase 3B.3 manifest remains unchanged and verifies all 101 entries.

`PHASE3B4_SHA256SUMS.txt` records the Phase 3B.4 runners, source inputs, golden comparison reports, DCP, and compact synthesis/report logs and reports. It excludes itself from its own digest list.

The first wrapper invocation stopped before starting Vivado because its synthesis-session directory had not been created; the shell runner was corrected and the actual synthesis ran once in the fresh `...pool_retry1` directory. A later report-only run exposed a Tcl substring-check syntax error; the query was corrected and the final report-only session completed successfully. All attempts and reports remain under the run directory, and synthesis itself was not repeated.
