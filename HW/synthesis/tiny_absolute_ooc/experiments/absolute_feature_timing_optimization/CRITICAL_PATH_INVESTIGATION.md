# Phase 3C.1 — Absolute graph feature timing investigation

## Scope and protected baseline

This is a read-only arithmetic/timing investigation on `fedora_tiny_timing_dev` at `4f58cae96a13b58c3706720210f105caf39edf39`. The four protected tags resolve to the golden RTL commit `46c462ed1dfd25086ad23c46fab61f271ab4cd83`, BRAM commit `1a6ed2b39145cb7a26ec6261d585148b23fc0cb4`, pipelined-convolution commit `29984618b8c27cd5c2331b519bd9aa4de792ab0c`, and pipelined-pool commit `4f58cae96a13b58c3706720210f105caf39edf39`. The tracked tree and index were clean at investigation start. Existing checksums and the external checkpoint backup were verified before this work. The starting untracked path inventory is retained in `INITIAL_UNTRACKED_PATHS.txt`; its paths were not edited or removed. The original `fedora_hw_dev` worktree was inspected read-only and still has its 13 previously known tracked deletions.

No RTL, fixture, parameter, checkpoint, tag, or prior report was changed. No Vivado process or simulator was launched. The only new artifacts in this directory are this report, `validate_absolute_feature_arithmetic.py`, `arithmetic_validation_results.json`, and the preserved starting untracked-path inventory.

## Source and report identities

| Artifact | SHA-256 |
|---|---|
| `HW/src/feature_gen_tiny_absolute.sv` | `54284dfcc2b6a4a2594a8fec1004c2067c06953f5246ba7e0a328f284182b5f9` |
| `HW/src/edges_gen_tiny.sv` | `d60f3f2fc8419f5cfc4567f998496931e2efdc31b15513a585ae4aae0dcb54eb` |
| `HW/src/generate_graph_tiny_absolute.sv` | `d0a27bcca087976e66bdc8a47b594f8f686f2e5ff041546e06dbc007a92bae59` |
| `HW/src/mnist_pkg.sv` | `f451147135a144259013796e53790e5e4b10585dc6ba4efbc5586c15fcc6a903` |
| `HW/src/tiny_graph_conv1_absolute.sv` | `3666c533ce6c6d43444f492af098fd32d89e4e29a2dbe25fb068a55c88e08955` |
| `SW/data/edge_generator_absolute.cpp` | `696e435ad20663cd2e47ff717580694c982f54025337996e3097dc35a8a711c2` |
| `SW/generate_tiny_absolute_references.py` | `1ba3159d92f6242cbe4382de796ce8eaad93a7375ed2c78c9434f1bcbfe63fef` |
| Standalone feature timing report | `66cc4f5ebe0506ca3bb9976e67a271c6ee08d8bf2c21f721092867feecc00a32` |
| Integrated worst setup path report | `659a11cacfd7dc95177d88e3593cfd1929bd1bb474da81aabcfacc614cd70a28` |
| `validate_absolute_feature_arithmetic.py` | `5dfec604dd025b922a814764d87a0c3f75218363dd38a0cb2f25ee8f2ecadf40` |
| `arithmetic_validation_results.json` | `d7a4e5663dfa2edfd2ff3d5adf4edd0548fde177d965888176977dbfa4172d5c` |

The source paths above are protected by existing baseline manifests. Their verified hashes match those manifests.

## Authoritative feature contract

The protected integer RTL and `SW/generate_tiny_absolute_references.py` define the exact hardware-equivalence contract. The historical C++ generator is important provenance, but it accumulates float values and uses positive `std::round`; it is not the exact integer bit-level oracle.

For each event, the edge generator considers 21 slots. Slot offsets are `0,+10,...,+100,-100,...,-10` channels. It connects a previously stored event only when the candidate channel is in `[0,699]`, the prior timestamp is not later than the current timestamp, and the difference is at most 20,000. The feature engine consumes connected slots only. The separate Conv1 engine later adds its explicit self-loop; that self-loop does not participate in these two graph-feature means.

For a connected slot, the feature engine reconstructs the absolute source time as `event.t - dt` and the source channel as `event.f + slot_offset`. It sums the source coordinates and counts connected slots. For count `d>0`, each mean is

`mean = floor((sum + floor(d/2)) / d)`.

This is positive nearest-integer rounding with exact half ties upward (half-up), matching `std::round` for positive integer ratios. It is not nearest-even. With `d=0`, both means are explicitly zero and no division occurs.

