# Phase 3B.5 — Integrated exact pipelined mean pooling

## Baseline and scope

- Worktree: `fedora_tiny_timing_dev` at protected HEAD `29984618b8c27cd5c2331b519bd9aa4de792ab0c`.
- Tags still resolve to the approved golden, BRAM, and pipelined integrated commits: `46c462ed1dfd25086ad23c46fab61f271ab4cd83`, `1a6ed2b39145cb7a26ec6261d585148b23fc0cb4`, and `29984618b8c27cd5c2331b519bd9aa4de792ab0c` respectively.
- This is behavioral verification only. No integrated synthesis, placement, routing, or bitstream work was done.
- The copied top is named `tiny_graph_pool_absolute_pipelined_pool`. A source diff against the protected `tiny_graph_pool_absolute_pipelined.sv` shows only two edits: the copied module name and the pool instance module (`tiny_mean_pool` → `tiny_mean_pool_pipelined`). No graph, convolution, context-memory, parameter, or weight behavior changed.

## Hierarchy and configuration

```text
absolute edge/feature graph generation
  → golden Conv1
  → verified pipelined BRAM Conv2
  → verified pipelined BRAM Conv3
  → verified pipelined BRAM Conv4
  → tiny_mean_pool_pipelined
```

The comparison side is the protected Phase 3A pipelined INT8 integrated top with its original `tiny_mean_pool`. Both tops receive the same serialized event stimulus and pooled-output ready. The fixture scoreboard independently checks each cascade in transaction order against the existing graph, Conv1–Conv4, and pooled reference files. It does not require same-cycle pool-valid pulses.

Pooling uses 64 unsigned 8-bit features, `MAX_EVENTS=16384`, `COUNT_WIDTH=15`, and `SUM_WIDTH=22`. The pipelined pool has the same interface and accumulation/overflow/hold behavior, eight registered quotient-bit stages, a channel tag, and the existing exact nearest-even rounding. Conv2–Conv4 retain the verified phase 3A profile values, input scales, Q32 multipliers, and golden weight memories.

| Layer | Feature inputs + positions | Outputs | Input / weight / output zero point | Input scale Q32 | Requantization Q32 | Weight memory |
|---|---:|---:|---:|---:|---:|---|
| Conv1 | 4 (2 node + 2 positional) | 8 | 0 / 27166 / 123 | Not parameterized at this wrapper | 229 | `HW/mem_tiny/conv_1_weights.mem` |
| Conv2 | 8 + 2 | 16 | 123 / 131 / 147 | 261778656 | 62865412 | `HW/mem_tiny/conv_2_weights.mem` |
| Conv3 | 16 + 2 | 32 | 147 / 114 / 135 | 302987200 | 45890364 | `HW/mem_tiny/conv_3_weights.mem` |
| Conv4 | 32 + 2 | 64 | 135 / 119 / 118 | 263328320 | 48936452 | `HW/mem_tiny/conv_4_weights.mem` |

## Full fixture matrix

| Dataset | Samples | Events accepted by each top | Connected edges | Conv1–Conv4 outputs per top | Pooled outputs per top | Checks | Errors | Simulated cycles | Golden → pipelined final-event pool latency |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Directed | 5 | 32 | 220 | 32 each | 5 | 47,453 | 0 | 37,688 | 921.60 → 930.60 avg |
| Randomized | 20 | 4,671 | 19,427 | 4,671 each | 20 | 5,060,930 | 0 | 3,872,518 | 729.40 → 738.40 avg |
| SHD sample 0 | 1 | 11,273 | 159,422 | 11,273 each | 1 | 26,149,271 | 0 | 23,296,861 | 376 → 385 |
| SHD sample 1 | 1 | 9,386 | 136,625 | 9,386 each | 1 | 22,254,401 | 0 | 19,879,402 | 376 → 385 |
| SHD sample 2 | 1 | 10,424 | 138,353 | 10,424 each | 1 | 23,056,181 | 0 | 20,418,568 | 376 → 385 |
| **Total** | **28** | **35,786** | **454,047** | **35,786 each** | **28 each** | **76,568,236** | **0** | **67,505,037** | **+9 cycles** |

Per top, comparisons against immutable integer fixtures were: Conv1 286,288 bytes; Conv2 572,576; Conv3 1,145,152; Conv4 2,290,304; and pooling 1,792. That is 4,296,112 byte comparisons per path and 8,592,224 across golden-pool and pipelined-pool paths. Both paths also checked output event metadata/order and sample completion. The new cascade checked all four edge vectors against fixture edge words; the protected top's available final edge vector was checked as well. Each emitted capture contains 5, 20, 1, 1, and 1 packed pooled vectors by dataset. Canonical copies are in `results/pool_captures/`; all five compare byte-for-byte with the corresponding immutable `pooled.mem` file.

The recorded top-level ready mismatch count was zero in each fixture. The driver waits for both tops before presenting each event and holds pooled ready until both outputs are valid, so its acceptance intervals are driver-constrained; they are not maximum-throughput measurements. The testbench independently waits for and records each pool output. The new pool adds exactly 9 cycles to final-event-to-valid latency in all single-sample fixtures and 9 cycles in the average for multi-sample fixtures.

