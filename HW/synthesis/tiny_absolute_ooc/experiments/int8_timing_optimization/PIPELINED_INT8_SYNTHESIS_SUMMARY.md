# Phase 3A.4 — Pipelined INT8 standalone OOC synthesis

Date: 2026-12-29. Vivado 2025.2 build 6299465. Part: `xczu7ev-ffvc1156-2-e`.

## Baseline and method

Worktree `/home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-timing`, branch `fedora_tiny_timing_dev`, protected baseline `1a6ed2b39145cb7a26ec6261d585148b23fc0cb4`. The peeled `tiny-absolute-bram-integrated-verified-v1` tag targets that commit; `tiny-absolute-rtl-verified-v1` targets `46c462ed1dfd25086ad23c46fab61f271ab4cd83`. The original `fedora_hw_dev` worktree was not used or modified.

Phase 3A.3 passed all 15 layer/dataset combinations: 107,358 layer-event transactions, 54,861,296 arithmetic tokens issued and retired, 8,016,064 feature-byte comparisons against the BRAM baseline and integer oracle, 291,230,683 checks, zero errors.

Each profile used the generalized-BRAM baseline method: in-memory project, `synth_design -mode out_of_context -flatten_hierarchy rebuilt`, `clock_10ns.xdc` with one 10 ns clock and no I/O delays, `general.maxThreads=1`, 6 GiB virtual-address limit, 300-second timeout, and per-run repository-local `TMPDIR`. The explicit RTL allowlist was `HW/src/mnist_pkg.sv`, `tiny_context_memory_bram_param.sv`, and `convolution_tiny_int8_bram_pipelined.sv`. Exact baseline generics and the corresponding trained weight file were supplied. A DCP was written immediately after successful `synth_design`, before detailed reports.

Per-profile evidence is under `results/pipelined_synthesis/{conv2,conv3,conv4}/run_20261229_01/`: source/weight hashes and preflight in `run_environment.txt`; `/usr/bin/time -v` output in `resource_usage.txt`; full tool transcript in `vivado.log`; compact utilization, RAM, setup/hold timing, critical-path, clock, check-timing, logic-level, and DRC reports beside them. DCPs, full logs, and temporary directories remain local and are excluded by this experiment's `.gitignore`.

## Exact layer profiles

| Layer | Feature inputs + position | Outputs | Input / weight / output ZP | Input scale Q32 | Requant multiplier Q32 | Context | Weight image |
|---|---:|---:|---:|---:|---:|---:|---|
| Conv2 | 8 + 2 | 16 | 123 / 131 / 147 | 261778656 | 62865412 | 700 × 64 bits | `HW/mem_tiny/conv_2_weights.mem` |
| Conv3 | 16 + 2 | 32 | 147 / 114 / 135 | 302987200 | 45890364 | 700 × 128 bits | `HW/mem_tiny/conv_3_weights.mem` |
| Conv4 | 32 + 2 | 64 | 135 / 119 / 118 | 263328320 | 48936452 | 700 × 256 bits | `HW/mem_tiny/conv_4_weights.mem` |

All retain the 40-bit accumulator, 72-bit requantization product, context depth 700, signed position/quantization arithmetic, and low-byte-first trained weight layout. Weight hashes: Conv2 `792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183`; Conv3 `85ab9b434580a09d1301d8b347891b4b790cdd5b5dcb4412e1b2918474e33506`; Conv4 `a9e404d30b0b72fd996befbf4b9c129888ce9050938b8237a27a6a948c7c62e9`.

## Results and comparison

| Layer | Engine | LUT / LUTRAM | FF | RAMB36 / RAMB18 | DSP48E2 | CARRY8 | WNS / TNS (ns) | Setup failing / total | Data delay (logic + estimated route) | Levels | Hold worst / failing |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Conv2 | Generalized baseline | 4129 / 0 | 1839 | 3 / 0 | 3 | 278 | -8.281 / -1939.530 | 256 / n/r | 18.176 ns | 87 | n/r |
| Conv2 | Pipelined | 3939 / 0 | 2058 | 3 / 0 | 3 | 277 | +2.589 / 0 | 0 / 3841 | 7.392 ns (2.557 + 4.835) | 34 | +0.073 ns / 0 |
| Conv3 | Generalized baseline | 5987 / 0 | 2163 | 4 / 0 | 3 | 403 | -12.371 / -5889.650 | 512 / n/r | 22.266 ns | 106 | n/r |
| Conv3 | Pipelined | 5680 / 0 | 2454 | 4 / 0 | 3 | 392 | +1.841 / 0 | 0 / 4675 | 8.140 ns (2.971 + 5.169) | 37 | +0.073 ns / 0 |
| Conv4 | Generalized baseline | 9743 / 0 | 2814 | 7 / 1 | 3 | 596 | -16.536 / -16149.866 | 1024 / n/r | 26.431 ns | 126 | n/r |
| Conv4 | Pipelined | 9405 / 0 | 3239 | 7 / 1 | 3 | 556 | +2.503 / 0 | 0 / 6347 | 7.478 ns (2.927 + 4.551) | 34 | +0.053 ns / 0 |