The RTL then independently quantizes the integer means:

`Q = round_to_nearest_even(mean * 65535 / D)`,

with `D=1,000,000` for timestamp and `D=700` for channel. It increments the floor quotient when `2*r>D`, or when `2*r==D` and the floor quotient is odd, then clamps values above 65535. This second RNE operation is distinct from the preceding half-up mean. Combining the two stages into one rounded rational expression is not generally equivalent because it can remove or alter the first rounding.

Feature outputs are unsigned 16-bit Q16 values ordered timestamp then channel. The graph event and its 21 edge slots are forwarded unchanged. Reset clears the FSM, sums, count, means, outputs, and edge/event holding registers. `feature_gen_tiny_absolute` has no output-ready input: it pulses output-valid in `SEND_OUTPUT`; the graph wrapper keeps input-ready low for the one outstanding transaction until that pulse completes. The graph context is cleared on a last-event output by the edge generator.

## Numeric widths and bounds

Nominal input contract is timestamp `0..1,000,000` inclusive and channel `0..699`. Evidence for the inclusive time endpoint is the package comment (`T_WIDTH` max 1,000,000), the reference-generation configuration, and directed boundary tests. The RTL bus itself can represent timestamp values through 1,048,575 and channel values through 1,023; those extra bit patterns are not nominal legal graph inputs. The feature module does not add a synthesizable input-range clamp. Its simulation checks validate connected `dt` and reconstructed channel, while upstream graph/reference contracts provide legal events. For representable out-of-nominal means, the Q16 routine’s final 16-bit clamp remains part of observed RTL behavior.

| Quantity | Bound / width | Reason |
|---|---:|---|
| Neighbor count | `0..21`, 5 bits | 21 edge slots |
| Timestamp sum | `0..21,000,000`, 25 bits | 21 × 1,000,000 |
| Channel sum | `0..12,579` under slot/channel legality, 14 bits | Maximum across all center channels and all legal slots is at center 599 with all 21 slots; coarse independent bound 21 × 699 = 14,679 also fits 14 bits |
| Adjusted timestamp dividend | at most 21,000,010, 25 bits | `sum_t + floor(d/2)` |
| Adjusted channel dividend | at most 14,689 by the coarse bound, 14 bits | `sum_f + floor(d/2)` |
| Integer timestamp mean | `0..1,000,000`, 20 bits | Every member is at most the maximum source timestamp |
| Integer channel mean | `0..699`, 10 bits | Every member is a legal channel |
| Mean-divider remainder | `0..d-1`, 5 bits | `d<=21` |
| Twice mean-divider remainder | `0..40`, 6 bits | `2*(d-1)`, maximum at `d=21` |
| Timestamp Q16 product | `<2^36` | `(2^20-1)*65535 < 2^36` for every representable mean word |
| Channel Q16 product | `<2^26` | `(2^10-1)*65535 < 2^26` |
| Timestamp Q16 remainder / doubled remainder | `<1,000,000` / `<2,000,000`, 20 / 21 bits | Fixed divisor 1,000,000 |
| Channel Q16 remainder / doubled remainder | `<700` / `<1,400`, 10 / 11 bits | Fixed divisor 700 |
| Q16 result before clamp | at most 68,718 / 95,775 after RNE for all representable time/channel words | Both fit 17 bits; final result clamps to 16 bits |

For an exact tighter channel-sum bound, enumerating the 700 legal center channels and the 21 fixed slot offsets gives maximum `(sum=12,579, center=599, count=21)`. This is a small finite proof over center-channel choices; allowing every legal candidate to connect maximizes the nonnegative sum for each center. The coarse `d*699` bound is also sufficient to prove the 14-bit accumulator cannot wrap.

The RTL’s quantization function deliberately promotes numerator, divisor, quotient, and remainder to 64-bit unsigned temporaries. Products fit much narrower ranges above, but narrowing them is an optimization candidate only after explicit width/signedness proofs and equivalence checks. No such RTL change is proposed here.

## Timing evidence

The preserved standalone feature report and integrated Phase 3B.6 report agree:

