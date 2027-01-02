# Phase 3C.4 standalone absolute feature synthesis

**Pass for standalone synthesis and the 10 ns setup target.** Vivado reopened the checkpoint. All 2,313 timed endpoints passed setup and hold in the synthesized design. The lowest hold slack is only 58 ps. Placement, routing, clock skew, board operation and integrated throughput remain unverified. Recommend Phase 3C.5 integrated functional verification after approval. Integration has not begun.

## Comparison

The protected reference is `feature_gen_tiny_absolute` at golden tag `tiny-absolute-rtl-verified-v1` (46c462ed1dfd25086ad23c46fab61f271ab4cd83). I used the preserved [reports](../../../results/feature_gen_tiny_absolute/) including run_metadata.md, resource_usage.txt, utilization.rpt and timing_summary.rpt. No baseline rerun. The candidate is the untracked, verified Phase 3C.2 RTL in the parent directory on fedora_tiny_timing_dev at 4f58cae96a13b58c3706720210f105caf39edf39.

| Metric | Protected | Optimized | Change | Change % |
|---|---:|---:|---:|---:|
| LUT | 1568 | 380 | -1188 | -75.77 |
| logic_LUT | 1568 | 380 | -1188 | -75.77 |
| LUTRAM | 0 | 0 | 0 | — |
| FF | 861 | 1102 | 241 | 27.99 |
| CARRY8 | — | 47 | — | — |
| DSP48E2 | 2 | 9 | 7 | 350.0 |
| RAMB18E2 | 0 | 0 | 0 | — |
| RAMB36E2 | 0 | 0 | 0 | — |
| URAM | 0 | 0 | 0 | — |
| WNS_ns | -8.131 | 6.025 | 14.156 | — |
| TNS_ns | -53.357 | 0 | 53.357 | — |
| setup_failing | 13 | 0 | -13 | -100.0 |
| setup_endpoints | 1365 | 2313 | 948 | 69.45 |
| WHS_ns | — | 0.058 | — | — |
| THS_ns | — | 0 | — | — |
| hold_failing | — | 0 | — | — |
| hold_endpoints | — | 2313 | — | — |
| data_ns | 17.812 | 3.657 | -14.155 | -79.47 |
| logic_ns | 3.147 | 2.105 | -1.042 | -33.11 |
| route_ns | 14.665 | 1.552 | -13.113 | -89.42 |
| levels | 77 | 12 | -65 | -84.42 |
| synth_seconds | 82 | 39 | -43 | -52.44 |
| peak_RSS_KiB | 3814360 | 3373392 | -440968 | -11.56 |
| latency_cycles | 24 | 29 | 5 | 20.83 |
| interval_cycles | 25 | 30 | 5 | 20.0 |
| unconstrained_internal | 0 | 0 | 0 | — |
| missing_input_delay | 390 | 390 | 0 | 0.0 |
| missing_output_delay | 422 | 422 | 0 | 0.0 |

Dashes indicate unavailable or undefined comparisons. The protected hierarchy has no design-wide CARRY8 total. Its max-only report has no hold metrics. The 4.725 ns number is pulse-width slack. TNS magnitude and failing endpoints both fell 100%. The worst data delay fell 14.155 ns. Times compare synth_design only. Peak RSS compares GNU time for each synthesis batch. The original batch included more reporting and lasted 121.94 s.

Phase 3C.3 measured 24 → 29 cycles for normal and recovery latency and 25 → 30 cycles between accepted events over five datasets (35,786 events, 28 samples, 454,047 connected edges). All three feature comparisons passed with 71,572 scalars each. At a fixed clock the standalone event rate falls 16.67%. A 20% frequency increase would offset the interval change because 30/25 = 1.2. This is arithmetic only. No operating frequency has been demonstrated.

## Reproduction and checkpoint

Run from repository root. The first command produces a unique directory. Supply its feature.dcp path as DCP for the two read-only commands. Each invocation checks the version and input hashes.

```bash
P=HW/synthesis/tiny_absolute_ooc/experiments/absolute_feature_timing_optimization/phase3c4
bash "$P/run_absolute_feature_ooc.sh" synth
DCP="$P/runs/synth_20270102_174003/feature.dcp"
bash "$P/run_absolute_feature_ooc.sh" report "$DCP"
bash "$P/run_absolute_feature_ooc.sh" pins "$DCP"
bash "$P/audit.sh"
```

