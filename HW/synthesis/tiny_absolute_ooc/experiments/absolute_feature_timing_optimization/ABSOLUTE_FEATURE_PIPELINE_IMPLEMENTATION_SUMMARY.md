# Phase 3C.2 — Absolute feature arithmetic pipeline implementation

## Baseline and scope

The experiment was run on branch `fedora_tiny_timing_dev` at protected HEAD `4f58cae96a13b58c3706720210f105caf39edf39`. Protected tags and earlier portable checksum manifests were checked before implementation and again after the tests. The Phase 3C.1 report, validator, result JSON, and starting untracked-path inventory were read and left unchanged. No golden RTL, parameter, fixture, weight, checkpoint, classifier file, DCP, or prior report was edited. The Phase 3C.1 checksum manifest named in the request was not present in this checkout; its report and validator hashes were checked against the source-recorded values instead.

This phase added an isolated mean/requantization datapath and a feature-generator wrapper. It did not change `HW/src/feature_gen_tiny_absolute.sv`, the graph wrapper, or the complete accelerator. No synthesis or integrated accelerator regression was run.

## Source hashes

| Source | SHA-256 |
|---|---|
| Protected `HW/src/feature_gen_tiny_absolute.sv` | `54284dfcc2b6a4a2594a8fec1004c2067c06953f5246ba7e0a328f284182b5f9` |
| `tiny_absolute_mean_reciprocal.sv` | `37c35a03c61339a37ebe3e8d84d6650992bbcdd844907ac7b0b65bce95fee8dc` |
| `tiny_absolute_q16_normalization.sv` | `4cf8302951a4af08e96dceb26d23caaf193a0a5591c0f12c65a87e24f101c7b1` |
| `feature_gen_tiny_absolute_pipelined.sv` | `0f2f4d72ef8c958ee8b47ee227feba671260f2037edbe580b0e1a8d702d2b2af` |

The complete source/testbench compile allowlist is in `PHASE3C2_SOURCE_ALLOWLIST.txt`; the portable manifest includes its SHA-256.

## Exact arithmetic

The protected contract is the one documented in `CRITICAL_PATH_INVESTIGATION.md`: for connected-neighbor count `d>0`, the mean is `floor((sum + floor(d/2))/d)` (positive half-up); for `d=0`, the mean is zero. Q16 normalization is then performed separately as nearest-even rounding of `mean*65535/D`, with `D=1,000,000` for time and `D=700` for channel, followed by the original 16-bit clamp. The two rounding operations remain separate.

`tiny_absolute_mean_reciprocal.sv` uses the proved floor reciprocal `M_d=floor(2^K/d)`: timestamp `K=25`, channel `K=14`, for counts 2 through 21. Count 0 has an explicit zero bypass; count 1 has an exact identity bypass. Products are kept at 50 bits (25×25) and 28 bits (14×14). The estimate is never high and can be at most one below the exact quotient over the Phase 3C.1 numerator bounds, so the residual is reconstructed at 30 bits / 19 bits and corrected once when it is at least the denominator. The output carries exact quotient, adjusted-numerator remainder, half-up mean, valid, and a 16-bit transaction tag. The RTL also contains simulation-only range assertions for the supported count and sum domain.

`tiny_absolute_q16_normalization.sv` uses the Phase 3C.1 constants 68,718 and 95,868 with 20- and 10-bit reciprocal shifts. The exact numerators `(mean<<16)-mean` are retained at 36 and 26 bits; reciprocal products are 37 and 27 bits. The one-low estimate is corrected using the exact numerator and `q0*D`, then the original nearest-even test is applied with widened doubled remainders. The 17-bit rounded results are clamped to 16 bits. No variable `/` or `%` is used in either production arithmetic module.

## Reciprocal constants and register boundaries

The table constants are `floor(2^K/d)`; `d=0` and `d=1` do not use the table. The count-1 path is an exact identity (`q=x`, `r=0`).

| d | Timestamp K=25 | Channel K=14 |
|---:|---:|---:|
| 2 | 16,777,216 | 8,192 |
| 3 | 11,184,810 | 5,461 |
| 4 | 8,388,608 | 4,096 |
| 5 | 6,710,886 | 3,276 |
| 6 | 5,592,405 | 2,730 |
| 7 | 4,793,490 | 2,340 |
| 8 | 4,194,304 | 2,048 |
| 9 | 3,728,270 | 1,820 |
| 10 | 3,355,443 | 1,638 |
| 11 | 3,050,402 | 1,489 |
| 12 | 2,796,202 | 1,365 |
| 13 | 2,581,110 | 1,260 |
| 14 | 2,396,745 | 1,170 |
| 15 | 2,236,962 | 1,092 |
| 16 | 2,097,152 | 1,024 |
| 17 | 1,973,790 | 963 |
| 18 | 1,864,135 | 910 |
| 19 | 1,766,022 | 862 |
| 20 | 1,677,721 | 819 |
| 21 | 1,597,830 | 780 |

