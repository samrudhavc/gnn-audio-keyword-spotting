# Phase 3A.3 — Pipelined INT8 functional verification

Date: 2026-12-29  |  Tool: Vivado 2025.2 GUI-launched XSim  |  No synthesis performed.

## Baseline and integrity

- Worktree: `/home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-timing`.
- Branch / HEAD: `fedora_tiny_timing_dev` / `1a6ed2b39145cb7a26ec6261d585148b23fc0cb4`.
- `tiny-absolute-bram-integrated-verified-v1` peeled target: `1a6ed2b39145cb7a26ec6261d585148b23fc0cb4`.
- `tiny-absolute-rtl-verified-v1` peeled target: `46c462ed1dfd25086ad23c46fab61f271ab4cd83`.
- Existing pipelined RTL SHA-256: `72b622582ec595558ca94880c9d2e486ba9464848626e4571b5cbc889ebf2bd2` (same before and after the regression).
- Golden graph/Conv1/wrappers/pooling RTL, generalized BRAM engine, context memory, integrated baseline top, four trained weight memories, three Tiny checkpoints, and host classifier parameter hashes match `CRITICAL_PATH_INVESTIGATION.md`.
- Hashes of all 60 existing graph/layer reference fixture files were captured in `REFERENCE_FIXTURE_SHA256SUMS.txt`; they remain unchanged.
- The active functional worktree contains only the untracked `int8_timing_optimization/` experiment directory; no protected or tracked baseline file was modified. The original `fedora_hw_dev` worktree was not used for RTL edits.

## Arithmetic and pipeline boundary regression

An isolated generator created synthetic, temporary weight fixtures and independent integer outputs for each real layer profile. It did not touch trained weights. Each case had 23 events across two sample segments: 21 context-seeding events, a target event with all 21 connected slots, then a post-boundary target whose packed edge slots point at cleared context. The RTL output bytes were compared against the generated integer reference and against the unchanged generalized BRAM engine.

| Profile | Events | Issue / retire tokens | Arithmetic internal checks | Total checks | Errors | Golden latency min / max / avg (cycles) | Pipeline latency min / max / avg (cycles) |
|---|---:|---:|---:|---:|---:|---:|---:|
| Conv2 | 23 | 704 / 704 | 176 | 2746 | 0 | 40 / 376 / 54.61 | 44 / 464 / 62.26 |
| Conv3 | 23 | 1408 / 1408 | 176 | 4186 | 0 | 56 / 728 / 85.22 | 60 / 816 / 92.87 |
| Conv4 | 23 | 2816 / 2816 | 176 | 7066 | 0 | 88 / 1432 / 146.43 | 92 / 1520 / 154.09 |

Aggregate: 69 profile-events (23 per layer), 4,928 tokens issued and retired, 528 arithmetic checks, 13,998 testbench checks, zero errors. The boundary counter was corrected to use blocking updates consistently for local and shared check accounting; these three cases were rerun in GUI-launched XSim and the saved simulation logs show normal `$finish`.

Boundary vectors cover both signs of centered products, input/weight byte endpoints reachable for each zero point, signed 32-bit bias endpoints, exact nearest-even ties with both quotient parities, one-product-unit values on either side of the tie, 0 and maximum positional-time inputs, ±100 channel offsets, all 21 message slots, self-loop processing, maximum connected degree, and stale payload rejection after sample validity clear. The independent reference starts max aggregation at output zero point, matching quantized ReLU. Its output byte floor is the layer output zero point (123/147/135); it does not expect byte value 0. The generated coverage counter for `zero_saturation` is zero for byte 0, which is expected for quantized ReLU with nonzero output zero points. The test has no explicit internal max-equality hit counter, so equality/no-change coverage is not claimed as separately measured.

Exact generated coverage statistics:

| Profile | Positive / negative centered products | Output 255 count | Output-at-ZO count | Tie-even accumulator | Tie-odd accumulator | Tie−1 / tie+1 | 21 connected slots / stale context rejected |
|---|---:|---:|---:|---:|---:|---:|---|
| Conv2 | 44 / 44 | 47 | 298 | -1,610,612,736 | -536,870,912 | -1,610,612,737 / -1,610,612,735 | Yes / yes |
| Conv3 | 44 / 44 | 47 | 666 | -536,870,912 | -1,610,612,736 | -536,870,913 / -536,870,911 | Yes / yes |
| Conv4 | 44 / 44 | 47 | 1,402 | -1,610,612,736 | -536,870,912 | -1,610,612,737 / -1,610,612,735 | Yes / yes |