- 10 ns OOC clock, WNS `-8.131 ns`, TNS `-53.357 ns`, 13 failing endpoints in standalone.
- Worst path `num_edges_reg[2]/C` to `quotient5/DSP_A_B_DATA_INST/A[0]` standalone; integrated hierarchy prefixes these with `conv1_stage/graph/u_feature_gen/`.
- Data path `17.812 ns`, logic `3.147 ns`, estimated routing `14.665 ns`, 77 logic levels.
- The path contains 4 CARRY8, 45 LUT5, 27 LUT6, and 1 LUT2. `num_edges_reg[2]` has fanout 149 in the preserved standalone report.

The endpoint is the A input register of a DSP instance named `quotient5`; the captured path ends at that input, so it does not include the DSP multiply/output arc. The path’s mapped LUT/CARRY net names use generated `quotient5_i_*` identifiers and include intermediate `mean_t*` nets. Their source-level correspondence is not unique enough to allocate exact delays to the `/`, `%`, or multiply operators. Confirmed evidence is that a path launched by the registered neighbor count crosses a deep generated quotient-related logic cone and reaches a DSP input. It is consistent with the RTL’s variable mean division and fixed-denominator quantization arithmetic, but assigning the full path to one exact source expression is an inference, not a report fact.

The report’s estimated route component is 82.3% of the total data delay, while logic is 17.7%; these are synthesis estimates, not routed measurements. The generated divider/remainder networks are difficult at 100 MHz because the RTL expresses variable division and modulo in one clocked state, and the quantization function also expresses 64-bit divide and remainder before rounding. Synthesis can lower those operations into long LUT/carry logic and multiplier/preprocessing cones with high fanout. The exact path does not prove every one of those operators lies on this single worst path; other failing paths and the source structure support investigating all of them.

The preserved standalone absolute feature result is 1,568 LUTs, 861 FFs, and 2 DSP48E2; WNS/TNS and worst path above. The combined graph generator result is 2,992 LUTs, 2,381 FFs, and 2 DSPs. The Phase 3B integrated accelerator result is 30,381 LUTs, 14,248 FFs, 2,303 CARRY8, 14 RAMB36E2 + 1 RAMB18E2, and 43 DSP48E2. These are measured preserved baselines, not candidate projections.

## Candidate exact arithmetic architectures

All estimates below are unmeasured. No candidate RTL was created.

### A. Registered restoring division

Use adjusted numerator `x=sum+floor(d/2)` and greedily test/subtract `d<<b` from the remainder. Timestamp requires 20 quotient bits; channel requires 10. A one-bit-per-cycle iterative implementation needs 20 or 10 cycles per mean (both lanes could run in parallel); a fully spatially pipelined implementation has the same stage count and can accept one new pair per cycle after fill. A grouped design can do multiple quotient bits per stage at the cost of a longer compare/subtract cone.

The arithmetic is exact by the standard quotient-bit invariant. Intermediate remainder needs the full adjusted-numerator width (25 bits for time, 14 for channel); shifted denominators and subtraction must be explicitly widened to those widths plus a comparison carry bit where appropriate. It uses LUT/carry arithmetic and FFs, normally no DSP. Full pipelining adds many registers and roughly 20 stage boundaries. For this single-outstanding event frontend, an iterative form is likely to add close to 20 cycles to event latency; a spatial pipeline is useful only if the FSM is also changed to overlap independent events. Reset must invalidate all stage-valid bits. This is the simplest exact baseline but may be unnecessarily slow and register-heavy.

### B. Small-denominator reciprocal, multiply, and exact correction

Only `d=1..21` is reachable for a nonempty mean. For timestamp choose `K=25`: `x<=21,000,010<2^25`. For channel choose `K=14`: coarse bound `x<=14,689<2^14`. Define `M_d=floor(2^K/d)` and `q0=floor(x*M_d/2^K)`. For `d>=2`, `M_d` uses at most K bits; for `d=1`, `M_1=2^K` needs K+1 bits and can simply bypass the multiplier with `q=x,r=0`. Let `r0=x-q0*d`. Since `M_d/2^K <= 1/d` and its shortfall is `<1/2^K`, with `x<2^K` the quotient estimate is never high and is less than one below the exact quotient. Therefore `r0` is in `[0,2d)` and one `r0>=d` correction yields exact quotient and remainder. `d=0` is separately bypassed to the RTL’s zero-neighbor result.

The 21-entry reciprocal table can be small, but table access and operand muxing need timing consideration. The timestamp product is up to 25×25 bits for d>=2 (50-bit result); channel is up to 14×14 bits for d>=2 (28-bit result). A ZU7EV DSP48E2 multiplier is 27×18 signed, so the timestamp multiply likely needs decomposition across DSP resources and unsigned/sign handling; a one-DSP claim is not justified. A rough mapping estimate is two DSPs for the timestamp product and one for channel, before deciding whether lanes share hardware. Exact correction uses a small d×q multiply or equivalent shift/add plus compare/subtract. These are resource estimates only.

