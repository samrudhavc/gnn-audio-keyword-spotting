# Phase 3B.2 — Exact pipelined mean pool implementation

## Baseline and scope

- Worktree: `gcnn-audio-fpga-timing`
- Branch: `fedora_tiny_timing_dev`
- Protected HEAD: `29984618b8c27cd5c2331b519bd9aa4de792ab0c`
- Protected tags remain at the Phase 3A commits documented in the Phase 3B.1 investigation.
- The golden `HW/src/tiny_mean_pool.sv` is unchanged (SHA-256 `f3af633911597a015274ac82b23ea325ad591bbc8417cfcdbf827d88cddad37c`).
- This experiment is isolated in this directory. It was not integrated into an accelerator and was not synthesized.

## Experimental files and hashes

| File | SHA-256 |
|---|---|
| `tiny_bounded_divider_pipelined.sv` | `1728ad99a673ca09d544e9c1574f2e824347a61263806ff0e7c89001f65da613` |
| `tiny_mean_pool_pipelined.sv` | `3a3bd409a5f7419e2de3c3bc8f27ae3391e4c037e60803c1fa8ce49d5ce64a2f` |
| `tb_tiny_bounded_divider_pipelined.sv` | `bbb8e6e4f2267bd3a92c69602d8e58d0b1b82985951a75fbc3b01a2a37d6efd1` |
| `tb_tiny_mean_pool_pipelined_equiv.sv` | `bced2640a6b3c7b58eff19dd0bad3dac8c6afa7a18dd58d771143bf8a85ae1c5` |
| `run_pool_pipeline_gui.sh` | `5e0795b0df130bd272ab022f462e702486fe4b94703428cd98d840a2aaf4956c` |
| `run_pool_pipeline_gui.tcl` | `eba19f99969e3a8f7a8867edf6327f64854aeb50fcdcf0e9c534e15cbb47a9e0` |

The original pooling source is instantiated alongside the experimental pool for equivalence. Existing baseline, fixture, checkpoint, weight, classifier, tag, and DCP integrity checks passed after simulation. The protected DCP and its backup both retain SHA-256 `82e20f9f9f1fee8eeae6ab709f9644117708bcc0e0836928f611f7599eb44262`.

## Supported configuration and widths

The module accepts unsigned 8-bit features. `CHANNELS`, `MAX_EVENTS`, `COUNT_WIDTH`, and `SUM_WIDTH` remain parameters. Simulation-time guards require a positive channel/event count, `COUNT_WIDTH >= $clog2(MAX_EVENTS+1)`, `SUM_WIDTH >= 8`, and a channel tag wide enough for all channels. Divider arithmetic is specialized to the valid-mean bound `numerator <= 255*denominator`; a zero denominator is rejected in simulation.

For the verified Tiny pool (`64` channels, `MAX_EVENTS=16384`):

- Feature and output byte: 8-bit unsigned.
- Accumulator: 22-bit unsigned; maximum valid sum is `4,177,920`.
- Event count and final remainder: 15 bits; denominator is at most `16,384`, remainder at most `16,383`.
- Divider working width: `max(SUM_WIDTH, COUNT_WIDTH+7) = 22` bits. The maximum candidate `N<<7` is `2,097,152`, which fits.
- Quotient: 8 bits. Rounded intermediate: 9 bits.
- Twice-remainder comparison: 16 bits (`COUNT_WIDTH+1`).
- Channel tag: 6 bits.

The smaller overflow regression profile (`MAX_EVENTS=4`, count width 3, sum width 10) also elaborated and passed its overflow test.

## Divider and rounding pipeline

`tiny_bounded_divider_pipelined` has a capture stage followed by eight registered restoring quotient-bit stages. For bit positions 7 down to 0, each stage compares the full-width partial remainder against a widened `N<<bit`, conditionally subtracts, and sets that quotient bit. Valid, remainder, quotient, denominator, and channel tag travel together. The data path uses no division or modulo operator and no reciprocal approximation.

The pool issues one channel per cycle. Its registered divider output then passes through the separate combinational nearest-even decision into the channel-indexed output byte register. It increments when `2*r>N`, or when `2*r==N` and the quotient is odd. The valid-mean invariant guarantees a rounded result no greater than 255; the output retains the original defensive saturation to `8'hff`.