The nonzero output-at-ZO counts exercise the quantized ReLU floor. The test does not claim that an unsigned result byte of zero is reachable under these model output zero points.

Internal stage comparisons verified the 40-bit accumulator, 72-bit Q32 product, and rounded quotient for 176 tokens per layer. Four channels with synthetic centered weights zero carried tie-even, tie-odd, tie-minus-one, and tie-plus-one biases. Both the trained weight memories and baseline arithmetic parameters were unchanged.

## Reset and held-valid regression

The reset test was corrected to use a consistent check counter and rerun for all profiles. It covers idle reset plus seven active reset locations: position preparation, stage-1 partial sums, stage-2 accumulator, stage-3 requantized result, max retirement, pipeline drain, and before context writeback. After each reset, it sends recovery events and checks output metadata and all feature bytes against integer references. Valid is held across busy until each engine independently accepts it.

| Profile | Golden accepted / completed / reset-aborted | Pipelined accepted / completed / reset-aborted | Active reset points | Held-valid transactions | Output feature-byte comparisons | Total checks | Errors |
|---|---:|---:|---:|---:|---:|---:|---:|
| Conv2 | 16 / 10 / 6 | 16 / 9 / 7 | 7 + idle | 2 | 304 | 1004 | 0 |
| Conv3 | 16 / 10 / 6 | 16 / 9 / 7 | 7 + idle | 2 | 608 | 1484 | 0 |
| Conv4 | 16 / 10 / 6 | 16 / 9 / 7 | 7 + idle | 2 | 1216 | 2444 | 0 |

Across the reset tests, each engine accounts for accepted = completed + aborted events (golden 48 = 30 + 18; pipelined 48 = 27 + 21). The per-profile output comparisons include the golden and pipelined completions separately. The context-writeback reset occurs after the golden engine has already completed its event (`aborted_gold=0`) while the pipelined engine still has an outstanding event (`aborted_pipe=1`); reset suppresses that experimental output and clears pipeline valids. The corrected counter is used here; the earlier `checks=38` logs were superseded.

## Full 15-case fixture equivalence matrix

Each layer was instantiated independently with the actual layer wrapper parameters and golden weight ROM, with the corresponding verified previous-layer reference input. The unchanged generalized BRAM engine and pipelined engine received identical event, edge, and feature streams. Completed transactions were paired by independent output scoreboards; all event structs, edge vectors, and feature bytes were checked against both the baseline engine and independent integer output. Internal s1→s2→s3 tags, channel order, edge-slot order, issue/retirement balance, event drain before completion, context write timing, and each engine’s ready/busy complement were monitored.