Worst data-path delay fell 59.33%, 63.44%, and 71.71% for Conv2, Conv3, and Conv4. WNS improved by 10.870 ns, 14.212 ns, and 19.039 ns. LUT totals fell by 190 (4.60%), 307 (5.13%), and 338 (3.47%); FF totals rose by 219 (11.91%), 291 (13.45%), and 425 (15.10%). CARRY8 changed by −1, −11, and −40. BRAM and DSP counts did not change. Added pipeline state is consistent with the FF growth; no further area attribution is claimed.

Vivado's report lists capacities of 230,400 CLB LUTs, 460,800 CLB registers, 312 RAMB36 tiles (624 RAMB18), 96 URAM, 1,728 DSPs, and 28,800 CARRY8. Pipelined utilization is LUT/FF/RAMB36+18/DSP/CARRY8: Conv2 1.71%/0.45%/0.96%/0.17%/0.96%; Conv3 2.47%/0.53%/1.28%/0.17%/1.36%; Conv4 4.08%/0.70%/2.40%/0.17%/1.93%. These are separate OOC modules, not an integrated accelerator total.

### Memory and arithmetic

Final RAM reports identify `context_mem/payload_mem` as the 700-word synchronous payload: Conv2 uses two RAMB36E2s (1024×36 and 1024×28 slices); Conv3 uses four RAMB36E2s; Conv4 uses seven RAMB36E2s plus one RAMB18E2 (1024×4 slice). No context payload became LUTRAM. Conv2 has one additional RAMB36E2 in total utilization, listed under an instantiated generated `partial_sum_reg...` name; the report does not establish a safe semantic attribution. Conv3 total BRAM equals its four context blocks; Conv4 total equals its eight context slices. No URAM was used.

The trained `weight_words` ROM is reported LUT-mapped; no weight-ROM BRAM is claimed. Final mapping has three DSP48E2s per profile. CARRY8 counts are 277/392/556. The registered position preparation, four grouped partial sums, accumulator, requantization register, and ordered max retirement remain present. DSP MREG/PREG advisories remain in DRC.

## Critical paths and constraint coverage

| Layer | Startpoint → endpoint | Delay (logic / estimated route) | Levels | Supported attribution |
|---|---|---:|---:|---|
| Conv2 | `edges_reg_reg[3][dt][0]/C` → `position_time_reg_reg[1]/D` | 7.392 ns (2.557 / 4.835) | 34 | Edge timestamp to registered time-position result. The path has LUTs and 11 CARRY8s, consistent with the specialized `quant_position` logic; it does not isolate one division operator. |
| Conv3 | `slot_reg[1]/C` → `position_channel_reg_reg[3]/D` | 8.140 ns (2.971 / 5.169) | 37 | Slot/channel-offset and position logic. The path includes context-valid/active-message logic and CARRY/LUT cells; attribution among subexpressions is uncertain. |
| Conv4 | `channel_index_reg[0]_rep__4/C` → `partial_sum_reg_reg[0][37]/D` | 7.478 ns (2.927 / 4.551) | 34 | Channel selection/control into grouped partial-sum logic. It is not a context BRAM read-data path. |

Baseline worst paths were `edges_reg_reg[3][dt][0]/C` → `maxima_reg[0][0]/CE` (Conv2), `slot_reg[4]/C` → `maxima_reg[0][0]/CE` (Conv3), and `slot_reg[2]/C` → `maxima_reg[24][0]/CE` (Conv4), at 87/106/126 levels. The pipelined worst paths end at position registers for Conv2/Conv3 and a partial-sum register for Conv4, with 34/37/34 levels. This confirms the old aggregation endpoint is no longer the worst path; it does not prove all arithmetic paths meet a routed clock target.