| Registered boundary | Captured data and metadata | Combinational work before next boundary | Valid/reset behavior |
|---|---|---|---|
| Mean S1 | Adjusted time numerator 25b, channel numerator 14b, both reciprocal values (25b/14b), count 5b, tag 16b | Add `floor(d/2)` and select reciprocal | `s1_valid <= in_valid`; all registers reset to zero |
| Mean S2 | Exact products 50b/28b, original numerators 25b/14b, count 5b, tag 16b | Unsigned 25×25 and 14×14 products; count 0/1 bypass | `s2_valid <= s1_valid`; all registers reset to zero |
| Mean output | Quotients, exact adjusted remainders, 20b/10b means, tag | Form q0*d residual at 30b/19b; one correction compare/subtract | `out_valid <= s2_valid`; reset drops token |
| Q16 S1 | Reciprocal products 37b/27b, exact numerators 36b/26b, tag | Multiply mean by 17b constants 68,718 / 95,868 and form `(mean<<16)-mean` | `s1_valid <= in_valid`; reset clears valid/data |
| Q16 S2 | 17b quotient estimates, exact numerators, q0*D products at 37b/27b, tag | Shift reciprocal products for q0; constant-denominator products | `s2_valid <= s1_valid`; reset clears valid/data |
| Q16 output | Floor quotient, exact remainder, clamped feature bytes, tag | One residual correction, doubled-remainder RNE and 16-bit clamp | `out_valid <= s2_valid`; reset drops token |
| Feature wrapper | Held event/edge vector; 25b/14b sums; count 5b; active tag | 21-edge scan, then one mean and one normalization token | FSM and pipes reset together; output valid pulses in `SEND_OUTPUT` |

The three-stage arithmetic pipelines accept on each cycle with valid data. The displayed two-cycle latency is the difference between the accepted active edge and the registered output-valid active edge; it is not the number of pipeline registers.

## Pipeline and event behavior

Both arithmetic blocks have three registered boundaries in the RTL and a measured issue-to-output latency of two active-edge intervals. Each accepts a token every cycle when driven continuously (measured II = 1). Valid and tags are reset with the data pipeline.

The feature wrapper retains the protected 21-slot scan, connected-edge filtering, timestamp reconstruction, signed channel offset mapping, sums, feature ordering, and no-ready output interface. It holds one event and its edge vector while the mean and normalization pipes run. FSM states are `IDLE`, `ACCUMULATE`, `ISSUE_MEAN`, `WAIT_MEAN`, `WAIT_NORMALIZE`, and `SEND_OUTPUT`. There is no overlap between arithmetic and a later event’s accumulation because this isolated wrapper still accepts one event at a time. Reset returns the FSM to idle and resets arithmetic valid state, dropping in-flight tokens.

## Directed fixtures and measured results

Fixture generation uses deterministic Python integer `divmod` and exact half-up / nearest-even rules (seed `63053863`). The mean fixture has 11,847 unique rows and covers every count 0 through 21. For nonzero counts it includes legal boundary and quotient/remainder cases plus deterministic samples. Reciprocal correction was exercised both ways in each lane: timestamp 2,448 corrected / 9,238 unchanged; channel 2,980 corrected / 8,706 unchanged. The normalization fixture has 1,594 rows, including representable input boundaries, correction cases, and both quotient parities at exact halfway ties for each denominator.

The final Vivado 2025.2 GUI-launched XSim run completed all three benches:

| Test | Fixture cases | Accepted | Retired | Reset-flushed | Reported TB checks | Errors |
|---|---:|---:|---:|---:|---:|---:|
| Reciprocal mean | 11,847 | 11,851 | 11,849 | 2 | 11,849 output records | 0 |
| Q16 normalization | 1,594 | 1,598 | 1,596 | 2 | 1,596 output records | 0 |
| Feature equivalence | 32 events | 32 normal fixture events per engine; 4 reset probes per engine | 32 normal outputs per engine; 4 recovery outputs per engine | 4 pipelined probes; 2 baseline probes completed before reset | 72 output records across both engines and recovery | 0 |

For the arithmetic benches, each retired record compares the tagged arithmetic result fields against independent fixture expectations and checks two-edge latency; the reported `checks` value is a record count, not a count of individual bits. Continuous issue and retirement streams measured II = 1. Mean and normalization token accounting each balanced as accepted = retired + reset-flushed after drain.