The recorded DCP is [feature.dcp](runs/synth_20270102_174003/feature.dcp), 461,752 bytes, SHA256 `71287c10ba72248fbd90ae0f65523577ca742fb38ba5eaa8d4353c6f51532893`. Vivado wrote it immediately after synthesis, before initial.rpt. Both report sessions opened that same DCP. No implementation or bitstream commands ran.

Vivado 2025.2 build 6299465, one thread, default synthesis directive, baseline XDC `create_clock -name clk -period 10.000 [get_ports clk]`. Exact command follows.

```tcl
synth_design -top feature_gen_tiny_absolute_pipelined -part xczu7ev-ffvc1156-2-e -mode out_of_context -flatten_hierarchy rebuilt
```

No generics or parameter overrides. The top uses clk and synchronous active-high reset, graph_pkg event_type and 21 edge_type records. F_RADIUS 10, SKIP_STEP 10, T_RADIUS 20000, T_WIDTH 20, F_WIDTH 10, NUM_CHANNEL 700, precision 16. Normalization constants are 68718 and 95868. The first four entries below are the complete sources.txt compile order followed by the XDC. No comparison RTL, edge generator, tests, fixtures or other accelerator stages enter synthesis.

```text
f451147135a144259013796e53790e5e4b10585dc6ba4efbc5586c15fcc6a903  HW/src/mnist_pkg.sv
37c35a03c61339a37ebe3e8d84d6650992bbcdd844907ac7b0b65bce95fee8dc  HW/synthesis/tiny_absolute_ooc/experiments/absolute_feature_timing_optimization/tiny_absolute_mean_reciprocal.sv
4cf8302951a4af08e96dceb26d23caaf193a0a5591c0f12c65a87e24f101c7b1  HW/synthesis/tiny_absolute_ooc/experiments/absolute_feature_timing_optimization/tiny_absolute_q16_normalization.sv
0f2f4d72ef8c958ee8b47ee227feba671260f2037edbe580b0e1a8d702d2b2af  HW/synthesis/tiny_absolute_ooc/experiments/absolute_feature_timing_optimization/feature_gen_tiny_absolute_pipelined.sv
e40b660c623a53d4bdcb584dc75e36c3a44f7d3a46b5cdfa164154edf04a9af6  HW/synthesis/tiny_absolute_ooc/clock_10ns.xdc
```

## Execution evidence

Directory flock, process checks, repository-local temporary storage, one Vivado at a time, 6 GiB virtual address limit per process and independent 600 s timeouts with 30 s termination grace. Minimum available RAM, free swap and disk were 8, 4 and 15 GiB, with at least 10,000 free inodes when reported. Two preflight stops preceded the only synthesis. At 17:39:40 Btrfs reported zero total and free inodes. The check was corrected to match Phase 3B.4 for unavailable counts. At 17:39:49 the version check expected capitalized Vivado. The installed tool prints lowercase vivado. Both directories remain. No synthesis, memory or timeout failures occurred.

All sessions ran on 2027-01-02 at UTC+05:30. Values in KiB. See each run's preflight.txt for the exact invocation, status.txt for timestamps and exit code, usage.txt for GNU time and memory.csv for approximately 0.5 s process-tree samples.

| Session | Start–end | Available RAM | Free swap | Disk | Peak RSS | Sampled tree RSS / PSS | System swap in / out pages |
|---|---|---:|---:|---:|---:|---:|---:|
| synth_20270102_174003 | 17:40:04–17:41:02 | 10616384 | 8388604 | 54102316 | 3373392 | 3922920 / 3537828 | 0 / 58 |
| report_20270102_174105 | 17:41:06–17:41:53 | 10383380 | 8388372 | 54100188 | 3619772 | 3632568 / 3617559 | 0 / 4 |
| pins_20270102_174236 | 17:42:38–17:43:14 | 10534200 | 8388356 | 54101052 | 3718708 | 3734716 / 3716310 | 0 / 0 |

