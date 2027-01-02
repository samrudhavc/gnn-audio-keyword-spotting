# Exact Pipelined Mean Pooling Verification

## Baseline and scope

- Worktree: `~/MAINPROJECT/RepoGNN/gcnn-audio-fpga-timing`
- Branch: `fedora_tiny_timing_dev`
- Protected HEAD: `29984618b8c27cd5c2331b519bd9aa4de792ab0c`
- Protected tags: `tiny-absolute-rtl-verified-v1`, `tiny-absolute-bram-integrated-verified-v1`, and `tiny-absolute-pipelined-integrated-verified-v1`
- Golden pool RTL: `HW/src/tiny_mean_pool.sv` (unchanged; SHA256 recorded in `PHASE3B3_SHA256SUMS.txt`)
- Experiment: `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/`

This report covers standalone divider and pooling simulation only. No synthesis or full accelerator integration was run. The twelve previously excluded paths were left untouched.

## Independent divider cases

`generate_pool_verification_fixtures.py` uses Python `divmod` and the exact nearest-even rule `q + (2*r > N or (2*r == N and q is odd))`; it does not derive expected values from the RTL. It generated 747,091 records covering every denominator from 1 through 16,384, representative quotients `0, 1, 2, 127, 128, 253, 254, 255`, remainder boundaries, exact ties with both quotient parities, and 100,000 deterministic random valid sums. All records satisfy `0 <= S <= 255*N`.

There are 714,315 unique `(N,S)` pairs and 32,776 repeated numeric records. The repeated records are retained because channel tags and stream positions are part of the RTL test. This is broad boundary and deterministic-random coverage, not an exhaustive enumeration of every possible `(N,S)` pair.

## Full divider RTL regression

Run log: `results/run_divider_full_20261231_225953/vivado.log`.

| Measure | Result |
|---|---:|
| Fixture records accepted | 747,091 |
| Total tokens accepted, including reset tests | 747,124 |
| Tokens retired | 747,109 |
| Tokens flushed by reset | 15 |
| Accounting | `747124 = 747109 + 15` |
| Fixed issue-to-output latency | 8 cycles |
| Minimum observed initiation interval | 1 cycle |
| Maximum observed issue interval (includes intentional bubbles/resets) | 21 cycles |
| Maximum simultaneous in-flight count reported by the monitor | 9 |
| Stage-specific reset positions | 8 of 8 |
| Multiple-stage reset case | 1 |
| Recorded RTL checks | 4,491,667 |
| Errors | 0 |

The regression checks quotient, remainder, denominator, channel tag, rounded result, ordering, valid behavior, bubbles, continuous portions of the stream, reset flushing, and clean post-reset operation. `max_in_flight` is the testbench monitor’s reported count; the fixed latency and II results are reported separately.

## Pooling fixture regression

The testbench feeds existing verified Conv4 bytes into both the unchanged golden pool and the experimental pool. It also computes a separate integer mean/nearest-even reference and checks the stored pooled reference. Existing fixtures were not regenerated. The fixture inventory was read from actual event, Conv4, and pooled files.

| Dataset | Events | Samples | Golden outputs | Experimental outputs | Feature bytes per comparison path | Checks | Errors | Golden latency | Experimental latency | Issue / retire II |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Directed | 32 | 5 | 5 | 5 | 320 | 7,093 | 0 | 64 | 73 | 1 / 1 |
| Randomized | 4,671 | 20 | 20 | 20 | 1,280 | 39,152 | 0 | 64 | 73 | 1 / 1 |
| SHD sample 0 | 11,273 | 1 | 1 | 1 | 64 | 23,011 | 0 | 64 | 73 | 1 / 1 |
| SHD sample 1 | 9,386 | 1 | 1 | 1 | 64 | 19,237 | 0 | 64 | 73 | 1 / 1 |
| SHD sample 2 | 10,424 | 1 | 1 | 1 | 64 | 21,313 | 0 | 64 | 73 | 1 / 1 |
| **Total** | **35,786** | **28** | **28** | **28** | **1,792** | **109,806** | **0** | **64** | **73** | **1 / 1** |

For each of the four comparison paths (integer oracle versus fixture, golden versus fixture, experimental versus fixture, and golden versus experimental), all 1,792 pooled bytes matched: 7,168 byte comparisons total. Every sample issued and retired exactly 64 channel tokens. Across the fixture suite, 2,290,304 channel tokens were issued and retired; 1,540 retirements overlapped channel issue. Ready mismatch cycles were zero. Each fixture reached `$finish` normally.