The directed fixture contains 32 events and 220 connected edges; six events have no connected neighbors and the maximum count is 21. Its center channels include both 0 and 699, connected slots exercise positive and negative offsets, and connected `dt` values span 1 through the inclusive 20,000 limit. The feature bench checked timestamp and channel features for all 32 directed events from the immutable integer feature fixture against both the protected generator and the experimental generator (64 scalar feature values per implementation, 128 scalar comparisons total). Metadata and complete 21-slot edge vectors were checked for both implementations (64 fixture output records total). Both engines accepted and completed all 32 fixture events in order. Measured latency was 24 cycles baseline and 29 cycles experimental (min = max for each); minimum acceptance interval was 25 and 30 cycles respectively. Four reset probes were accepted per engine: the baseline completed two before reset and aborted two; the experimental aborted all four. Each reset phase was followed by four successful recovery outputs per engine. No stale post-reset output was observed.

The 29-cycle complete experimental event latency and 30-cycle minimum acceptance interval are measured in this standalone simulation. Relative to the protected baseline, this adds five cycles per serialized event. For illustration only, fully serialized added work is 56,365 cycles for 11,273 events, 46,930 cycles for 9,386 events, and 52,120 cycles for 10,424 events. At hypothetical 100 MHz these are 0.56365 ms, 0.46930 ms, and 0.52120 ms; at hypothetical 200 MHz they are 0.281825 ms, 0.234650 ms, and 0.260600 ms. The largest listed SHD sample is 11,273 events. These are arithmetic projections from the measured +5-cycle acceptance interval, not integrated graph-wrapper measurements or FPGA performance claims.

## Runner corrections and evidence

The initial GUI attempt used Vivado’s default 1000 ns simulation runtime and XSim truncated a long fixture plusarg path; that attempt is preserved separately and is not counted as a functional result. The next attempt set runtime to `all`, used a short temporary symlink to the unchanged fixture, passed both arithmetic benches, then failed elaborating the feature testbench because it cast a packed array as `edge_type`. That testbench-only type issue was fixed by declaring the fixture array with the package’s packed edge type. The final exact-source-allowlist run (`results/run_20270102_123735.log`) passed all three tests. The prior complete run (`results/run_20270102_122956.log`) also passed before the unused edge-generator file was removed from the project source set. The compact final log is `results/compact_20270102_123735.log`. Full failed and final GUI logs remain preserved locally. Simulator-generated project, scratch, and waveform artifacts are excluded by the experiment-local `.gitignore` and are not part of the portable Phase 3C.2 manifest.

The run used Vivado 2025.2 GUI/XSim with one simulator job, repository-local `TMPDIR`, no synthesis memory cap, and a 900-second timeout. Vivado printed warnings that large testbench reference arrays could not be added to the default wave view because they exceed its display limit; they were not logged as waveform data, and no WDB was created. No timing or resource result is inferred from behavioral simulation.

## Preliminary resource view and limitations

The timestamp reciprocal product is 25×25 bits and the channel product is 14×14 bits. Based on DSP48E2 operand limits, the timestamp multiplier may require more than one DSP or decomposition; this is an unmeasured estimate. The fixed normalization multipliers and correction/subtraction logic may map to DSPs or LUT/carry logic. Added pipeline state includes products, exact numerator/residual operands, tags, means, and valid bits. No LUT, FF, DSP, or timing numbers are claimed.

The exact compile allowlist is recorded in `PHASE3C2_SOURCE_ALLOWLIST.txt`; the edge generator is absent because testbench-provided edge vectors are supplied directly. The feature test uses the existing 32-event directed fixture and deliberately targeted reset probes; it does not establish the full 35,786-event fixture matrix or integrated behavior. Full standalone verification, complete graph-wrapper handshake behavior, and integration remain for later approval. Out-of-legal-domain sums up to the maximum representable 25-bit/14-bit input words were not exercised: the supported feature contract bounds sums by neighbor count and source-coordinate ranges, and simulation-only guards enforce that domain. The normalization module did cover every fixture-provided bit-width boundary, including maximum representable mean words. The protected graph wrapper’s approximately 70-cycle baseline must not be treated as an optimized measurement. The measured +5 event cycles suggest serialized overhead, but actual overlap and end-to-end latency require isolated integration verification.

## Integrity status

Golden sources, prior manifests, parameters, checkpoints, weights, references, tags, and the external DCP backup remained unchanged in the final audit. The Git index stayed clean and no tracked files changed. All original untracked artifacts were preserved. The Phase 3C.1 checksum manifest was unavailable, as noted above. No Vivado/XSim process remained after the run. No synthesis, full integrated verification, staging, commit, or tag operation was performed.
