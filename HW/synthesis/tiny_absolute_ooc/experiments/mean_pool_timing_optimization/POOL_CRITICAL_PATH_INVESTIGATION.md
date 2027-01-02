# Phase 3B.1 — Global mean pooling critical-path investigation

## Protected baseline and scope

- Worktree: `fedora_tiny_timing_dev` at `29984618b8c27cd5c2331b519bd9aa4de792ab0c`.
- Parent / Phase 3A baseline: `1a6ed2b39145cb7a26ec6261d585148b23fc0cb4`.
- Tags remain: `tiny-absolute-rtl-verified-v1` → `46c462ed1dfd25086ad23c46fab61f271ab4cd83`; `tiny-absolute-bram-integrated-verified-v1` → `1a6ed2b39145cb7a26ec6261d585148b23fc0cb4`; `tiny-absolute-pipelined-integrated-verified-v1` → `29984618b8c27cd5c2331b519bd9aa4de792ab0c`.
- The Git index was clean at investigation start. The eleven prior excluded diagnostic paths remained untracked and untouched. A separate empty, zero-byte untracked root file named `N,` was also present during this investigation; it was not opened for writing, renamed, or removed. No protected source, model, fixture, or tag discrepancy was found.
- No Vivado, synthesis, RTL simulation, placement, routing, or bitstream command was run.

### Hash evidence

| Artifact | SHA-256 |
|---|---|
| `HW/src/tiny_mean_pool.sv` | `f3af633911597a015274ac82b23ea325ad591bbc8417cfcdbf827d88cddad37c` |
| `HW/tb/tb_tiny_mean_pool.sv` | `8a9bdf2a7cd42419dd8c9c293e17a5559b30fb9c68adbddc06196e2745082388` |
| `HW/tb/tb_tiny_mean_pool_sum_overflow.sv` | `efd4347b994fc8e7a47909d0424bfdbd34f89bad65f2cd56b3ce972014c0093a` |
| `SW/tiny_conv1_integer_reference.py` | `d329a03bac5b21c2ca6830f8acf963a34c529676aaf524f181a7f8cca3a5af6a` |
| `SW/generate_tiny_pool_reference.py` | `3c806e136b277fceaf888a931f169253f5ffce70a0e556d658b5e41af5052494` |
| Standalone pool `SYNTHESIS_SUMMARY.md` | `228556e0d476eccddf0adcb1b7dfeec2f7ec396eb0dc8c4dd3670edbe63c40cc` |
| Standalone `timing_summary.rpt` | `7b75ddc08435f8f1c278821b501f6b58362b2ae0d4b862ae19394c2f1c62dc19` |
| Integrated pipelined synthesis summary | `cf1ca5cbd5e77a33310e528c689d06efb8face18fec53fbc3c8fa5c3b6aa0408` |
| Integrated pool-scoped `timing_pool.rpt` | `1ffbb08664e4ca9b53512b1ce3f3d75358334b3f7eea207844baaadf4b331ed3` |
| Integrated `setup_timing_summary.rpt` | `d51e53216e6664181a369cad8ad05d47f77d74ae8eb409681c7361989fc071b4` |
| Integrated DCP | `82e20f9f9f1fee8eeae6ab709f9644117708bcc0e0836928f611f7599eb44262` |
| Phase 3A portable candidate checksum manifest | `26fa9cdb8a0a2db6c462101226f5e63ae3ef71a76cb3ed7826e2343074770d38` (verified with `sha256sum -c`; the manifest itself is unchanged from the commit) |

The protected-source, reference-fixture, integrated-source, and portable Phase 3A checksum manifests passed. The checkpoint copy in `~/MAINPROJECT/FPGA_BASELINE_BACKUPS/tiny_pipelined_v1/` passed its backup checksum manifest, including all four DCPs. The protected checkpoint/parameter values remain:

