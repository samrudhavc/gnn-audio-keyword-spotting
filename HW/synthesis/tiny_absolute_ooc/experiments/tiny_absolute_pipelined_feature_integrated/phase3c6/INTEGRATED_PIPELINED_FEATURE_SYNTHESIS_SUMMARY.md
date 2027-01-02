# Phase 3C.6 integrated optimized feature accelerator

## Identity and host gate

This run used the Phase 3C.5 experimental wrappers on fedora_tiny_timing_dev at 4f58cae96a13b58c3706720210f105caf39edf39. The comparison tag tiny-absolute-pipelined-pool-integrated-verified-v1 resolves to that HEAD. The protected [Phase 3B synthesis](../../tiny_absolute_pipelined_pool_integrated/INTEGRATED_PIPELINED_POOL_SYNTHESIS_SUMMARY.md) and [Phase 3C.4 standalone results](../../absolute_feature_timing_optimization/phase3c4/ABSOLUTE_FEATURE_PIPELINE_SYNTHESIS_SUMMARY.md) were read from disk. The protected designs were not resynthesized.

Before synthesis, GCC 15.3.1 built the unchanged host C classifier with C11, -O2, -ffp-contract=off, -Wall, -Wextra, -Werror and -lm. [Host evidence](PHASE3C5_HOST_CLASSIFIER_SUMMARY.md) records 2,052 checks and zero unexpected mismatches. All three Phase 3C.5 RTL inputs matched the stored references. Predictions 10, 18, 7 agree with the earlier host and both software paths. Labels are 10, 11, 7. The middle sample remains a model error. The maximum absolute FC2 difference was 7.65703125e-6 against a strict 1e-4 tolerance. This is a three-vector host test, without ARM execution or a dataset accuracy measurement.

## Design and procedure

The [ordered RTL list](rtl.list) contains 14 synthesizable sources beginning with graph_pkg from mnist_pkg.sv. The [memory list](weights.list) supplies four readmemh files in layer order. [Input SHA256 values](sources.sha256) cover both lists, each RTL file, each weight file, the XDC and the unchanged Phase 3C.4 monitor. The protected comparison modules, testbenches and host code are excluded. The top uses clk and active-high synchronous reset. The pipeline is

```text
accelerator_c5
  conv1_stage  frontend_c5
    graph  graph_c5
      u_edges_gen  edges_gen_tiny
      u_feature_gen  feature_gen_tiny_absolute_pipelined
        mean_pipe  tiny_absolute_mean_reciprocal
        normalize_pipe  tiny_absolute_q16_normalization
    conv1  convolution_tiny_conv1
      macs[0..7].mac  vector_multiplication_tiny
  conv2_stage / conv3_stage / conv4_stage  convolution_tiny_int8_bram_pipelined
    context_mem  tiny_context_memory_bram_param
  pool_stage  tiny_mean_pool_pipelined
    divider  tiny_bounded_divider_pipelined
```

Verified convolution input precisions are 16, 8, 8, 8 bits. Conv1 takes two graph coordinates plus two positional components. Output dimensions are 8, 16, 32, 64 with eight-bit feature outputs. Each INT8 stage uses its existing quantization parameters, 700 context entries and the two positional components. Pooling uses 64 channels, count width 15, sum width 22 and MAX_EVENTS 16384. No arithmetic, wrapper, parameter or weight was changed.

Vivado 2025.2 build 6299465 used the same in-memory OOC strategy as Phase 3B.6, general.maxThreads 1, default directive and `create_clock -name clk -period 10.000 [get_ports clk]`. The command template is

```tcl
synth_design -top accelerator_c5 -part xczu7ev-ffvc1156-2-e -mode out_of_context -flatten_hierarchy rebuilt -generic MAX_EVENTS=16384
```

The Tcl script appends the four CONV1_WEIGHTS through CONV4_WEIGHTS string generics resolved from weights.list. The full expanded command is in the synthesis log. All four absolute HW/mem_tiny/conv_N_weights.mem paths have successful Synth 8-3876 read messages. The runner validates the host and source manifests before launch. Each process runs under a directory lock with active-tool checks, a 6 GiB per-process virtual address limit and a 600 s timeout with 30 s termination grace. Resource minimums are 8 GiB available RAM, 4 GiB free swap, 15 GiB disk and 10,000 free inodes when reported. Btrfs reports no fixed inode total. Fresh local run directories contain their own scratch space, preflight, exact invocations, logs, status, GNU time output and sampled memory.csv. The first report session captures design-wide evidence and the mapped inventory. A second read-only session uses that inventory for detailed path queries. Neither reporting session runs synthesis.