All three sessions returned zero. Wall times were 57.09, 46.06 and 36.66 s respectively. GNU time swaps and sampled tree swap were zero. System counters include unrelated processes. RSS can double-count shared pages.

## Timing and mapping

The protected worst path starts at `num_edges_reg[2]/C` and ends at `quotient5/DSP_A_B_DATA_INST/A[0]`. It traverses 45 LUT5, 27 LUT6, one LUT2 and four CARRY8 cells. Its 17.812 ns delay includes 3.147 ns logic and 14.665 ns estimated routing.

The [worst setup path](runs/report_20270102_174105/scopes/53.rpt) starts at `mean_pipe/s2_product_f_reg/DSP_OUTPUT_INST/CLK` and ends at `normalize_pipe/s1_recip_product_f_reg/DSP_A_B_DATA_INST/A[8]`. Channel residual reconstruction through q_f_corrected3, two CARRY8s and correction/select LUTs now dominates. Six DSP subcell levels, four LUTs and two carries give 12 levels, 2.105 ns logic and 1.552 ns estimated routing. The timestamp counterpart has 6.514 ns slack. The prior 77-level combinational quotient path is absent. No comparable divider appears in mapping.tsv or the mapped arithmetic paths.

Worst hold runs from `sum_t_reg[22]/C` to `mean_pipe/s1_x_t_reg[22]/D` via one CARRY8, 0.110 ns total (0.056 logic, 0.054 estimated routing). The single 10 ns clock has no exceptions, missing clocks, loops or internal unconstrained endpoints. coverage.rpt is verbose check_timing. Missing input and output delays account for 390 and 422 external port bits respectively, unchanged from the standalone baseline. These interfaces need system-level constraints later.

| Hierarchy | Logic LUTs | FF | DSP48E2 |
|---|---:|---:|---:|
| Top local | 180 | 864 | 0 |
| mean_pipe | 142 | 112 | 5 |
| normalize_pipe | 58 | 126 | 4 |

The synthesis log reports 32×25 and 32×14 LUT ROMs. The [mapped fanout](runs/pins_20270102_174236/rom.tsv) shows 25 LUT5s g0_b0 through g0_b24 feeding the timestamp DSP pair. Bits 11–24 also feed channel B inputs. The lookup shares logic and uses no LUTRAM. The pin query separates lookup from the adjusted numerator, which dominated broad DSP input groups.

The final DSP inventory and DSP Report log show two cascaded DSPs (multiply_25x25_return and s2_product_t_reg, PCIN shifted by 17) for the timestamp product and one s2_product_f_reg for channel. q_t_corrected3 and q_f_corrected3 perform multiply-subtract residual work. The mean quotient estimates are upper product slices [49:25] and [27:14], with no independent arithmetic endpoint. The remaining logic compares, corrects and selects, including count zero and one. The mapped products show no separate LUT partial multiplier. The half-up bias enters before multiplication.

DSP inputs absorb adjusted numerator and reciprocal registers. Both mean product outputs use PREG. The mean outputs survive as FFs for numerator formation and as DSP input registers for reciprocal scaling. normalize_pipe uses one s1_recip_product DSP per axis followed by floor_q_t2 and floor_q_f2 multiply-subtract stages with denominators 1,000,000 and 700. Registered quotient slices and residual results feed the final nearest-even correction and saturation logic. Output feature FFs then retire data. Boundaries remain visible even where synthesis folded registers into DSPs or removed unused debug signals. This is structural evidence, with functional measurements inherited from the verified RTL.

## Scoped setup evidence

[paths.csv](paths.csv) lists all 51 finite paths with exact start and end pins, slack, data, logic and estimated route delay, levels, cell breakdown and raw report links. Numbers refer to [scopes.tsv](runs/report_20270102_174105/scopes.tsv). Named paths come from the supplemental pin query. Each delay covers an entire path. Merged operators have no separate timing measurement.