XSim run elapsed times were about 46 seconds for randomized and 294, 253, and 256 seconds for SHD samples 0–2; the directed simulation kernel used about 1.8 seconds. XSim kernel peak memory was approximately 566 MiB; Vivado process peak memory in the SHD logs was about 10.3 GiB. These are host simulation resource measurements, not hardware performance.

Per-stage latencies were identical between the paired tops because their only RTL difference is the pooling module. Across fixtures, Conv1 was 115 cycles; Conv2 averages were 296.50, 242.18, 441.84, 450.13, and 424.45 cycles; Conv3 averages were 604.00, 451.91, 1,010.95, 1,034.15, and 962.26; Conv4 averages were 1,163.50, 826.72, 2,064.60, 2,115.98, and 1,956.80. The first-event-to-pooled-valid latency includes serialized fixture spacing and is not a standalone pool latency metric.

## Overflow and reset/backpressure verification

The separate full-profile overflow test instantiated both pooling modules at the actual 16,384-event configuration. It accepted 16,384 all-255 events, then an accepted 16,385th event, another nonfinal event, and a final marker. Both pools asserted error and returned a stable all-zero vector while output ready was low for seven cycles. No divider token issued for this overflowed sample. Reset cleared the error and accumulation state; a channel-distinguishable one-event sample then returned the expected bytes and no error. Totals: 16,388 accepted input events including recovery, 2 output transactions, 64 divider tokens issued and retired (all for recovery), zero errors. The testbench's negedge-valid observation convention measured 65 golden and 74 pipelined cycles from final marker to observed valid, preserving a 9-cycle difference.

The existing integrated flow/reset test passed 3,507 checks with zero errors: 9 accepted events, 5 event/reset aborts, 4 Conv4 completions, 2 pooled outputs accepted, one pooled output held and reset, and 312 cycles with held-valid while common readiness was unavailable. A new pool-phase regression passed 1,990 checks: 10 events accepted, 10 Conv4 outputs, 5 valid recovery samples completed, and 5 reset-aborted samples. Reset was targeted in pool accumulation, ISSUE, with a stage-4 divider token valid, DRAIN, and the pending channel-63 retirement window. Each of the five completed post-reset recovery samples asserted exactly 64 divider issues and 64 retirements. Aggregate divider accounting was 455 issued = 440 retired + 15 reset-flushed. The pool RTL has no separate registered-rounding state: nearest-even rounding is combinational from divider output and is captured by the channel-indexed `out_features` register, so that internal boundary is covered by the divider-output/final-retirement reset cases rather than a distinct state.

The full fixture bench holds pooled ready low while it waits for both outputs and checks output contents on each observation. The flow/reset bench checks held output bytes and held-valid behavior, plus post-reset recovery. The 300-second first attempt at SHD sample 0 timed out during `run all` before a testbench summary and produced an empty capture. It is preserved separately at `results/full_regression/sample_0/`. Existing Phase 3A logs show 232–269 seconds of XSim CPU time for SHD fixtures, so the runner timeout was made configurable and the sample 0 retry used 600 seconds. That retry and samples 1–2 completed normally. The timeout was a runner limit, not a reported RTL mismatch.

## Preserved results and hashes

Run logs and pooled captures are under `results/full_regression/`; the first timed-out attempt is kept intact. Reset evidence is under `results/flow_reset/` and `results/pool_reset_phases/`. All Vivado runs used GUI-launched Vivado 2025.2 / XSim, `xsim.elaborate.mt_level off`, empty `xsim.elaborate.xelab.more_options`, no-wave Tcl, one process at a time, repository-local `TMPDIR`, and no synthesis VM cap. Long SHD runs used a 600-second timeout. Vivado emitted the existing ordinary `glbl` warning that testbench weight generics do not apply to `glbl`; compilation/elaboration and all simulations completed.

The source/dependency hashes, new testbench/runner hashes, run logs, captures, and standalone overflow evidence are recorded in `PHASE3B5_SHA256SUMS.txt`. Protected manifests were rechecked: Phase 3A7, all 101 Phase 3B.3 entries, all 217 Phase 3B.4 entries, and Phase 3A integrated manifest passed. The standalone pool DCP remains 988,003 bytes with SHA-256 `81316862e01dcc324eec49f1ee81e059915bc244304b1c2fa2d1d45025c66cd5`; the Phase 3A integrated backup DCP remains SHA-256 `82e20f9f9f1fee8eeae6ab709f9644117708bcc0e0836928f611f7599eb44262`. No protected RTL, trained parameter, or reference fixture was changed.

## Remaining scope

This completes behavioral integration verification only. The complete new top has not been synthesized; no integrated timing improvement, timing closure, physical FPGA deployment, or hardware throughput claim is made. No host classifier rerun was needed because all captured pooled vectors match the exact immutable pooled references, and Phase 3A classifier parameters/results remain protected. The known Phase 3B.4 note about one ordinary synthesis width warning and absent external I/O delays also remains unchanged.