## Behavioral context

The [Phase 3C.5 simulations](../PHASE3C5_INTEGRATED_FEATURE_VERIFICATION_SUMMARY.md) passed all 11 tests, including independent saturated input streams for 35,786 events across 28 samples and 454,047 connected edges. The measured graph latency rose from 70 to 75 cycles. Downstream service times were unchanged. The extra 5 cycles per event account for all 178,930 extra cycles, from 67,504,918 to 67,683,848 (+0.2651%). These are simulation cycles. This phase did not rerun that regression.

## Checkpoint and resources

Synthesis completed in 308 s with 43 warning messages, zero critical warnings and zero errors. The session took 331.63 s including startup and checkpoint preservation. The [10,019,564-byte synthesized DCP](runs/synth_20270102_204323/accelerator_c5.dcp) was written immediately after synth_design, before initial.rpt. Its SHA256 is `42fe24e043f8fa9fcf872ed329a7180caa3dd15e77ed9b5a9511028f6edbff7d`.

| Hierarchy | Phase 3B LUT | Phase 3C LUT | Phase 3B FF | Phase 3C FF | Phase 3C DSP |
|---|---:|---:|---:|---:|---:|
| Graph including feature | 2985 | 1971 | 2374 | 2559 | 9 |
| Feature alone within graph | 1569 | 372 | 861 | 1045 | 9 |
| Edge generator within graph | 1416 | 1599 | 1512 | 1513 | 0 |
| Conv1 core | 6398 | 6535 | 1730 | 1726 | 32 |
| Conv2 | 3826 | 3827 | 2058 | 2058 | 3 |
| Conv3 | 5299 | 5299 | 2458 | 2458 | 3 |
| Conv4 | 9264 | 9295 | 3239 | 3239 | 3 |
| Pool | 2609 | 2609 | 2387 | 2387 | 0 |

Nested rows overlap. [Initial utilization](runs/synth_20270102_204323/initial.rpt) includes wrapper-local logic. The protected standalone → optimized standalone feature delta predicted 29,193 LUTs and 14,489 FFs. The integrated result differs by +356 LUTs and −60 FFs. The 14.5 BRAM36 equivalents and 50 DSPs match the estimates. Specifically, feature LUTs dropped 1,197 in the rebuilt hierarchy, while edge logic rose 183, Conv1 rose 137 and Conv2/4 together rose 32. Wrapper-local mapping accounts for the remaining LUTs. The integrated feature has 57 fewer FFs than the 1,102 standalone result, all in normalize_pipe (69 vs 126). These are measured allocation differences under integrated optimization. They do not establish an RTL behavior change.

Phase 3C.4 standalone recorded 380 LUTs, 47 CARRY8, 9 DSPs, +6.025 ns setup slack, zero TNS, +0.058 ns hold slack and a 3.657 ns, 12-level worst path. The prior integrated worst path from `conv1_stage/graph/u_feature_gen/num_edges_reg[2]/C` to `conv1_stage/graph/u_feature_gen/quotient5/DSP_A_B_DATA_INST/A[0]` had 73 LUTs, four CARRY8, 3.147 ns logic and 14.665 ns estimated routing.

## Integrated comparison

[Comparison CSV](evidence/comparison.csv) and [JSON](evidence/comparison.json) use the original Phase 2 recovery_20261228_210512, Phase 3A run_20261229_164807 and Phase 3B run_20270101_01 utilization and timing reports. Times are synth_design seconds from the recorded summaries or Tcl timer. Memory is GNU time peak process RSS for each synthesis session. Host load and session details vary.