| Function | Path IDs | Lowest slack (ns) |
|---|---|---:|
| Neighbor accumulation and count | 9, 10, 6 | 7.995 |
| Reciprocal lookup | lookup_time, lookup_high, lookup_channel | 9.065 |
| Half-up adjusted numerator | 17, 18, 23, 32, 35 | 8.844 |
| Timestamp and channel reciprocal products | 37, 34 | 7.770 |
| Sliced quotient, residual, exact correction to mean FFs | 12, 13 | 6.474 |
| Corrected mean into normalization DSPs | 53, 56 | 6.025 |
| Mean into normalization numerators | 41, 42 | 9.303 |
| Timestamp and channel constant scaling | 58, 55 | 8.516 |
| Normalization quotient slices and reconstruction | 44, 45, 49, 52 | 8.067 |
| Nearest-even, correction and saturation | 38, 39 | 7.106 |
| Feature data and enables | data_t_feature_reg, data_f_feature_reg, 5, 11 | 9.443 |
| Metadata registers and retirement | 3, 4, 7, 8, data_out_edges_reg, data_out_event_reg | 9.415 |
| FSM, counter and valid | 1, 2, 14, 16, 20, 40, 43, 46 | 8.947 |

Of 58 broad register/DSP groups, 44 returned finite paths. Twelve had no path and two (28 and 31) returned infinite slack at combinational DSP subpins with no path group. Those pins are unavailable as independent timed endpoints. The seven supplementary paths are finite.

## Diagnostics and preservation

Synthesis completed with zero errors and zero critical warnings. Its 28 warnings cover 24 package parameters treated as localparams, two trimmed unused residual widths and two unused sequential elements. Event valid is regenerated during SEND_OUTPUT. The s2_product_t_reg removal warning concerns redundant storage. Its registered product is visible in DSP PREG and paths 37 and 56. There were no reporting errors or critical warnings.

DRC lists six DPIP-2, two DPOP-3 and eight DPOP-4 recommendations for deeper DSP input, PREG and MREG pipelining. Methodology lists 812 TIMING-18 warnings for the external delays. OOC limits connectivity checks (23-814). Missing HD.CLK_SRC (38-242) prevents clock delay/skew estimation. Enumerating all DSP properties also produced 100 printed 12-8382 and 100 printed 17-69 diagnostics for inapplicable AIE and isolation/reconfiguration properties. No such properties were set. Mapping uses valid properties, path reports and synthesis records.

The initial inventory has 113 Git-untracked, non-ignored paths with byte hashes. The original fedora_hw_dev worktree stayed at 1a6ed2b39145cb7a26ec6261d585148b23fc0cb4 with its pre-existing 152 status entries unchanged. The timing index and tracked worktree stayed clean. See tags.txt, protected.sha256 and audit.log. The 16 earlier HW manifests include 27 Phase 3C.2 entries, 44 Phase 3C.3 entries, two fixture entries and four retrospective entries. All passed. Five copied manifests in tiny_pipelined_v1/manifests and all 12 tiny_pipelined_pool_v1 backup payloads passed under ~/MAINPROJECT/FPGA_BASELINE_BACKUPS. Original and backup integrated and pool DCPs matched respectively.

```text
839ae8e7cafe2f54f09d3adce9f30737f1a9bfafbaf9e00382511891244402f6
81316862e01dcc324eec49f1ee81e059915bc244304b1c2fa2d1d45025c66cd5
```

Phase 3C.1 recorded contemporaneous hashes only for its validator and arithmetic JSON. The retrospective hashes for its report and initial inventory describe their state on 2027-01-02. Phase 3C.3 recorded 85 initial paths and later enumerated 86 outside its subtree. Both records remain intact.

An unrelated SW/verification/edge_generator_randomized/SHA256SUMS.txt check from SW passed three of six entries. The compiled edge_generator.cpython-311-x86_64-linux-gnu.so and random_edge_precision_diagnostic.log are absent. data/dataset.py hashes to 7258b25cd565c65e529d5346bf2209347a44218b1c75a8691c21ac74b2d9d8ad instead of the historical 40b7d9de9bfeee9d5de159ffb1861504f28df1901cd1fd2c0e0bd422ff7ab92d. Its bytes match the golden tag and neither missing file was tracked there. None is an OOC input. No historical artifacts were repaired or regenerated.

Raw runs are ignored by Git but included in the repository-relative PHASE3C4_SHA256SUMS.txt. This manifest doubles as the complete payload inventory and excludes only itself. Preserve runs separately with the compact evidence for full verification. No prior manifests or RTL changed.
