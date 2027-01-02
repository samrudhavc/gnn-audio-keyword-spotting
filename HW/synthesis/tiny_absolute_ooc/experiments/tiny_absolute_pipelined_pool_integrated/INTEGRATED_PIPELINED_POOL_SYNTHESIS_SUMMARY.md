# Phase 3B.6 — Integrated pipelined pooling synthesis

## Baseline and scope

- Worktree: `fedora_tiny_timing_dev`, HEAD `29984618b8c27cd5c2331b519bd9aa4de792ab0c`.
- Protected tags remain: `tiny-absolute-rtl-verified-v1` (`46c462ed1dfd25086ad23c46fab61f271ab4cd83`), `tiny-absolute-bram-integrated-verified-v1` (`1a6ed2b39145cb7a26ec6261d585148b23fc0cb4`), and `tiny-absolute-pipelined-integrated-verified-v1` (`29984618b8c27cd5c2331b519bd9aa4de792ab0c`).
- Top: `tiny_graph_pool_absolute_pipelined_pool`, the exact Phase 3B.5 behaviorally verified integrated top.
- Device/tool: `xczu7ev-ffvc1156-2-e`, Vivado 2025.2 (build 6299465).
- OOC clock: `clk`, 10.000 ns. No input or output delays were added.
- The source RTL, weights, checkpoints, classifier parameters, references, and captures were not modified.

## Host classifier verification closure

The unchanged host C classifier consumed the three actual Phase 3B.5 integrated RTL pooled captures. The separate report is `PHASE3B5_HOST_CLASSIFIER_SUMMARY.md`, and its 12-entry checksum manifest is `PHASE3B5_HOST_CLASSIFIER_SHA256SUMS.txt`.

- 192 pooled bytes matched the immutable integer and PyTorch references.
- 1,470 numeric/classifier checks, zero errors at tolerance `1e-4`.
- Maximum logit difference: `7.6571e-6`.
- Predictions matched the protected Phase 3A result for all three samples: sample 0 `10`, sample 1 `18`, sample 2 `7`. Sample 1 is a model miss for label 11, identical to the protected baseline, not a numerical mismatch.
- Phase 3B.5's full-profile overflow test passed: 16,384 accepted events followed by an accepted 16,385th event produced the matching stable zero-vector/error result; reset then recovered on a distinguishable valid sample.

## Synthesis configuration and dependencies

The checkpoint-first runner uses one Vivado process, one synthesis thread, `-mode out_of_context`, `-flatten_hierarchy rebuilt`, a 6 GiB process virtual-address limit, repository-local `TMPDIR`, and a 600-second synthesis/report timeout. The checkpoint is written immediately after successful `synth_design`; the reporting session only opens that DCP. Exact commands:

```bash
bash HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/run_integrated_pool_ooc.sh synth run_20270101_01
bash HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/run_integrated_pool_ooc.sh report run_20270101_01
```

The explicit synthesis source allowlist is:

1. `HW/src/mnist_pkg.sv`
2. `HW/src/edges_gen_tiny.sv`
3. `HW/src/feature_gen_tiny_absolute.sv`
4. `HW/src/generate_graph_tiny_absolute.sv`
5. `HW/src/vector_multiplication_tiny.sv`
6. `HW/src/convolution_tiny_conv1.sv`
7. `HW/src/tiny_graph_conv1_absolute.sv`
8. `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/tiny_context_memory_bram_param.sv`
9. `HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/convolution_tiny_int8_bram_pipelined.sv`
10. `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/tiny_bounded_divider_pipelined.sv`
11. `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/tiny_mean_pool_pipelined.sv`
12. `tiny_graph_pool_absolute_pipelined_pool.sv`

The 10 ns constraint is `HW/synthesis/tiny_absolute_ooc/clock_10ns.xdc`. Testbenches, the protected comparison top, golden pooling, unused legacy convolutions, and simulation sources were not included. All four `$readmemh` weight files reported successful reads and the `CONV[1-4]_WEIGHTS` generics resolved to their actual `HW/mem_tiny/conv_[1-4]_weights.mem` paths.