| Parameter artifact | SHA-256 |
|---|---|
| Float checkpoint | `a394cf54c273a23cdef1c83861090849a99ccd79c549bcfa75aa8372d94ecb5a` |
| Calibrated checkpoint | `375ece2c766b10879c0bc98c548bbe36c7df57c3d1175cc948f2c6416ab3d2b4` |
| Quantized checkpoint | `944c4e7319411d8d687dd57ff41a99f33e90ecdac4ea39928f29a725e88e60e7` |
| Conv1–Conv4 memories | `97a4408eef2cd89f61a731dde14533833aca2c997016d8bf96357e3b7d1ffb69`, `792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183`, `85ab9b434580a09d1301d8b347891b4b790cdd5b5dcb4412e1b2918474e33506`, `a9e404d30b0b72fd996befbf4b9c129888ce9050938b8237a27a6a948c7c62e9` |
| Host classifier parameter header | `7f0f83e4960af95e3d5c9db10b546a33c3d29d590985dcc0c6794ab856200993` |

The Phase 3A portably recorded fixture and source manifests were verified as whole files; no fixture was regenerated.

## Existing pooling behavior

The synthesizable module is `HW/src/tiny_mean_pool.sv`, instantiated with `CHANNELS=64`, `MAX_EVENTS=16384`, `COUNT_WIDTH=15`, and `SUM_WIDTH=22`. Inputs are 64 unsigned bytes per event. It has `ACCUMULATE`, `DIVIDE`, and `HOLD` states.

During `ACCUMULATE`, a valid/ready event updates all channel sums and increments the event count. The event with `in_last=1` is included in those nonblocking updates; the next state is `DIVIDE`, so division sees the updated sums/count. One selected channel is written each `DIVIDE` clock, in ascending channel order. The selected sum is `sums[channel_index]`. Both `/ count` and `% count` appear as variable operators in the same `always_comb` block. Round-to-nearest-even is applied from quotient and remainder. `out_valid` rises in `HOLD` after the last channel is written; the output vector and error flag hold until `out_ready`, while `in_ready` remains low.

There is no empty-sample transaction encoding; no output is produced without an accepted event carrying `in_last`. Synchronous reset clears state, count, overflow, sums, and output bytes. Counter overflow (an event beyond `MAX_EVENTS`) or a detected sum overflow enters drain behavior: events are accepted/discarded through `in_last`, then `out_error` is asserted with a zero vector held in `HOLD`. The existing output saturation to 255 remains present even though valid bounded inputs cannot exceed 255 after averaging.

### Latency boundaries

The pool itself executes 64 `DIVIDE` state edges after accepting the final Conv4 event, one output channel per edge. It then exposes the vector in `HOLD`. A held output adds however many clocks the consumer keeps `out_ready=0`; no next sample is accepted meanwhile.

The existing integrated testbench labels a different quantity `final_event_to_valid`: its expression is `cycles - accepted_cycle[final_event]`, where `accepted_cycle` is captured at the **top-level input** handshake. It therefore includes graph generation and all convolution work, not only pooling finalization. Existing single-SHD-sample averages are 364 cycles for the non-pipelined BRAM cascade and 376 cycles for the pipelined cascade; these are not direct measurements of the pool’s internal 64-cycle division interval. The integrated report records a 12-cycle difference between cascades. A separate DIVIDE-state reset regression was not present in the Phase 3A integrated flow test.

Existing pooling tests cover seven samples / 32,780 events / 761 checks, including a 16,384-event sample and 16,385-event overflow. The narrow-sum overflow test passed 69 checks. Existing independent integer reference uses `q=n//d`, `r=n-q*d`, then increments when `2r>d` or when `2r==d` and `q` is odd (`SW/tiny_conv1_integer_reference.py:17`). Pool reference generation sums per-channel integer Conv4 bytes by sample and uses that helper (`SW/generate_tiny_pool_reference.py`).

## Preserved timing evidence

The standalone OOC run used Vivado 2025.2, `xczu7ev-ffvc1156-2-e`, and a 10 ns clock. It measured 3,092 LUTs, 1,990 FFs, 515 CARRY8, no RAM/DSP, WNS −8.878 ns, TNS −4,545.717 ns, 512 failing setup endpoints of 3,978, and no unconstrained internal endpoints. The summary gives worst data delay 18.859 ns (6.598 ns logic / 12.261 ns estimated route), 97 logic levels including 62 CARRY8, 139.049 s synthesis time, 3,856,824 KiB peak RSS, and zero swap operations. This is a synthesis estimate, not timing closure.

In the integrated pipelined OOC report, the worst path is:

`pool_stage/sums_reg[51][21]/C` → `pool_stage/out_features_reg[0][0]/D`