The captured experimental vectors match the immutable stored pooled-reference files byte-for-byte. SHA256 values for all five captures and their corresponding references are included in the portable manifest.

## Maximum count, overflow, and pool stress regression

Run log: `results/run_stress_20270101_max_events/vivado.log`.

- 42 normally completed sample comparisons, including 41 varied directed/randomized samples and one maximum-bound sample.
- 17,680 accepted events in the stress campaign.
- Maximum-bound sample: exactly 16,384 events, each channel value 255; the final event was included. All 64 sums reached `4,177,920` and all outputs were 255.
- Small-parameter overflow instance (`MAX_EVENTS=4`): tested the fifth event and continued nonfinal input, then final drain. Both implementations asserted the error and returned a zero vector; reset recovery produced a valid one-event result. This directly tests the shared overflow contract with a reduced parameter; it is not a 16,385-event production-profile overflow run.
- 10 intentionally reset-aborted single-event samples at final-event acceptance and offsets 1, 8, 9, 12, 63, 64, 65, 72, and 73 cycles afterward. Recovery samples passed after each reset. The offsets target accumulation/finalization and held-output windows by cycle count; internal FSM states were not instrumented as formal state assertions.
- Output backpressure: valid and all bytes were checked stable over deterministic holds. A valid input held while busy was not accepted during five blocked cycles and was accepted exactly once after readiness returned.
- Divider token accounting: `3,101 issued = 3,047 retired + 54 reset-canceled`.
- Recorded checks: 67,656; errors: 0.
- Golden pool finalization latency: 64 cycles for every normally completed sample. Experimental latency: 73 cycles for every normally completed sample, nine cycles additional.

The stress test includes all-zero, all-255, alternating, channel-distinguishing, and deterministic pseudo-random feature patterns. Thirty-eight of its normally completed sample vectors were nonuniform across channels. Reset clears both implementations’ output interface and experimental divider valid state, and recovery comparisons found no stale results.

## Counts and latency convention

The active-edge convention is used: the final input event is counted on the rising edge where `in_valid && in_ready && in_last` is true; latency is the number of rising-edge count increments until the first observation of `out_valid`. This is pool-local latency, excluding graph and convolution stages and excluding output hold time under backpressure.

Aggregate recorded RTL checks across the full divider, five fixture runs, and final stress run: **4,669,129**, with **zero errors**. These are checker evaluations, not 4,669,129 unique input vectors. The divider fixture has 747,091 records / 714,315 unique numeric pairs; pooled byte comparisons are reported separately above.

## Runs, initial failures, and environment

Vivado 2025.2 GUI-launched XSim was used sequentially with repository-local `TMPDIR`, `xsim.elaborate.mt_level off`, no waveform setup, and a 300-second runner timeout. All final runs ended at `$finish`; no Vivado/XSim process remains.

Earlier preserved logs include the Phase 3B.2 directed passes and initial failures. During this phase, one stress test exposed a testbench delta-cycle sample issue at idle-reset recovery; the testbench now waits one delta (`#1`) after reset deassertion. The final stress run passed. A prior fixture attempt had an incorrect Tcl property invocation and a compile attempt had the wrong package name; both were corrected, and the successful per-dataset logs are preserved separately. No expected values or scoreboards were weakened. Vivado emitted one testbench compile warning for an integer literal exceeding signed 32-bit range in the deterministic pattern function; it did not affect the final run result.

## Remaining coverage limits

- The 747,091 divider records are broad deterministic coverage, not exhaustive over all sums for all denominators.
- Full-size maximum count and sum are covered; attempted-overflow behavior uses the same module at `MAX_EVENTS=4` to avoid an unnecessary 16k-event overflow run.
- Reset timing was tested at specified cycle offsets; exact internal-state occupancy was not asserted for every reset case.
- These results establish behavioral equivalence only. Timing improvement requires the separately authorized synthesis phase.

## Reproduction

From repository root, use the established GUI/XSim runner sequentially:

```bash
HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/generate_pool_verification_fixtures.py
HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/run_pool_pipeline_gui.sh divider_full
HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/run_pool_pipeline_gui.sh fixture directed
HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/run_pool_pipeline_gui.sh fixture random
HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/run_pool_pipeline_gui.sh fixture sample_0
HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/run_pool_pipeline_gui.sh fixture sample_1
HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/run_pool_pipeline_gui.sh fixture sample_2
HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/run_pool_pipeline_gui.sh stress
```

Generated projects, logs, and captures are under ignored `results/`; the recorded run paths above preserve the executed evidence locally. The fixture generator only writes its own divider fixture and inventory; it reads but does not rewrite model fixtures.