| Dataset | Layer | Events / connected edges | Issue = retire tokens | Checks | Errors | Golden event latency min/max/avg | Pipeline event latency min/max/avg | Serialized-driver acceptance interval min/max/avg | Completion interval min/max/avg | Total cycles | XSim CPU s |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| directed | Conv2 | 32 / 220 | 4032 | 23086 | 0 | 40/376/150.00 | 44/464/181.50 | 44/464/185.29 | 44/464/185.94 | 5814 | 1.84 |
| directed | Conv3 | 32 / 220 | 8064 | 44270 | 0 | 56/728/276.00 | 60/816/307.50 | 60/816/314.32 | 60/816/315.48 | 9846 | 1.93 |
| directed | Conv4 | 32 / 220 | 16128 | 86638 | 0 | 88/1432/528.00 | 92/1520/559.50 | 92/1520/572.39 | 92/1520/574.58 | 17910 | 2.16 |
| random | Conv2 | 4671 / 19427 | 385568 | 2304475 | 0 | 40/312/106.55 | 44/384/127.18 | 44/384/127.16 | 44/384/127.20 | 594070 | 8.02 |
| random | Conv3 | 4671 / 19427 | 771136 | 4381787 | 0 | 56/600/189.09 | 60/672/209.73 | 60/672/209.70 | 60/672/209.76 | 979638 | 14.83 |
| random | Conv4 | 4671 / 19427 | 1542272 | 8536411 | 0 | 88/1176/354.18 | 92/1248/374.82 | 92/1248/374.76 | 92/1248/374.88 | 1750774 | 32.33 |
| sample_0 | Conv2 | 11273 / 159422 | 2731120 | 15014762 | 0 | 40/376/266.27 | 44/464/326.84 | 44/464/326.86 | 44/464/326.86 | 3684458 | 43.35 |
| sample_0 | Conv3 | 11273 / 159422 | 5462240 | 29031098 | 0 | 56/728/508.54 | 60/816/569.11 | 60/816/569.15 | 60/816/569.15 | 6415578 | 91.97 |
| sample_0 | Conv4 | 11273 / 159422 | 10924480 | 57063770 | 0 | 88/1432/993.08 | 92/1520/1053.65 | 92/1520/1053.74 | 92/1520/1053.74 | 11877818 | 217.26 |
| sample_1 | Conv2 | 9386 / 136625 | 2336176 | 12828086 | 0 | 40/376/272.90 | 44/464/335.13 | 44/464/335.16 | 44/464/335.16 | 3145490 | 32.63 |
| sample_1 | Conv3 | 9386 / 136625 | 4672352 | 24809318 | 0 | 56/728/521.80 | 60/816/584.03 | 60/816/584.08 | 60/816/584.08 | 5481666 | 69.32 |
| sample_1 | Conv4 | 9386 / 136625 | 9344704 | 48771782 | 0 | 88/1432/1019.60 | 92/1520/1081.83 | 92/1520/1081.93 | 92/1520/1081.93 | 10154018 | 179.85 |
| sample_2 | Conv2 | 10424 / 138353 | 2380432 | 13122710 | 0 | 40/376/252.36 | 44/464/309.45 | 44/464/309.48 | 44/464/309.48 | 3225722 | 33.70 |
| sample_2 | Conv3 | 10424 / 138353 | 4760864 | 25358438 | 0 | 56/728/480.72 | 60/816/537.81 | 60/816/537.86 | 60/816/537.86 | 5606154 | 71.18 |
| sample_2 | Conv4 | 10424 / 138353 | 9521728 | 49829894 | 0 | 88/1432/937.44 | 92/1520/994.53 | 92/1520/994.62 | 92/1520/994.62 | 10367018 | 169.37 |

Aggregate: **15 / 15 combinations**, **107,358 layer-event transactions** (35,786 per layer), **291,206,525 checks**, **54,861,296 issue tokens and the same number retired**, **0 errors**. Per-fixture events are directed 32/5 samples, randomized 4,671/20 samples, SHD sample 0 11,273/1, sample 1 9,386/1, sample 2 10,424/1. Connected graph edges sum to 454,047 across fixtures (220, 19,427, 159,422, 136,625, 138,353).

Including the separate corrected arithmetic-boundary, reset/held-valid, and sustained-valid suites, the recorded testbench check counters sum to **291,230,683** with zero errors. This aggregate does not count the unverified output-byte checks from reset-aborted transactions as completed outputs.

Feature-byte comparison accounting from actual completed transactions:

- Conv2: 35,786 × 16 = 572,576 bytes per oracle (1,145,152 baseline + integer-reference comparisons).
- Conv3: 35,786 × 32 = 1,145,152 bytes per oracle (2,290,304 combined).
- Conv4: 35,786 × 64 = 2,290,304 bytes per oracle (4,580,608 combined).
- Total: **4,008,032 bytes per oracle path; 8,016,064 byte comparisons across baseline and independent reference paths.**
- Metadata/edge comparison pairs: two per event per layer, 214,716 compound event/edge comparisons. Output counts, order, and exact fixture alignment passed.

All 21 edge slots are present in the fixtures; the directed set contains channel 0 and 699 events, repeated channels, sample boundaries, and events with 21 connected slots. The randomized/SHD data exercise repeated address updates and long contexts. Every run reached `$finish`; no early termination was counted as a pass.

## Measured pipeline and event timing

