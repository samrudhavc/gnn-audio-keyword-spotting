# Shared INT8 convolution critical-path investigation

Date: 2026-12-28
Scope: read-only timing investigation and pipeline design proposal. No RTL,
parameters, simulations, synthesis runs, placement, or routing were changed or
performed for this investigation.

## Verified worktree and baseline

The optimization worktree is
`/home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-timing`, branch
`fedora_tiny_timing_dev`, at commit
`1a6ed2b39145cb7a26ec6261d585148b23fc0cb4`. Its worktree was clean when
inspected. The annotated tag `tiny-absolute-bram-integrated-verified-v1`
resolves to that commit; `tiny-absolute-rtl-verified-v1` resolves to the
preserved original baseline `46c462ed1dfd25086ad23c46fab61f271ab4cd83`.
The original `fedora_hw_dev` worktree was only inspected, not edited.

The recovered integrated reports are present under
`HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/`.
The non-versioned post-synthesis DCP is absent from the timing worktree, so no
checkpoint was opened and no synthesis was repeated. The absolute graph,
layer, and pool fixtures are present. `SW/.gcnn-audio-env` and `SW/datasets`
are absent; neither is needed for this RTL/report investigation. They remain
prerequisites for future Python/model evaluation. No large dependencies were
copied.

### Source and parameter hashes

The generalized engine and context memory match the functional verification
summary. Hashes observed in the timing worktree:

| Artifact | SHA-256 |
|---|---|
| `HW/src/mnist_pkg.sv` | `f451147135a144259013796e53790e5e4b10585dc6ba4efbc5586c15fcc6a903` |
| `HW/src/edges_gen_tiny.sv` | `d60f3f2fc8419f5cfc4567f998496931e2efdc31b15513a585ae4aae0dcb54eb` |
| `HW/src/feature_gen_tiny_absolute.sv` | `54284dfcc2b6a4a2594a8fec1004c2067c06953f5246ba7e0a328f284182b5f9` |
| `HW/src/generate_graph_tiny_absolute.sv` | `d0a27bcca087976e66bdc8a47b594f8f686f2e5ff041546e06dbc007a92bae59` |
| `HW/src/vector_multiplication_tiny.sv` | `6cc25b04dba3bf2567286bd806a5960dc3025e722860fdfc0a9402415294701f` |
| `HW/src/convolution_tiny_conv1.sv` | `414d431114ff9655b4151fb31162c1b44567cef2b72f3ba244ed8200c8159e27` |
| `HW/src/tiny_graph_conv1_absolute.sv` | `3666c533ce6c6d43444f492af098fd32d89e4e29a2dbe25fb068a55c88e08955` |
| `HW/src/tiny_graph_conv2_absolute.sv` | `a9cbc186dd8b13c56a7a976a5787e955624c3c808ee68bb010edaba6e33205a5` |
| `HW/src/tiny_graph_conv3_absolute.sv` | `633370960bd64a50328d8a8104e37e6af7bcb7e3ab031c7352badaa06751ab15` |
| `HW/src/tiny_graph_conv4_absolute.sv` | `b597d033d8fe4349b7bb5b7d92b39bdbfe530b2a044fd228575999c7b86c29d6` |
| `HW/src/tiny_mean_pool.sv` | `f3af633911597a015274ac82b23ea325ad591bbc8417cfcdbf827d88cddad37c` |
| Generalized INT8 engine | `a587d8d15a22a685842d6b523396153bf8536bee1084ea40484c4cb9b83b8c7a` |
| Parameterized BRAM context | `b7a271f82b0bfc1eea5d2c566f897332a9cbb65cb3f76bca37a0760eae13368c` |
| Integrated experimental top | `61ed8b3112df8a6df7b87b4aa6d6cbbfc77ff020cc5e9d576fd59f2921f11cae` |
| Conv1 weights | `97a4408eef2cd89f61a731dde14533833aca2c997016d8bf96357e3b7d1ffb69` |
| Conv2 weights | `792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183` |
| Conv3 weights | `85ab9b434580a09d1301d8b347891b4b790cdd5b5dcb4412e1b2918474e33506` |
| Conv4 weights | `a9e404d30b0b72fd996befbf4b9c129888ce9050938b8237a27a6a948c7c62e9` |
| Float checkpoint | `a394cf54c273a23cdef1c83861090849a99ccd79c549bcfa75aa8372d94ecb5a` |
| Calibrated checkpoint | `375ece2c766b10879c0bc98c548bbe36c7df57c3d1175cc948f2c6416ab3d2b4` |
| Quantized checkpoint | `944c4e7319411d8d687dd57ff41a99f33e90ecdac4ea39928f29a725e88e60e7` |
| Host classifier parameters | `7f0f83e4960af95e3d5c9db10b546a33c3d29d590985dcc0c6794ab856200993` |