It has WNS −8.928 ns, TNS −5,229.615 ns, 653 failing setup endpoints of 32,828, and 18.909 ns data delay (6.677 ns logic / 12.232 ns estimated route). Vivado reports 98 logic levels: 62 CARRY8, 21 LUT2, 6 LUT6, 3 LUT5, 2 LUT4, 1 LUT3, 1 LUT1, 1 MUXF7, and 1 MUXF8. The detailed path begins at a sum-register carry output and first passes through logic and F7/F8 muxing, then a long sequence of CARRY8/LUT stages to the output-byte register. The standalone and integrated reports therefore agree on a sum-to-output, carry-heavy path.

**Confirmed:** the critical path originates at a selected channel sum bit and terminates at an output feature register; a wide carry-chain cone dominates the logic-level count. The report includes an early mux structure and 62 CARRY8 cells. **Not established:** an exact one-to-one mapping of each carry segment to `/`, `%`, the `2*remainder` compare, quotient increment, saturation, or output-channel selection. The RTL has variable divide and modulo operators, so they are the leading arithmetic suspects, but the report does not label synthesized carry cells by source operator. It also does not establish whether Vivado shared quotient/remainder logic. The 12.232 ns route estimate is from an unplaced OOC design and is not routed timing.

The 64-way `sums[channel_index]` selection is a candidate contributor. F7/F8 muxes are visible, but their exact source-level use is not conclusively mapped. Likewise, the endpoint enable/byte selection may be influenced by channel-index decoding, but the reported path terminates at D and does not prove an output-selection bottleneck. External delays are absent in OOC; internal endpoints are constrained.

## Mathematical bounds and widths

For each accepted feature byte `x_i` and nonempty count `N`:

`S = Σ x_i`, with `0 ≤ x_i ≤ 255`, so `0 ≤ S ≤ 255N`.

For `1 ≤ N ≤ 16,384`:

- `S_max = 255 × 16,384 = 4,177,920 < 2^22`; 22 accumulator bits are sufficient.
- `N` needs 15 bits because 16,384 is representable and counts 0 through 16,384 are used.
- The pool detects the next event when `count >= MAX_EVENTS`, so exactly 16,384 events can be accumulated; a 16,385th event causes error/drain behavior and is not included.
- `q=floor(S/N)` obeys `0 ≤ q ≤ 255`; exactly eight quotient bits suffice for valid samples.
- `0 ≤ r=S−qN<N≤16,384`, so the remainder needs 14 bits for valid `r` values (0…16,383), or 15 bits when represented in the existing 15-bit denominator-sized datapath.
- `2r ≤ 32,766 < 2^15`; 15 bits suffice for the doubled remainder under the bound. A 16-bit temporary is a simple explicit-safe implementation width.
- The largest shifted denominator for an 8-bit quotient step is `N<<7 ≤ 2,097,152 < 2^22`; use 22-bit compare/subtract operands.
- A 9-bit rounded result is sufficient to detect a carry/saturation case while preserving the current byte clamp. On valid data, `q=255` implies `S=255N` and `r=0`, so rounding cannot produce 256. Retain existing overflow/error handling rather than relying on this invariant for malformed transactions.

No width change to the golden RTL is proposed. The inequalities assume valid accepted unsigned bytes and nonzero count. The existing overflow path avoids dividing invalid/overflow samples; `count==0` in `DIVIDE` is unreachable through the documented handshake/state transitions.

## Exact nearest-even rule

Given `S=qN+r`, `0≤r<N`, the exact result is:

- `q+1` if `2r>N`;
- `q+1` if `2r=N` and `q` is odd;
- `q` otherwise.

For odd `N`, a tie cannot occur. At maximum mean 255, `r=0`; no increment beyond 255 is possible for valid values. The existing RTL and Python reference implement this same predicate. Overflow remains an error/zero-vector path, not a rounded result.

## Independent bounded-divider mathematical check

`validate_bounded_divider.py` implements eight restoring quotient-bit decisions, testing the proposed arithmetic only. It does not model cycle-level RTL. Run:

```bash
python3 HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/validate_bounded_divider.py
```

Observed result: **689,775 checks, zero errors**: representative quotient/remainder boundaries and zero/max endpoints for every denominator 1…16,384; 24,576 explicit even-denominator halfway cases with even/odd quotient parity; and 100,000 deterministic random valid `(S,N)` pairs. Maximum-sum result was `(q,r)=(255,0)`. This is not exhaustive over every possible sum/count pair. The script is Python-integer-only and did not modify an existing reference implementation.