A one-cycle combinational implementation may still be too deep. Registering lookup/product, then residual/correction can yield a short multi-cycle result while preserving a low initiation interval. If the engine remains one-event-at-a-time, pipeline fill/drain can add latency without throughput benefit; compare a modestly grouped restoring version as a synthesis control. Reset/valid metadata must carry count and both lane identities through every stage.

### C. Specialized fixed-denominator Q16 normalization

After mean rounding is complete, normalization has only two fixed divisors. It is mathematically independent of the variable `d` divider. For input mean width W and fixed denominator D, choose K=W and `C=floor(2^K*65535/D)`. Form `q0=floor(mean*C/2^K)`, then exact residual `r0=mean*65535-q0*D`. Because `mean<2^K`, reciprocal underestimation is less than one quotient unit; `q0` is exact or one low. Correct once if `r0>=D`, then perform the exact original RNE test on corrected quotient/remainder, then clamp. Keep the mean half-up operation as a separate prior stage.

For timestamp: K=20, C=68,718 (17 bits). For channel: K=10, C=95,868 (17 bits). The product widths are 37 bits for the reciprocal products (20×17) and 27 bits for channel (10×17), with required slicing after the K-bit shift. Residual reconstruction needs the original exact numerator and q0×D; because D is constant, multiplication can be constant shift/add logic. A shared `mean*65535` term can be written as `(mean<<16)-mean`, but this is equivalent only if full width is retained. Saturation and RNE remain after exact correction. This architecture was exhaustively validated over every representable input mean bit pattern, including out-of-nominal patterns that reach the RTL ports. It likely shortens the fixed division/remainder cone; resource and timing effects are unmeasured.

### D. Registered separation of accumulation result, mean, and Q16 stages

Capture sums/count after the last edge slot; register adjusted numerator and count; perform exact variable division/reciprocal estimate; register corrected mean; perform fixed Q16 reciprocal product and residual/RNE; register output bytes. Keep the two rounding points distinct. This creates clean timing boundaries and makes valid/reset propagation explicit. Depending on implementation, this likely adds 2–5 cycles over the current one-state mean and one-state quantization sequence; that count is a design estimate, not a measurement. It can be combined with B+C. Registering after accumulation also prevents the high-fanout count from feeding a long division/quantization cone in the same cycle. Data/valid/denominator tags must be aligned; reset must drop outstanding tokens. The graph wrapper currently accepts only one transaction at a time, so a multi-event II claim would require a deliberate upstream/FSM redesign and is not assumed.

### E. Denominator-specific exact arithmetic

A 21-way case split could synthesize per-count constant divide networks or lookup/shift-add forms. It avoids a general divisor but may create a large parallel network and a wide output mux. The count is only five bits, yet doing every constant network in parallel may replicate logic. A table of reciprocal constants plus exact correction (B) is more compact in principle. Timing, LUT and DSP use are unmeasured. This candidate is best treated as an implementation variant of B, not assumed superior.

## Independent arithmetic and fixture validation

`validate_absolute_feature_arithmetic.py` uses Python integer `divmod`; expected values are not generated by translating RTL. Fixed seed: `0x3C1_2027` (decimal 62,988,327).

- Variable mean division: all denominator values 1–21; 514 directed boundary cases and 100,000 deterministic legal random sums; exact comparison of restoring and reciprocal quotient/remainder to Python `divmod`; 924 additional quotient/remainder rounding-identity checks. No invalid `sum/count` combinations were used. Maximum adjusted dividend tested/bounded is 21,000,010, below `2^25`.
- Constant normalization: exhaustive 1,048,576 representable 20-bit timestamp means and all 1,024 representable 10-bit channel means. Every candidate output and tie flag matches direct Python integer RNE plus clamp. Reciprocal coefficients are 68,718 and 95,868. This is exhaustive for the input bit-pattern domains, not for all feature-event sum/count combinations.
- Immutable fixtures: directed, randomized, SHD sample 0, sample 1, and sample 2. Counts were re-read from actual files: 35,786 events, 28 samples, and 454,047 connected edges. Both scalar features were checked per event (71,572 values). There were 1,647 zero-neighbor events; maximum observed count was 21. Maximum observed sums were timestamp 11,445,312 and channel 12,579. Candidate exact arithmetic had zero mismatches against all protected `features.mem` words and zero against `features_historical.mem` words.
- The protected PyTorch-float quantized feature files differ in 26 scalar bytes across SHD captures (11, 2, and 13). The fixture metadata records those same counts; the integer reference documents that these are float32/quantizer boundary differences. This is not a mismatch against the protected integer RTL contract. No fixture was changed.