`check_timing` reports zero unconstrained internal endpoints. Input delays are absent on 454/518/646 ports and output delays on 519/647/903 ports (Conv2/3/4). `HD.CLK_SRC` is unset in OOC mode, so clock insertion delay/skew cannot be estimated. Hold reports show 0 failing endpoints at +0.073/+0.073/+0.053 ns. `report_drc` has six DPOP warnings per profile (three PREG, three MREG) and no DRC errors; connectivity DRC coverage is limited in OOC mode. This is pre-placement synthesis timing, not timing closure.

## Runtime and DCPs

| Layer | `synth_design` | Full process | Peak RSS | Synth peak PSS / VSS | Swap ops | DCP bytes / SHA-256 |
|---|---:|---:|---:|---:|---:|---|
| Conv2 | 85.603 s | 128.99 s | 3,707,780 KiB | 3418.097 / 5678.250 MiB | 0 | 1,266,586 / `78e118f04d40fe52dedbc2477e16e6dfb8236466343af85ad12a73f099c222b0` |
| Conv3 | 108.900 s | 153.41 s | 3,944,956 KiB | 3644.591 / 5916.828 MiB | 0 | 1,732,078 / `104e9be453e54791bd5ab99860c6f5875c4471b519705ed35aff43551ceab09d` |
| Conv4 | 165.922 s | 212.55 s | 3,859,804 KiB | 3768.456 / 6018.523 MiB | 0 | 2,668,853 / `a417f73055f54569a96b658e579a2457d080f23ff907e7a1f0d52ed550f62441` |

The DCPs are retained locally at `results/pipelined_synthesis/<profile>/run_20261229_01/pipelined_<profile>_synth.dcp`, excluded from Git. RSS changed from the generalized baseline by −176,088 KiB (−4.53%), +189,996 KiB (+5.06%), and −22,648 KiB (−0.58%). Synthesis runtime changed by −9.922 s (−10.39%), +13.371 s (+14.00%), and +24.774 s (+17.55%); full runtime by −8.87 s (−6.44%), +15.12 s (+10.93%), and +27.00 s (+14.55%). All runs exited 0 inside 300 seconds and used no swap. Synthesis logged zero errors/critical warnings. Warnings include package parameter/localparam notices, removed unused pipeline-valid flags, missing OOC `HD.CLK_SRC`, OOC DRC coverage, DSP MREG/PREG advisories, and a Conv4 large-primitive floorplanning advisory.

## Hypothetical performance trade-off

Using `10 ns − WNS` as an OOC setup-slack period indicator gives approximately 54.70/44.70/37.68 MHz for baseline Conv2/3/4 and 134.93/122.56/133.39 MHz for pipelined profiles. These are not achieved or routed frequencies. Phase 3A.3 sustained-valid measurements had event intervals 40→44, 56→60, and 88→92 cycles (baseline→pipeline). Combining those with the indicators suggests a hypothetical rate multiplier of 2.24×/2.56×/3.39× under those simple assumptions only. The serialized fixture driver waits for readiness and outputs, so its acceptance intervals are driver-limited. Average latency increases in the directed/random fixtures were 31.50/20.63–20.64 cycles; across SHD samples the increase was 57.09–62.23 cycles. Neither the no-edge saturation test nor slack-derived indicator is extrapolated to complete SHD workloads.

## Integrity and limitations

`BASELINE_PROTECTED_SHA256SUMS.txt` covers golden graph/Conv1/wrappers/pooling RTL, generalized BRAM RTL/context, integrated top, trained weights, all three checkpoints, and classifier parameters. `REFERENCE_FIXTURE_SHA256SUMS.txt` covers the 60 Phase 3A.3 fixture files. Both were valid before synthesis and are rechecked after report generation. Pipelined RTL SHA-256: `72b622582ec595558ca94880c9d2e486ba9464848626e4571b5cbc889ebf2bd2`.

The part, clock constraint, synthesis settings and verified profiles match the generalized BRAM comparison. Positive WNS does not establish timing closure: there are no I/O delays, OOC clock-source delay is unavailable, and no placement or routing was run. No integrated synthesis, bitstream, or ZCU104 execution was performed. Review the position-preparation and grouped-sum paths plus DSP advisories before deciding on further RTL optimization or integration.

## Reproduction

Run sequentially from the timing worktree root; the runner refuses an existing result directory or active tool process:

```sh
bash HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/run_pipelined_int8_synth.sh conv2 run_20261229_01
bash HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/run_pipelined_int8_synth.sh conv3 run_20261229_01
bash HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/run_pipelined_int8_synth.sh conv4 run_20261229_01
```

For report-only recovery, use `report_pipelined_int8_checkpoint.tcl` in a fresh bounded Vivado session; do not rerun synthesis just to regenerate reports.