## Divider alternatives

All resource and timing descriptions in this table are **unmeasured estimates**. Cycle figures use one 64-channel sample, assume no output backpressure, and exclude the existing input/Conv4 delay. “Finalization” starts with the first channel arithmetic admission after final-event acceptance.

| Candidate | Exact arithmetic | Estimated per-channel work / sample cycles | Timing and resources (unmeasured) | Assessment |
|---|---|---:|---|---|
| A. Generic radix-2 iterative divider | Exact restoring/non-restoring division and remainder | A generic 22-bit quotient loop: 22 cycles/channel, about 1,408 cycles/sample | Small reusable subtract/compare datapath; one 22-bit carry path; tiny control/valid state; no DSP/BRAM expected | Safe baseline architecture, but ignores the proven 8-bit quotient bound and adds about 1,344 cycles over the current 64-cycle output loop. |
| B. Bounded 8-bit iterative quotient | Eight tests of `remainder >= N<<k`, conditional subtract, for `k=7…0`; remainder is exact | 8 cycles/channel, about 512 cycles/sample | One 22-bit subtract/compare datapath; low register cost; no DSP/BRAM expected; one wide carry chain per step | Exact and straightforward, but about 448 additional finalization cycles. |
| C. Two quotient bits per cycle | Same eight decisions, two sequential decisions in one cycle | 4 cycles/channel, about 256 cycles/sample | One shared remainder register but two cascaded 22-bit compare/subtract decisions in a cycle; may shorten latency versus B while increasing the combinational path; modest extra logic, no DSP/BRAM expected | Exact, moderate control; likely not sufficient timing isolation without a second pipeline cut. |
| D. Pipelined bounded divider with channel tags | Eight registered 22-bit compare/subtract stages, one quotient bit per stage, followed by a short nearest-even/saturation retirement stage | II=1 channel/cycle; 64 channel issues plus 9-cycle pipeline latency, approximately 73 cycles from DIVIDE entry to final output-valid (about +9 versus 64 current DIVIDE cycles) | Eight 22-bit arithmetic slices; estimated ~8× local compare/subtract logic plus roughly 8× (22 remainder + 8 partial quotient + 6 channel tag + valid) registers, roughly 325–335 additional pipeline FF before local optimization, depending on explicit tag/valid register placement; no BRAM required; DSP not expected | Recommended first architecture: exact, preserves one-channel-per-cycle feed and limits nominal added pool-finalization latency to ~9 cycles. The 22-bit stage path and routing must be synthesized to establish feasibility. |
| E. Reciprocal multiply plus exact correction | For example `R=ceil(2^22/N)`, estimate `q̂=floor(SR/2^22)`, then correct by comparing `q̂N` with `S` and derive exact remainder | Potentially a few pipelined cycles per channel after reciprocal capture; implementation-dependent | `R` can require 23 bits, product up to 45 bits, plus correction multiply/compare; likely substantial DSP/LUT and register demand; reciprocal generation/table or divider cost; no measured mapping | Mathematically promising but more complex; multiplication width and correction proof/implementation risk make it a poor first experiment. Do not use an approximate reciprocal without exact correction. |

For candidate D, the denominator/count register can remain stable from final event through divider drain and `HOLD`, since the pool will not accept a new sample before the pooled vector is consumed. Each token needs a six-bit channel tag and valid bit; the channel-selected sum is captured before the arithmetic stages. The quotient decisions can accumulate in an 8-bit field. The final stage compares `2r` with `N`, applies odd-quotient tie handling, clamps to a byte, and retires the tagged channel. A separate output-valid/complete condition must be generated only when tag 63 retires and all earlier channels have retired.

## Recommended Phase 3B.2 architecture

Create a separate `tiny_mean_pool_pipelined` experiment and leave `tiny_mean_pool` unchanged. Keep the current external ports and overflow/empty/backpressure contract. Suggested boundaries:

1. **Finalization/input stage:** latch the selected 22-bit channel sum and six-bit channel index; assert token valid. Keep the sample count stable in the existing count register or a dedicated denominator register.
2. **Quotient stages 7 through 0:** eight one-bit quotient-digit stages, each with one 22-bit shifted-denominator compare and conditional subtract, and registered remainder, partial quotient, channel tag, and valid. Shifts are wiring; all compare/subtract operands are explicitly 22 bits.
3. **Retirement/round stage:** use a 16-bit `2r` temporary; apply exact nearest-even predicate; preserve byte clamp; write output by registered channel tag. This isolates compare/increment/saturation from the 22-bit subtract stage.
4. **Drain/HOLD completion:** issue channels 0…63 at II=1 while in finalization; remain not-ready until token 63 retires; assert `out_valid` only once all bytes are present; hold output/error under backpressure.

Expected arithmetic token latency: 9 pipeline edges from channel-sum admission through rounded output write, subject to exact nonblocking edge convention. Expected arithmetic initiation interval: one channel per cycle within the sample. Expected sample finalization: 64 issues plus 9 pipeline edges, approximately 73 clocks from DIVIDE entry, versus 64 current DIVIDE clocks. These are design targets, not measured results. If the stage split cannot meet the initial 10 ns setup estimate, adjust only the isolated experiment after capturing evidence; no 200 MHz claim is made.

Reset must clear all pipeline valid bits and invalidate any in-flight tokens; tags/data may be left uncleared only if valid gating is proven. On reset during divide or drain, no token may later modify output or assert valid. Overflow samples bypass the pipeline and retain current drain-to-last, zero-vector/error behavior. `out_ready=0` must freeze final output and prohibit admission of another sample. A new sample’s first accumulation must not start until previous pooled output acceptance.

## Phase 3B.2/3B.3 verification plan

1. Unit-check bounded division against `divmod` for directed min/max sums, every denominator with selected q/r boundaries, all even-denominator ties with both quotient parities, and deterministic random valid pairs. Keep this Python check as a mathematical check, not RTL evidence.
2. Add a testbench around the isolated module and compare all 64 bytes against the unchanged golden pool and existing integer fixtures: single-event, ties, max byte, minimum byte, randomized, and existing directed/random/SHD references. Do not regenerate expected files.
3. Exercise exact maximum 16,384-event sample (maximum sum on all channels), the 16,385th-event overflow path, narrow-sum overflow where the parameter permits it, and verify no overflow event is accidentally accumulated.
4. Check token counts/tags: 64 issues and 64 retirements per valid sample; no drop, duplicate, reordering, or stale retirement. Independently count reset-aborted tokens.
5. Assert the 9-edge arithmetic latency and II=1 target from monitors; measure final Conv4 event acceptance to pooled-valid separately from serialized testbench input spacing.
6. Reset at each quotient stage, at rounding/retirement, during pipeline drain, while idle, and while output is held. Check reset prevents late write/valid and that subsequent samples start with fresh sums/count.
7. Hold `out_ready` low after output-valid and verify all 64 bytes/error remain stable, input-ready stays low, then consume once. Test consecutive samples after acceptance.
8. Integrate only after module-level verification passes. Run the original pool regressions and complete pipelined graph-to-pool suite using transaction scoreboards; compare every pooled byte against integer references and the Phase 3A captured outputs. Recheck no lost Conv4 pulse during pool busy.
9. After functional proof, request/perform a separate approved OOC synthesis of the isolated candidate, then an approved integrated checkpoint synthesis. Compare stage timing and resource changes to this preserved baseline. Do not infer timing improvement from architecture alone.

## Remaining uncertainty and recommendation

The detailed integrated report strongly isolates the pool sum-to-output arithmetic cone and shows a long carry-heavy unplaced path. It does not attribute each CARRY8 to `/`, `%`, rounding, or output selection. A report-only checkpoint query could group paths through the pool’s channel mux, divider/rem remainder cones, and output register with `report_timing -from/-through/-to`, `get_cells`/`get_nets` hierarchy inspection, and `report_high_fanout_nets`; use the preserved DCP in a separately approved reporting session only if source-level attribution is required. No Vivado session is needed for this architecture recommendation.

The initial design recommendation is candidate D: an eight-stage exact bounded restoring divider, one quotient bit per stage, plus a registered nearest-even retirement stage. It uses the proven quotient bound, retains II=1, and is estimated to add about nine pool-finalization cycles rather than hundreds. Resource and timing benefit remain unmeasured until Phase 3B.2 RTL and Phase 3B.3 synthesis approval.