| Metric | Phase 2 BRAM | Phase 3A INT8 | Phase 3B pool | Phase 3C feature | C minus B |
|---|---:|---:|---:|---:|---:|
| LUTs | 31961 | 30852 | 30381 | 29549 | −832 (−2.74%) |
| Logic LUTs | 31257 | 30148 | 29677 | 28845 | −832 (−2.80%) |
| LUTRAM | 704 | 704 | 704 | 704 | 0 |
| FF | 12919 | 13852 | 14248 | 14429 | +181 (+1.27%) |
| CARRY8 | 2450 | 2396 | 2303 | 2201 | −102 (−4.43%) |
| RAMB36E2 / RAMB18E2 | 14 / 1 | 14 / 1 | 14 / 1 | 14 / 1 | 0 |
| BRAM36 equivalents | 14.5 | 14.5 | 14.5 | 14.5 | 0 |
| URAM | 0 | 0 | 0 | 0 | 0 |
| DSP48E2 | 43 | 43 | 43 | 50 | +7 (+16.28%) |
| WNS, ns | −16.042 | −8.928 | −8.131 | −4.903 | +3.228 |
| TNS, ns | −28759.766 | −5229.615 | −658.297 | −569.805 | +88.492 |
| Failing setup pins | 2445 | 653 | 141 | 128 | −13 (−9.22%) |
| Timed setup pins | 30807 | 32828 | 33611 | 34502 | +891 |
| Worst data, ns | 25.937 | 18.909 | 17.812 | 14.884 | −2.928 (−16.44%) |
| Logic levels | 128 | 98 | 77 | 69 | −8 |
| Synthesis seconds | 274 | 283 | 274 | 308 | +34 |
| Peak RSS, KiB | 3593284 | 3602244 | 3603740 | 3671068 | +67328 |

The design meets the technical synthesis criteria. **The 10 ns setup target fails.** TNS magnitude decreased 13.44%. Worst-path comparisons span different paths. No measured frequency or physical timing closure follows from this synthesis.

## Timing, coverage and bottleneck

The [worst setup path](runs/report_20270102_204902/worst_max.rpt) starts at `conv1_stage/conv1/slot_reg[3]/C` and ends at `conv1_stage/conv1/macs[3].mac/output_matrix_reg[0]/D`. The 14.884 ns data path has 6.305 ns logic (42.36%) and 8.579 ns estimated routing (57.64%). Its 69 levels are 34 CARRY8, 4 LUT2, 5 LUT3, 4 LUT4, 7 LUT5, 9 LUT6 and six DSP subcell levels. These subcell levels belong to one DSP48E2 on this path. [All 128 failing endpoint pins](runs/report_20270102_204902/violations.tsv) share the same launch pin, with 64 D and 64 synchronous R pins on the eight eight-bit MAC output banks. These are 64 distinct registers. R pin timing includes synthesized synchronous control logic. It does not establish an external reset timing violation.

[Conv1 RTL](../../../../../../HW/src/convolution_tiny_conv1.sv) selects relative position using slot, offset and quant_position(offset+100,200) for feature 3. [The vector MAC](../../../../../../HW/src/vector_multiplication_tiny.sv) computes products, bias accumulation, Q32 scaling, rounding and saturation before registering the byte. The detailed worst path reaches macs[3].mac/quotient5/DSP_MULTIPLIER_INST. The synthesis log gives its B constant as 0x2140. Lane 3's high 16-bit weight is 0x8b5e, or 35678, and 35678 − 27166 = 8512 = 0x2140. [All 32 constants](conv1_mapping.csv) match in 18-bit representation using input indices 0–3 against quotient8 through quotient5. This connects the failure to the slot-dependent channel-position path feeding the MAC. Names such as quotient5 alone do not imply a divider. Delay cannot be apportioned exactly between source operators after optimization.

The [hold report](runs/report_20270102_204902/worst_min.rpt) gives WHS +0.051 ns, THS 0 and 0/34,502 failing pins. The worst hold path runs from conv1_stage/conv1/freq_reg_reg[2]/C to conv1_stage/conv1/context_freq_reg_0_63_0_6/RAMC/I with 0.132 ns data delay. The separate +4.458 ns value is pulse-width slack. The 51 ps pre-route hold margin warrants rechecking after routing. [Verbose check_timing](runs/report_20270102_204902/coverage.rpt) reports zero internal unconstrained endpoints, missing clocks or loops. Only clk is constrained. There are 34 external input and 3,032 output bits without I/O delays, expected for this OOC boundary. No valid timing exceptions were found.

## Mapping and warnings