- Token issue-to-max-retirement: **3 cycles** in the full matrix and sustained-valid test.
- Arithmetic token issue interval within one edge: **1 cycle**. The dedicated monitor excludes gaps between edges; the saturation check reports 1/1/1 cycle min/max/average.
- The issue interval is distinct from event acceptance interval. The fixture driver waits until both engines are ready and then waits for both outputs before submitting the next event, so table acceptance/completion intervals are driver-serialized, not sustainable throughput.
- Independent sustained-valid test: 16 events per profile, valid held until each engine accepted all events, no edges, each event last-of-sample. Both engines accepted and completed all 16. Baseline vs pipeline event acceptance/completion interval was 40 vs 44 cycles (Conv2), 56 vs 60 (Conv3), 88 vs 92 (Conv4). Feature outputs matched; issue II was 1 and arithmetic latency 3 for all profiles. This is a behavioral cycle result, not an FPGA frequency claim.
- Directed-fixture average event-latency increase was 31.50 cycles for each profile. The increase varies with fixture edge density and scheduling; per-case values are recorded in the table.
- The testbench records total simulated cycles per fixture and XSim CPU seconds. Per-case wall-clock runtime was not consistently persisted by the GUI runner, so no wall-clock number is claimed.

## Runtime and resource notes

Vivado 2025.2 GUI-launched XSim was used with elaboration `--mt off`; direct CLI/batch XSim was not used because of the previously documented native Tcl runtime failure. The first long GUI campaign stopped while trying to continue after the sample-0 Conv4 case; it did not produce remaining fixture results and was not counted as a pass. Later, a run hit `WDB FATAL ERROR: failed to add file block (WdbFileBlockManager): Disk quota exceeded` due to automatic full-wave logging. Only generated `.wdb` files under `/tmp/phase3a3/gui` were cleared. The remaining matrix was rerun sequentially using `xsim.simulate.custom_tcl` with an empty wave script and `xsim.simulate.log_all_signals false`; output logs and references were preserved. No simulator processes remain active.

## Known gaps and interpretation

- No synthesis, placement, routing, timing closure, or ZCU104 execution was performed. These results establish functional behavior only.
- Arithmetic boundary fixtures intentionally use synthetic weights. They complement, and do not replace, all real-weight fixture runs.
- Byte 0 is not a valid quantized-ReLU minimum for these output zero points; the lower output bound is ZO. No raw-byte-zero saturation claim is made.
- Max replacement occurs in the all-edge directed cases and is checked through output equivalence. The boundary bench does not maintain a separate internal count for equal-max/no-change cases.
- The full fixture driver serializes acceptance. The separate saturation test resolves the event acceptance interval for a continuous-valid source but only with 16 no-edge last-event transactions per profile.
- Ready/busy complement, acceptance and output counts were checked. No full cycle-by-cycle equality between baseline and pipelined ready/valid timing is expected or asserted; the new engine intentionally adds latency.

## Recommended next experiment

Proceed to Phase 3A.4 only after review: synthesize the experimental pipelined engine as a standalone OOC module for Conv2, Conv3, and Conv4 using the existing 10 ns constraint and resource safeguards. Preserve the current engine and this verification report as the functional reference. Compare mapped timing/resource results before considering integrated synthesis. No achieved clock frequency can be inferred from the current behavioral tests.

## Reproduction artifacts

`tb_int8_bram_pipelined_full_equiv.sv` is the transaction scoreboard used for the full matrix. The boundary/reset/saturation benches and GUI runners are stored alongside it. Small generated arithmetic fixtures are under `fixtures/arithmetic_boundary/`; run `generate_int8_pipeline_boundary_fixtures.py` to recreate them. Full reference fixture SHA-256 entries are in `REFERENCE_FIXTURE_SHA256SUMS.txt`. Compact XSim logs are under `results/verification/`. Waveform databases and compiled simulator projects are not included.

Example reproduction commands from the worktree root (each Vivado command exits before the next starts):

```sh
source /opt/Xilinx/2025.2/Vivado/settings64.sh
export TMPDIR=/tmp/tiny-int8-pipeline
mkdir -p "$TMPDIR"
exp=HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization
python3 "$exp/generate_int8_pipeline_boundary_fixtures.py"
for dataset in directed random sample_0 sample_1 sample_2; do
  for layer in 2 3 4; do
    vivado -mode gui -source "$exp/run_pipeline_fixture_gui.tcl" -tclargs "$layer" "$dataset"
  done
done
for layer in 2 3 4; do
  vivado -mode gui -source "$exp/run_pipeline_boundary_gui.tcl" -tclargs "$layer"
  vivado -mode gui -source "$exp/run_pipeline_reset_gui.tcl" -tclargs "$layer"
  vivado -mode gui -source "$exp/run_pipeline_saturation_gui.tcl" -tclargs "$layer"
done
```