Conv1: 4 inputs, 8 outputs, input ZP 0, weight ZP 27166, output ZP 123, Q32 multiplier 229. Conv2: 8+2 inputs, 16 outputs, context 700×64, ZPs 123/131/147, input scale 261778656, multiplier 62865412. Conv3: 16+2 inputs, 32 outputs, context 700×128, ZPs 147/114/135, input scale 302987200, multiplier 45890364. Conv4: 32+2 inputs, 64 outputs, context 700×256, ZPs 135/119/118, input scale 263328320, multiplier 48936452. Pooling: 64 unsigned 8-bit features, `MAX_EVENTS=16384`, `COUNT_WIDTH=15`, `SUM_WIDTH=22`.

SHA-256 of trained weight memories:

| File | SHA-256 |
|---|---|
| `conv_1_weights.mem` | `97a4408eef2cd89f61a731dde14533833aca2c997016d8bf96357e3b7d1ffb69` |
| `conv_2_weights.mem` | `792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183` |
| `conv_3_weights.mem` | `85ab9b434580a09d1301d8b347891b4b790cdd5b5dcb4412e1b2918474e33506` |
| `conv_4_weights.mem` | `a9e404d30b0b72fd996befbf4b9c129888ce9050938b8237a27a6a948c7c62e9` |

The protected Tiny checkpoint hashes are: float `a394cf54c273a23cdef1c83861090849a99ccd79c549bcfa75aa8372d94ecb5a`, calibrated `375ece2c766b10879c0bc98c548bbe36c7df57c3d1175cc948f2c6416ab3d2b4`, and quantized `944c4e7319411d8d687dd57ff41a99f33e90ecdac4ea39928f29a725e88e60e7`. The classifier parameter header SHA-256 is `7f0f83e4960af95e3d5c9db10b546a33c3d29d590985dcc0c6794ab856200993`. The new integrated top, pipelined engine, BRAM context, divider, and pool source hashes are respectively `61f4601682cc0d95f4a764d6ae1af73ca58722058b1b2d7013e110d08c77687c`, `72b622582ec595558ca94880c9d2e486ba9464848626e4571b5cbc889ebf2bd2`, `b7a271f82b0bfc1eea5d2c566f897332a9cbb65cb3f76bca37a0760eae13368c`, `1728ad99a673ca09d544e9c1574f2e824347a61263806ff0e7c89001f65da613`, and `3a3bd409a5f7419e2de3c3bc8f27ae3391e4c037e60803c1fa8ce49d5ce64a2f`. The source hashes for the remaining protected graph/Conv1 modules, full source allowlist, immutable fixtures, actual captures, DCP, and reports are in the portable `PHASE3B6_SHA256SUMS.txt`. Existing Phase 3A/3B manifests were left unchanged and reverified.

The shared synthesis `README.md` and `results/MODULE_SUMMARY.md` are covered by the Phase 3A7 checksum manifest, and the experiment README is covered by the Phase 3B.5 manifest. They remain byte-for-byte unchanged; this new phase summary and comparison data provide the Phase 3B.6 documentation.

## Synthesis result

Synthesis completed normally. `synth_design` took 274 seconds; the synthesis Vivado session took 4:54.34 wall time including startup and checkpoint save. There were zero synthesis errors and zero critical warnings; Vivado reported four ordinary warning classes. The separate checkpoint-only reporting session completed in about 1:35. Its first attempt stopped on a report-script naming assumption (the stored Vivado design name has the `checkpoint_..._synth` prefix); no synthesis was repeated, the checker was corrected, and the successful report session used the same saved DCP.