The reciprocal proof covers all legal numerators, not just the sampled values: for `x<2^K`, `0 <= x/d - x*M_d/2^K < x/2^K < 1`; therefore the floored estimate is the exact quotient or one smaller. Residual correction proves exact remainder. The test suite validates boundary cases for every d and samples interior legal sums deterministically. The fixed-divisor proof has exhaustive input-word coverage as above.

## Candidate recommendation for Phase 3C.2

First build one isolated Tiny-specific experimental feature engine, leaving `feature_gen_tiny_absolute.sv` and all protected wrappers unchanged. Recommended initial variant: exact floor-reciprocal division for the 1–21 neighbor count, with separate timestamp K=25 and channel K=14 tables, explicit one-step residual correction, and the exact existing half-up mean result. Follow it with separate registered stages for corrected means and fixed Q16 normalization using the exhaustively checked K=20/K=10 constant reciprocal plus exact residual correction and nearest-even rounding. Preserve the zero-count bypass and saturation behavior.

This choice has an exact full-domain argument, a small denominator set, and avoids a 20-cycle serial divider. Use a cautious implementation with named intermediate widths and one arithmetic transaction per graph event. Do not claim an achieved clock or cycle count before RTL verification and synthesis. The principal risk is the wide timestamp reciprocal product and its DSP decomposition/routing; synthesize the variable-mean-only and normalization-only cuts separately if the first combined experiment obscures which cone dominates. A small grouped restoring implementation is the correctness/performance fallback if reciprocal mapping is too expensive.

Expected design trade-off, not measured: a registered reciprocal/correction flow may add a few feature-finalization cycles and several DSP/LUT/FF resources while reducing the long quotient network. It could also retain a multiplier-dominated critical path or worsen routing. The standalone baseline currently reports 1,568 LUT / 861 FF / 2 DSP; compare against that exact profile under the same 10 ns OOC settings. The feature stage is serialized over one event and 21 edge slots. A candidate must separately report input-accept interval, accepted-event-to-output latency, and arithmetic stage latency; the old 70-cycle graph latency is a recorded simulation baseline, not proof of a sustainable system rate. No throughput benefit should be claimed unless tested with valid held whenever ready is asserted.

## Phase 3C.2 verification plan

1. Add an isolated arithmetic testbench for every denominator 1–21, zero count, maximum sums, quotient/remainder boundaries, reciprocal correction at both exact and one-low cases, Q16 ties of even and odd floor quotients, and saturating representable out-of-nominal means.
2. Compare the candidate feature module against the protected module transactionally for all five immutable fixture directories. Check event metadata/edge pass-through, both 16-bit outputs, sample boundaries, and ready/busy acceptance. Keep the fixed integer reference as an independent third path.
3. Test all 21 connected slots, count 0/1/21, timestamp and channel endpoints, invalid channels only according to the documented interface contract, reset in each new arithmetic stage, held-valid while busy, and back-to-back samples. Count accepted, completed, and reset-aborted events separately.
4. Measure edge-stage latency, feature-stage latency, graph input-to-output latency, sustained-valid event acceptance interval, and output interval using active-edge sampling. Separate driver spacing from hardware-limited acceptance.
5. Only after exact directed/full fixture equivalence passes, perform one standalone OOC synthesis against the preserved feature profile. Then integrate only in a separately authorized phase and rerun the complete graph/Conv1 and full integrated reference regressions.

## Remaining uncertainties

The source does not impose a synthesizable nominal time-window input check; the external legal event contract must remain explicit. Generated `quotient5_i_*` cell names do not provide a unique RTL operator mapping, so the critical path cannot be assigned fully to a specific `/`, `%`, or quantization expression from the preserved report alone. Reciprocal implementation size, DSP decomposition, fanout, route estimate, clock frequency and event latency remain unmeasured. The user’s supplied Phase 3C.1 request ended partway through its event-processing-latency section; this report covers the visible requested investigation and records latency only where existing evidence or FSM structure supports it.