The memory report and hierarchy confirm 700×64, 700×128 and 700×256 simple-dual-port payload arrays. Conv2 uses two RAMB36E2, Conv3 four, Conv4 seven plus one RAMB18E2. Their source uses clocked reads and writes with separate validity state. A further RAMB36E2 mapped at the top under partial_sum_reg_reg[2][7]_i_75 has no proven semantic attribution here. Distributed memory also includes the graph timestamp and Conv1 contexts. Vivado reports 88 RAM64M8 cells, accounting for 704 LUTRAM LUTs.

The synthesis session printed 24 package-localparam messages, two residual width trims, 12 unused register removals, four edge timestamp block-RAM attribute fallbacks and one zero replication count in the existing bounded pool divider (DIV_WIDTH equals SUM_WIDTH). The timestamp product's redundant sequential element is trimmed while the mapped DSP retains PREG. No latches were inferred. DRC reports 36 DPIP-2, 43 DPOP-3 and 49 DPOP-4 DSP pipeline advisories. Methodology reports 15 SYNTH-6 memory pipeline warnings, three SYNTH-10 wide multipliers, 128 TIMING-16 setup warnings and 1,000 reported TIMING-18 checks. The external delay counts above use check_timing. OOC limits connectivity DRC coverage and unset HD.CLK_SRC prevents clock insertion/skew estimation.

## Scoped timing and arithmetic evidence

[All 76 paths](evidence/scopes.csv) include source and destination pins, slack, data, logic and estimated routing delays, level counts, primitive mix and raw report path. [Selectors and counts](runs/scope_20270102_205058/status.tsv) record actual mapped matches. Every query returned a finite setup path. The groups overlap and are not additional failing endpoints. Broad through-cell queries can include neighboring logic. For example, Conv3 and Conv4 context hierarchy queries reach position registers. Their results cannot isolate BRAM delay. The external ready output has no I/O delay budget. Internal acceptance and enable paths below cover the corresponding synchronous control.

| Selected paths | Worst slack, ns | Meaning |
|---|---:|---|
| Edge generator / graph transaction flag | +7.454 / +8.313 | Graph construction / ownership |
| Accumulation t / f | +8.116 / +7.995 | Sum D pins |
| Half-up numerator t / f | +9.276 / +9.304 | Count to adjusted input FFs |
| Reciprocal lookup t / f | +9.065 / +9.112 | Shared LUT5s to DSP inputs |
| Reciprocal product t / f | +7.770 / +8.452 | Registered product boundary |
| Residual and correction t / f | +6.988 / +6.474 | Through multiplier to mean FF |
| Mean to normalization t / f | +6.514 / +6.025 | DSP input boundary |
| Q16 scaling t / f | +8.516 / +8.516 | DSP products |
| Q16 residual t / f | +8.067 / +8.111 | Multiply-subtract output |
| Nearest-even result t / f | +7.106 / +7.306 | Includes final selection and clipping |
| Feature retirement t / f | +9.719 / +9.719 | Feature data pins |
| Conv1 slot/channel / edge dt | −4.903 / −3.140 | Through identified positional multipliers |
| Conv1 context frequency / time | +1.268 / +1.286 | Through distributed RAM to MAC |
| Conv1 MAC D / R / CE | −4.903 / −4.460 / +6.966 | Data, synchronous clear and enable |
| Conv1 max register D | +9.568 | Data into maxima |
| INT8 Conv2 / 3 / 4 | +2.569 / +2.301 / +2.270 | Time or channel position register D |
| Pool enable / divider remainder / retirement D | +7.868 / +8.666 / +8.110 | Enable is worst overall pool path |
| Input gate / outstanding | +8.286 / +8.735 | Edge event CE / outstanding D |
| Edge to feature / feature to Conv1 | +9.719 / +9.719 | Event and feature register transfers |
| Conv1→2 / 2→3 / 3→4 valid | +9.131 / +9.069 / +9.083 | Receiver enables |
| Conv4→pool valid / feature to error D | +9.116 / +8.181 | Control and overflow handling |

The independent dt path starts at `conv1_stage/conv1/edges_reg_reg[3][dt][11]/C`, passes through lane 3 quotient6 (weight 0x2513) and reaches the same worst MAC D pin. Its 65 levels take 13.121 ns (6.057 logic, 7.064 estimated routing). It shares the endpoint with the worse slot path, explaining its absence from a one-path-per-endpoint list.