Functional evidence and layer profiles are documented in
`../int8_bram_generalized/VERIFICATION_SUMMARY.md` and
`../int8_bram_generalized/SYNTHESIS_SUMMARY.md`. The live top uses:

| Layer | Features + positions → outputs | ZI / ZW / ZO | Input scale Q32 | Multiplier Q32 | Context |
|---|---:|---:|---:|---:|---:|
| Conv2 | 8 + 2 → 16 | 123 / 131 / 147 | 261778656 | 62865412 | 700 × 64 bits |
| Conv3 | 16 + 2 → 32 | 147 / 114 / 135 | 302987200 | 45890364 | 700 × 128 bits |
| Conv4 | 32 + 2 → 64 | 135 / 119 / 118 | 263328320 | 48936452 | 700 × 256 bits |

## Integrated timing evidence

The recovered reports are post-`synth_design`, pre-placement and pre-route.
They use Vivado 2025.2 build 6299465, `xczu7ev-ffvc1156-2-e`, a 10 ns clock,
and no top-level input/output delay constraints. The timing summary records
WNS -16.042 ns, TNS -28759.766 ns, and 2445 failing setup endpoints of 30807.
It records zero unconstrained internal endpoints, but 34 inputs and 3032
outputs without delays. This is not timing closure.

The worst path report identifies:

```
conv4_stage/slot_reg[4]/C
  -> conv4_stage/maxima_reg[24][0]/CE
```

Data path delay is 25.937 ns: 10.306 ns logic and 15.631 ns estimated route.
There are 128 reported logic levels, including 62 CARRY8 cells and one each
of DSP input, pre-adder, multiplier, M, ALU, and output arcs. The trace begins
at the slot register, passes generated LUT/CARRY logic, and reaches
`conv4_stage/p_0_in/B[6]` at 21.192 ns. It traverses DSP48E2 arcs, reaches DSP
output at 22.751 ns, then passes LUT/CARRY comparison and max-update logic to
the `CE` endpoint. This is one register-to-register cone spanning
slot-dependent message selection, arithmetic, requantization, and aggregation
control; the reported cone has no register boundary at the DSP input/output.

### RTL mapping: evidence versus inference

Confirmed by the timing report:

- The startpoint is the Conv4 edge-slot register and the endpoint is a max
  register clock enable.
- Long generated CARRY8/LUT runs precede the DSP arcs; more CARRY8/LUT logic
  follows the DSP output.
- Estimated route delay (15.631 ns) is greater than logic delay (10.306 ns).
  The path is not only a logic-depth issue; later placement and routing will
  matter.
- `message_result > maxima[channel_index]` is the RTL condition for the
  conditional max-register update represented at the endpoint.

Correlated to RTL but not uniquely proven by the reports:

- `slot` selects `edges_reg[slot]`, offsets, and context addresses; edge
  connectivity and context validity determine whether a neighbor is active.
- For neighbors, `quant_position()` computes positional bytes from 64-bit
  numerator/divisor expressions with `/` and `%`, nearest-even rounding, and
  saturation. Layer divisor terms are constant; numerators depend on `dt` or
  the channel offset.
- The combinational loop accumulates `INPUT_FEATURES + 2` centered feature ×
  centered weight terms before the signed Q32 product.
- DSP arcs are consistent with the Q32 requantization product.
- The repeated pre-DSP CARRY/LUT structure may include positional division,
  dot-product accumulation, selection, and context-validity logic. Generated
  names (`p_0_in_i_*`, including names beneath flattened `context_mem`) do
  not identify an RTL operator. The 62 CARRY8 cells cannot be attributed
  wholly to any one operator from these reports. A later DCP netlist-cone
  query is needed to split the contributions.

The trace does not name a divider or multiplier RTL operator before the DSP.
The context-memory hierarchy on generated logic also does not prove that the
payload BRAM itself is the bottleneck.

First-path summaries from the same integrated report set:

| Hierarchy | Start → endpoint | Data delay (logic + route) | Levels |
|---|---|---:|---:|
| Conv1 | `conv1/slot_reg[4]` → `macs[0].mac/output_matrix_reg[0]/D` | 15.059 ns (6.403 + 8.656) | 68 |
| Conv2 | `edges_reg_reg[3][dt][0]` → `maxima_reg[10][0]/CE` | 18.300 ns (7.653 + 10.647) | 87 |
| Conv3 | `slot_reg[4]` → `maxima_reg[10][0]/CE` | 22.028 ns (9.039 + 12.989) | 107 |
| Conv4 | `slot_reg[4]` → `maxima_reg[24][0]/CE` | 25.937 ns (10.306 + 15.631) | 128 |
| Mean pool | `sums_reg[51][21]` → `out_features_reg[0][0]/D` | 18.909 ns (6.677 + 12.232) | 98 |
| Absolute feature | `num_edges_reg[2]` → `quotient5/DSP_A_B_DATA_INST/A[0]` | 17.812 ns (3.147 + 14.665) | 77 |
| Edge generator | `counter_reg[3]` → edge `dt` register | 2.733 ns (1.013 + 1.720) | 10 |
| Top control | `outstanding_reg` → edge `dt` register CE | 1.559 ns (0.379 + 1.180) | 5 |

Conv2/3/4 paths all terminate at max-register enables and contain DSP arcs
plus long carry/LUT logic. Delay and depth grow with layer dimensions. The
absolute feature and pooling paths remain independent arithmetic concerns.
The edge generator and top control paths are not current worst paths.

## Arithmetic widths and signedness audit

| Quantity | RTL declaration/use | Finding |
|---|---|---|
| Raw feature and weight | `logic [7:0]` | Unsigned bytes; context bytes are low-byte-first. |
| Centered feature/weight | `int'(raw_*) - *_ZERO` | Signed 32-bit `int` operands; mathematical range -255…255 needs 9 signed bits. Current source expression is wider than that range. |
| Individual product | product of centered `int` expressions | Mathematical range -65025…65025 needs 17 signed bits. Exact expression sizing and Vivado narrowing need elaborated-netlist confirmation. |
| Accumulator/bias | signed 40-bit accumulator seeded by sign-extended signed 32-bit bias | 10/18/34 terms for Conv2/3/4. Bound on byte-centered terms is 65025×34 = 2,210,850; plus any signed 32-bit bias remains within signed 33 bits. Forty bits are conservative for those input/bias bounds. |
| Requant multiplier | signed `longint` parameter (64 bits); configured values 62,865,412 / 45,890,364 / 48,936,452 | Positive values fit in 26 unsigned or 27 signed bits; parameter declaration is wider. |
| Requant product | signed 72-bit `product` | Assigned from `accumulator * $signed(MULTIPLIER_Q32)`. Confirm exact SV sizing/truncation and elaborated mapping before changing widths. |
| Quotient/shifted output | signed 72-bit | Arithmetic shift by 32, nearest-even increment, then output-ZP addition. |
| Remainder | 32-bit `product[31:0]` | Compared with `0x80000000` for nearest-even rounding. |
| Position quantization | 64-bit divisor, dividend, q, r; 32-bit integer arguments | `/`, `%`, `r*2`, ties-to-even and 8-bit clamp. Configured normalized input ranges fit 64-bit arithmetic; reduction/replacement needs exact proof. |
| Saturation/max | signed 72-bit shifted result, unsigned 8-bit result/max | Clamp to 0…255 precedes unsigned max comparison. |
| Slot/address/channel | 5-bit slot; 32-bit signed integer offset/address/channel; 10-bit context address | Signed intermediates simplify bounds checks but are wider than the address domain. Any narrowing needs slot, edge, channel, and weight-index bounds proof. |

This is a source-width inventory, not a claim every operation maps at its
declared width. Before narrowing, establish SystemVerilog expression sizing,
signed casts, truncation/overflow behavior, all configured range bounds, and
bit-exact results for signed accumulators, halfway ties, and saturation.
Regrouped sums are equivalent only if their widths preserve the same result;
the range bound above gives headroom but does not settle language sizing.

## FSM and context-memory schedule

The engine states are `IDLE`, `SELECT_EDGE`, `CALCULATE`, and `FINISH`.