| Resource | Integrated Phase 3B.6 | ZCU104 part capacity | Utilization |
|---|---:|---:|---:|
| LUT | 30,381 | 230,400 | 13.19% |
| Logic LUT | 29,677 | 230,400 | 12.88% |
| LUTRAM | 704 | 101,760 | 0.69% |
| FF | 14,248 | 460,800 | 3.09% |
| CARRY8 | 2,303 | 28,800 | 8.00% |
| RAMB36E2 | 14 | 312 | 4.49% |
| RAMB18E2 | 1 | 624 | 0.16% |
| BRAM36 equivalents | 14.5 | 312 | 4.65% |
| URAM | 0 | 96 | 0% |
| DSP48E2 | 43 | 1,728 | 2.49% |

Vivado reports the Conv2 context payload as two RAMB36E2, Conv3 as four RAMB36E2, and Conv4 as seven RAMB36E2 plus one RAMB18E2. These exact memories are listed as 700×64, 700×128, and 700×256 in `ram_utilization.rpt`. The hierarchy also contains one additional RAMB36E2 under the generated name `partial_sum_reg_reg[2][7]_i_75`; its semantic source is not asserted here. The aggregate is 14 RAMB36E2 plus one RAMB18E2. The edge-generator timestamp array is reported as LUTRAM. All four trained weight files were read successfully. The additional inferred RAM is left semantically unattributed and is not labeled a weight ROM.

## Timing and DRC

At the 10 ns clock-only OOC constraint:

- WNS: **−8.131 ns**.
- TNS: **−658.297 ns**.
- Failing setup endpoints: **141 / 33,611** (0.420%).
- Hold: worst slack **+0.051 ns**, zero failing hold endpoints.
- Unconstrained internal maximum-delay endpoints: **0**.
- Missing input delays: 34; missing output delays: 3,032. These are external interface limitations, not unconstrained internal endpoints.
- Overall worst path: `conv1_stage/graph/u_feature_gen/num_edges_reg[2]/C` → `conv1_stage/graph/u_feature_gen/quotient5/DSP_A_B_DATA_INST/A[0]`.
- Data-path delay: **17.812 ns** (logic 3.147 ns, estimated route 14.665 ns); **77** logic levels (4 CARRY8, 45 LUT5, 27 LUT6, 1 LUT2).
- The full timing-detail listing gives a 9.711 ns required time and 17.842 ns arrival time (slack −8.131 ns); clock-path skew is +0.013 ns and clock uncertainty is 0.035 ns.

The original mean-pool critical path is eliminated. The integrated pool scope has +7.868 ns worst setup slack; the bounded-divider-stage scope has +8.110 ns and pool retirement +8.145 ns. Scoped Conv2/Conv3/Conv4 worst slacks are +2.569/+2.301/+2.117 ns. The separate `graph_wrapper` scope has no matching cell after hierarchy rebuilding and is explicitly marked empty; the feature and Conv1 scopes both include the actual graph-feature path above. This is pre-placement synthesis timing, not timing closure or routed timing.

DRC found zero errors and 118 warnings: 32 DSP input-pipeline advisories, 43 DSP PREG advisories, and 43 DSP MREG advisories. Methodology reporting also notes 15 RAM output-register advisories, three wide-multiplier advisories, 139 large setup-violation checks, and missing I/O delays. The synthesis log's four warning classes include package parameters treated as localparams, a zero replication count in the bounded divider, unused sequential bits removed, and the graph edge timestamp `ram_style="block"` request falling back to LUTRAM. No latches were inferred. These warnings are preserved in the detailed logs; none was silently waived.

## Comparison with Phase 3A