The [DSP properties](runs/report_20270102_204902/dsp.tsv), [lookup connections](runs/scope_20270102_205058/rom.tsv) and [mapped inventory](runs/report_20270102_204902/cells.tsv) confirm five mean DSPs and four normalization DSPs. Vivado inferred 32×25 and 32×14 LUT ROMs. The 25 shared LUT5s reside at conv1_stage/g0_b*, with 14 driving channel product inputs. The timestamp product uses two cascaded DSPs with a 17-bit partial-product shift. Channel uses one. Each residual reconstruction uses a multiply-subtract DSP and surrounding correction logic. The two product PREGs, registered normalization inputs, four normalization PREGs and final feature FFs retain arithmetic boundaries. Constant scaling uses 68718 and 95868 followed by denominator products with 1,000,000 and 700. Upper-product bit extraction and individual rounding subexpressions have no independent timed register endpoints.

The old 77-level feature path and its quotient5 endpoint are gone from the feature hierarchy. Its worst integrated path now matches standalone at 3.657 ns, 12 levels and +6.025 ns slack through channel correction into the normalization DSP. No comparable feature divider remains. The separate existing pool divider retains all eight registered bit stages. Conv1 still has combinational positional logic and four unpipelined multiplier DSPs per lane. Conv2–4 have three DSPs each. No DSPs are allocated to the pool.

## Session evidence and reproduction

All sessions exited 0 on 2027-01-02 local time (UTC+05:30), with no failed attempts. The [telemetry CSV](evidence/telemetry.csv) uses KiB and sampled tree peaks. RSS can double-count shared pages. GNU time and sampled tree swap were zero. System swap counters include unrelated activity. The virtual address cap applies per process, not to the sum of the process tree.

| Session | Start–end | Available RAM / free swap / disk, KiB | GNU peak RSS | Tree RSS / PSS | System swap pages in / out |
|---|---|---|---:|---|---|
| Synthesis | 20:43:25–20:48:56 | 10526900 / 8388356 / 54072508 | 3671068 | 7873432 / 6885676 | 583 / 22916 |
| Reports | 20:49:04–20:50:16 | 9883136 / 8293572 / 54058916 | 3714204 | 3728272 / 3712132 | 9 / 0 |
| Scopes | 20:50:59–20:52:20 | 10273108 / 8293620 / 54051536 | 3708592 | 3721084 / 3706425 | 107 / 0 |

Commands below use this directory as working directory. The recorded checkpoint and session names identify this run. Use fresh paths for new evidence.

```bash
python3 -B host.py
bash run_integrated_feature_ooc.sh synth
dcp=runs/synth_20270102_204323/accelerator_c5.dcp
bash run_integrated_feature_ooc.sh report "$dcp"
bash run_integrated_feature_ooc.sh scope "$dcp"
python3 -B extract.py synth_20270102_204323 report_20270102_204902 scope_20270102_205058 evidence_new
bash audit.sh
```

## Integrity and recommendations

The [initial inventory](initial_paths.txt) and initial.sha256 cover 182 pre-existing non-ignored untracked files. The inherited audit verifies all four tags, prior hardware manifests, the 123 Phase 3C.4 payloads, 47 Phase 3C.5 payloads, 41 raw entries, earlier DCPs, external backups, weights, classifiers, fixtures and captures. It compares the original fedora_hw_dev worktree's existing status at 1a6ed2b and checks the timing index and tracked files. The Phase 3C.1 report and inventory hashes are retrospective. Only its validator and result JSON had contemporaneous hashes. The earlier 85 versus 86 path discrepancy remains documented. The unrelated SW randomized edge manifest still lacks its historic Python extension and diagnostic log, and its dataset.py digest is stale. The current dataset.py matches the golden tag. No previous artifact was repaired or replaced.

For Phase 3C.7, after approval, retain compact source lists, hashes, wrapper provenance, verification evidence and comparison tables. Preserve the DCP and full reports in a separate verified backup before selecting Git candidates. The run tree is ignored locally but included in PHASE3C6_SHA256SUMS.txt. Verify both manifests from the repository root.

For a subsequent Phase 3D.1 investigation, trace both Conv1 positional paths into the MAC data and synchronous clear pins. Separate slot-dependent channel preparation and dt scaling from the shared arithmetic and saturation logic. Compare any future proposal against the protected integer rounding, saturation, max aggregation and transaction protocol before considering RTL changes. No baseline preservation, Conv1 changes, placement, routing or bitstream generation were performed.