| State | Work and transitions |
|---|---|
| `IDLE` | `ready` is true only here with reset low. A valid input captures event, edges, and current features; initializes maxima to output ZP; clears slot/channel indices; enters `SELECT_EDGE`. |
| `SELECT_EDGE` | Computes offset/address from slot; checks connection and context validity. A valid neighbor asserts context read enable in this state. At the state-advancing clock, context RAM registers the selected word while FSM enters `CALCULATE`; data is available during the following calculate cycle. Invalid neighbors advance slot. The self slot bypasses memory. |
| `CALCULATE` | Selects one output channel and computes the combinational centered dot product, Q32 multiply, rounding, output-ZP, saturation, and max update. Channels are processed in order, one calculation cycle each. After the last channel, advances slot or enters `FINISH`. |
| `FINISH` | Registers output event/edges/features. Non-last event writes the current feature word; last event clears validity and is not written as ordinary history. Returns to `IDLE`. |

Payload BRAM is not reset. Reset/last-sample handling clears validity so stale
payload cannot be accepted. Per-channel maxima create a loop-carried
cross-edge dependency: a subsequent edge must observe all earlier updates.
The message word and positions stay associated while the output-channel index
walks its layer width. The current arithmetic has no internal valid/tag pipe.
Do not move the registered BRAM read or advance edge/sample before all
associated channel work and max writes retire.

## Alternative pipeline architectures

### A. Minimal cuts in the serialized FSM

Keep one event in flight and preserve slot/channel order. Add registers around
message preparation, grouped accumulation, requantization, and aggregation.
One simple variant captures selected message data, registers several partial
sums, combines them, then registers a result before max update.

- Add prepare/partial/combine/requant/update states or valid bits.
- Keep the read in `SELECT_EDGE`; capture the complete context word before
  the slot advances.
- Multiple cycles per output channel are simplest to verify but increase
  cycles per active edge/event.
- Parallel groups shorten a sum chain at the cost of more concurrent logic.
- Drain every channel/update before selecting a new edge, preserving max
  dependency order.
- Lowest verification complexity; transaction order can remain stable while
  latency changes.

### B. Registered arithmetic stages

Separate feature/weight selection and centering; products/grouped partial
sums; final accumulation; Q32 multiply/round/saturation; max aggregation.
Carry valid, event/sample identity, slot, output channel, self/neighbor tag,
last marker, and context tag through all boundaries.

- Issue channel tokens only after synchronous BRAM result is captured.
- A serialized implementation increases channel II; a pipelined implementation
  can accept one channel token per cycle after fill, subject to resource use.
- Stage and partial-sum registers grow with layer dimensions. Fully parallel
  products could increase LUT/DSP area substantially.
- Preserve arithmetic widths and addition semantics; reset flushes all valid
  tokens, and last-sample clear waits for prior max/context work to retire.
- Requires per-stage tags/valid checks and full Conv2/3/4 equivalence tests.

### C. Pipelined output-channel engine with II below latency

Issue tagged output-channel tokens for one held edge through partial-sum,
accumulation, requantization, and max-retirement stages. `II=1` channel issue
is a design target, not an achieved result.

- Separate message acquisition from channel issue, and count issued/retired
  tokens. Drain before reading the next edge whose max updates are dependent.
- Keep one synchronous context read per active neighbor; capture its full word
  before issuing channel tokens. Self-loop bypass remains unchanged.
- Total arithmetic latency may exceed one cycle while channel-token II is one.
  Edge/event intervals still include BRAM and drain overhead and must be
  measured.
- More token/tag registers; sharing DSPs may raise II, while parallelism may
  raise resources.
- Max retirement stays ordered across edges. Reset flushes all token valids;
  no token may update maxima after sample clear or reset.
- Highest verification complexity: token accounting, ordered retirement,
  ready/valid, reset aborts, and context validity all require checks.

## Numerical preservation requirements

Preserve all trained weights, zero points, input scales, Q32 multipliers,
feature byte ordering, exact position encoding, signed centering, bias sign
extension, accumulator result, arithmetic `>>> 32`, low-32-bit remainder,
nearest-even tie behavior, output-ZP addition, 0…255 saturation, max
aggregation, self-loop behavior, and sample validity clearing.

Adding registers around unchanged values is bit-exact. Splitting a sum requires
an exact width/overflow equivalence proof. Replacing division with a reciprocal,
narrowing integers, changing signed sizing, moving rounding/saturation, or
altering negative shift/remainder behavior needs a mathematical proof and
exhaustive boundary plus randomized comparisons. No sample-specific correction.