| Metric | Phase 3A integrated | Phase 3B.6 | Change |
|---|---:|---:|---:|
| LUT | 30,852 | 30,381 | −471 (−1.53%) |
| Logic LUT | 30,148 | 29,677 | −471 (−1.56%) |
| LUTRAM | 704 | 704 | 0 |
| FF | 13,852 | 14,248 | +396 (+2.86%) |
| CARRY8 | 2,396 | 2,303 | −93 (−3.88%) |
| RAMB36 / RAMB18 | 14 / 1 | 14 / 1 | unchanged |
| DSP48E2 | 43 | 43 | unchanged |
| WNS (ns) | −8.928 | −8.131 | +0.797 ns |
| TNS (ns) | −5,229.615 | −658.297 | violation magnitude down 87.41% |
| Failing setup / total | 653 / 32,828 (1.99%) | 141 / 33,611 (0.42%) | 512 fewer (78.41% fewer) |
| Worst data delay | 18.909 ns | 17.812 ns | −1.097 ns (−5.80%) |
| Worst logic levels | 98 | 77 | −21 |
| Pool finalization | 64 cycles | 73 cycles | +9 cycles |

The measured integrated resources are close to, but not identical to, the prior standalone-delta estimate (30,365 LUT, 14,251 FF, 2,303 CARRY8, 14 RAMB36, 1 RAMB18, 43 DSP). Actual differences are +16 LUT, −3 FF, and zero for the other listed resources. The estimate was not a measured integrated result.

For context only, the paper reports Tiny at 34,474 LUT, 23,713 FF, 28 BRAM36-equivalents, 106 DSP, and 200 MHz.

| Resource | Paper | This OOC synthesis | Difference |
|---|---:|---:|---:|
| LUT | 34,474 | 30,381 | −4,093 (−11.87%) |
| FF | 23,713 | 14,248 | −9,465 (−39.91%) |
| BRAM36 equivalents | 28 | 14.5 | −13.5 (−48.21%) |
| DSP | 106 | 43 | −63 (−59.43%) |

The implementations use different microarchitectural parallelism, so resource counts are contextual rather than a controlled head-to-head. This synthesis does not demonstrate 200 MHz, routed timing, physical deployment, power, or FPGA classification accuracy. The 88.2951% number is the existing full-SHD hardware-aligned integer software-reference accuracy, not a measurement from physical FPGA hardware.

## Runtime and checkpoint

Synthesis session `/usr/bin/time`: 3,603,740 KiB peak process RSS, 4:54.34 elapsed, exit 0. Vivado's internal peak was 4,311.887 MiB. Aggregate process-tree telemetry peaked at 11,756,000 KiB VSS, 7,803,908 KiB RSS, and 6,813,958 KiB PSS. The process resource report records zero process swap operations. System-wide `pswpin/pswpout` counters changed during the run, so those changes are not attributed to Vivado. Reporting-session aggregate peaks were 5,310,736 KiB VSS, 3,747,224 KiB RSS, 3,731,012 KiB PSS.

Checkpoint: `results/synthesis/run_20270101_01/tiny_graph_pool_absolute_pipelined_pool_synth.dcp`, 10,095,796 bytes, SHA-256 `839ae8e7cafe2f54f09d3adce9f30737f1a9bfafbaf9e00382511891244402f6`. It is a local generated binary and is not staged or committed. Full logs, utilization, RAM, timing, clock, DRC, methodology, and scoped reports remain alongside it under that run directory.

The protected Phase 3A integrated checkpoint backup remains 10,120,045 bytes with SHA-256 `82e20f9f9f1fee8eeae6ab709f9644117708bcc0e0836928f611f7599eb44262`; the Phase 3B.4 standalone pool checkpoint remains 988,003 bytes with SHA-256 `81316862e01dcc324eec49f1ee81e059915bc244304b1c2fa2d1d45025c66cd5`.

## Phase 3C handoff

The next evidence-based investigation target is the absolute feature-generator mean arithmetic path, currently the overall critical path. The timing report attributes the path to the feature generator's quotient arithmetic and its route-heavy cone; Conv2–Conv4 and optimized pooling have positive scoped slack. Any future changes should preserve exact feature/reference behavior, use the existing reset/handshake regression, and be evaluated with new OOC and integrated checkpoints. No such optimization was started here.