Accumulation uses the original acceptance, last-event inclusion, overflow, reset, and hold behavior. On a valid final event, state moves from `ACCUMULATE` to `ISSUE`; the final event’s sums and incremented count are visible to the following issue cycles. `ISSUE` now both launches channels and retires any divider tokens that have returned. `DRAIN` retires the remaining tokens. The last tagged channel write moves to `HOLD`, so `out_valid` cannot precede completion of all output bytes. Reset clears divider valids and pool state, canceling in-flight tokens.

## Directed verification evidence

Both runs used Vivado 2025.2 GUI-launched XSim, with isolated project/scratch directories below this experiment’s ignored `results/` directory and no waveform database.

| Test | Accepted | Retired | Reset-flushed | Latency | II | Checks | Errors |
|---|---:|---:|---:|---:|---:|---:|---:|
| Divider directed test | 235 | 229 | 6 | 8 cycles min/max | 1 cycle minimum | 919 | 0 |
| Pool equivalence and control test | 529 divider tokens | 516 | 13 | Original pool 64 cycles; pipelined pool 73 cycles | 1 channel issued per cycle | 70,968 | 0 |

The pool latency convention counts clock edges from the final accepted input event edge to the first cycle in which pooled `out_valid` is asserted. Seven valid samples were compared byte-for-byte against both the original pool and an independent integer nearest-even reference. The observed latency was 64 cycles for the original and 73 for the pipeline, a measured increase of 9 cycles per sample. The printed aggregate `additional_cycles=63` is the sum of those 9-cycle differences over seven compared samples, not one sample’s latency.

Coverage included denominator 1 and 16,384, zero and maximum valid numerator, exact quotients, below/above-half cases, even/odd halfway ties, varying denominators and channel tags, consecutive tokens, bubbles, divider reset with six tokens flushed, single/multiple/zero/all-255 pool samples, 64-channel byte comparison, two-event tie patterns, consecutive completed samples, output hold, reset during accumulation, reset during divider operation, reset during byte retirement, reset while output was held, the small-profile overflow case, exactly 16,384 valid all-255 events, and a 16,385-event overflow case.

Pool regression counters: 32,787 accepted main-pool input events, 18 output-valid vector assertions across both implementations (including the held-then-reset vector and overflow vector), 16 output handshakes, four reset-abort scenarios, seven complete reference-comparable samples, 529 divider tokens issued, 516 retired, and 13 canceled by reset. All 70,968 scoreboard checks passed. The separate small-profile overflow instance checked five accepted beats and error/zero-vector behavior; those beats are not included in the main-pool event counter.

## Diagnosed issues and corrections

The first pool run exposed a real isolated RTL scheduling defect: tokens returned before all 64 channels had been issued, while the RTL initially consumed outputs only in `DRAIN`; those early channel results were dropped. The RTL now retires outputs in both `ISSUE` and `DRAIN`. The first run also exposed a testbench sampling error: it checked input ready after the active edge, after the final-event state transition had legitimately deasserted ready. The testbench now records acceptance at the active edge. A follow-up counter correction samples token issue/retirement and output handshakes at the active edge, avoiding post-NBA undercounting. The corrected pool run passed with zero errors. The first failed run is retained separately in the ignored local run directory for diagnosis.

## Runtime notes

The first GUI launch from the sandbox could not reach `DISPLAY=:0`; host-display access then worked. A second launch failed before Tcl sourcing because an inherited 6 GiB virtual-address cap blocked Vivado Java heap reservation. The simulation-only runner now omits that synthesis-oriented cap while retaining the single-process check, repository-local scratch, and 300-second timeout. Subsequent GUI XSim runs compiled, elaborated, simulated, closed, and exited normally. The non-passing launch logs and the first pre-fix failing regression log are preserved under local `results/` (ignored by Git).

## Limits and next verification

This is an isolated initial directed pass, not Phase 3B.3 full verification. The experiment has not been integrated, synthesized, placed, routed, or tested on hardware. The test does not establish a 100 MHz or 200 MHz timing result. It does not measure sustained top-level acceptance throughput, nor held input-valid behavior throughout a busy-to-ready transition. Phase 3B.3 should extend reset/handshake assertions and exercise the established pooling and integrated fixture matrix before any synthesis decision.