## Performance measurement methodology

Measure cycle edges with explicit boundaries:

1. Stage latency: accepted valid/ready at a named stage input to its output
   valid pulse.
2. Arithmetic latency: arithmetic-token issue to retirement, excluding BRAM
   request and module overhead.
3. Arithmetic II: cycles between adjacent accepted channel tokens under
   continuous availability, separate from total latency.
4. Event acceptance interval: top-level accept-to-accept cycles with valid
   continuously offered whenever ready allows.
5. Event completion interval: output-valid pulse spacing.
6. Sample latency: first accepted sample event to accepted pooled output,
   reporting backpressure separately.
7. Final-event-to-pool latency: last-event acceptance to pooled-valid and
   pooled transfer, separated into compute and output stall.
8. Sustainable throughput: completed events/cycle after warm-up with
   continuously available input and no downstream stall. Never infer it from
   fixed driver spacing.

Compare with the verified BRAM baseline using identical fixtures, clock,
weights, and acceptance protocol. Report latency and steady-state intervals;
a deeper pipe may lower combinational delay but increase cycle count. Current
10 ns reports omit I/O delays and remain synthesis estimates.

## Recommended first experiment (not implemented)

Create `convolution_tiny_int8_bram_pipe_exp.sv` under
`HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/`, with
an isolated testbench and no edits to the verified engine.

Proposed cuts:

1. **Message capture:** preserve the `SELECT_EDGE` BRAM read and self-loop
   bypass. Capture returned context word, `dt`, channel offset, slot, last
   marker, and validity. Do not let a changing BRAM data bus feed arithmetic.
2. **Position preparation:** compute the same two quantized position bytes
   once per selected edge and register them with a stable feature token. Keep
   current arithmetic/rounding for this first experiment. If this stage alone
   exceeds the target period, stop and separately design an exact staged
   divider before implementing the remaining cuts.
3. **Partial accumulation:** compute four independent fixed feature groups
   for each output-channel token, put the bias in group zero, and register
   signed partial sums plus channel/slot/sample tags. Cover exactly 10, 18, or
   34 terms for Conv2/3/4 with unchanged centering and packing.
4. **Combine/requantize:** register the signed 40-bit combined accumulator;
   then separately compute the same signed Q32 product, shift, ties-to-even
   correction, output-ZP, and saturation into an 8-bit token result.
5. **Ordered max update:** compare/update the tagged channel in a distinct
   retirement stage. Do not issue the next edge's tokens until all current
   edge tokens retire, preserving cross-edge max ordering.

This first isolated variant knowingly trades cycles per output channel for a
clear, low-risk experiment; it makes no event-throughput promise. Before coding,
use a DCP/netlist cone query to distinguish positional division and sum-tree
contributions if the checkpoint is available. If not, keep that attribution
uncertain. Do not change existing resource safeguards.

Required tests before any subsequent synthesis:

- Directed signed-centering and positive/negative accumulation.
- Positive and negative Q32 ties-to-even (even and odd lower integer), just
  below/above ties, output-ZP boundaries, both saturation limits, max updates,
  and stale-context invalidation.
- Conv2/3/4 equivalence to golden and independent integer references for
  directed, 20 randomized, and three SHD fixtures; every byte and metadata.
- Cycle-level ready/busy checks; held valid through next ready; idle/active
  reset and reset with tokens in every stage; accepted/completed/aborted
  accounting; sample-boundary clear.
- Latency, II, acceptance and completion interval under continuously offered
  valid input and no output stall; separate output-backpressure tests.
- Only after functional pass, sequential OOC synthesis for Conv2/3/4 with
  exact profiles/weights, one Vivado process, existing time/memory limits,
  per-stage utilization and path reports. No timing-closure claim.

## Remaining uncertainties

- Available timing reports expose mapped cells/nets but cannot unambiguously
  divide the pre-DSP cone among position division, accumulation, selection,
  and context-validity logic. A netlist cone query is needed.
- Top-level input/output delays are absent.
- Route delay is estimated pre-route, not physical.
- The ignored synthesis DCP is absent from the timing worktree; it remains in
  the original workspace per the preserved Phase 2P record but was not read or
  copied here.
- Python environment/raw datasets are absent from this worktree, though not
  needed for this investigation.
- No pipeline experiment has been implemented or measured. Added registers,
  cycles/event, II, routed timing, area growth, and DSP mapping remain unknown.
