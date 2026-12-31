# Tiny absolute OOC synthesis workspace

This workspace is independent of the verified simulation projects. Its Tcl
flow uses repository-relative RTL paths and explicitly allowlists
`edges_gen_tiny`, `feature_gen_tiny_absolute`, and
`generate_graph_tiny_absolute`, plus the standalone
`vector_multiplication_tiny` datapath and standalone verified Tiny
`convolution_tiny_conv1`. The shared `convolution_tiny_int8` top is present
with a reviewed Conv2-only profile. Generalized Conv2–Conv4 and the complete
BRAM-backed integration have separate experiment-local synthesis runners and
result records; they are not part of the base runner allowlist.
Generated Vivado files, reports, and resource logs default to
`/tmp/tiny_absolute_ooc_runs/` and are not source artifacts.

Run one module at a time:

```bash
HW/synthesis/tiny_absolute_ooc/run_ooc.sh edges_gen_tiny
HW/synthesis/tiny_absolute_ooc/run_ooc.sh feature_gen_tiny_absolute
HW/synthesis/tiny_absolute_ooc/run_ooc.sh generate_graph_tiny_absolute
HW/synthesis/tiny_absolute_ooc/run_ooc.sh vector_multiplication_tiny
HW/synthesis/tiny_absolute_ooc/run_ooc.sh convolution_tiny_conv1
HW/synthesis/tiny_absolute_ooc/run_ooc.sh convolution_tiny_int8 \
  /tmp/tiny_absolute_ooc_runs/convolution_tiny_int8_conv2 \
  HW/synthesis/tiny_absolute_ooc/clock_10ns.xdc conv2
```

The flow targets `xczu7ev-ffvc1156-2-e`, caps Vivado to one thread, applies an
initial 10 ns clock, and stops after 300 seconds. The shell wrapper uses a
6 GiB virtual-address ceiling and `/usr/bin/time -v` to record peak process
memory and elapsed time. Vivado logs contain its synthesis phase memory
telemetry. Reports include utilization, timing summary, RAM utilization when
available, and DRC. Timing is a synthesis estimate only; the 200 MHz
(5 ns) paper target remains a later optimization objective, not a closure
claim.

## Initial RTL audit

`edges_gen_tiny` depends only on `mnist_pkg.sv` (which defines `graph_pkg`) and
its own RTL. It scans the 21 candidate slots serially. `context_time` is a
700-entry × 20-bit array with a synchronous read in `READ_CONTEXT` and one
indexed write in `UPDATE_CONTEXT`; it is not reset, so the `ram_style="block"`
attribute is not defeated by clearing timestamp data. `context_valid` is a
700-bit vector with indexed writes/reads and a whole-vector sample-boundary
clear; this is likely register/logic state rather than a RAM. The synthesis
report will establish the mapping.

The slot offset multiply is by constant 10 and can reduce to shift/add logic.
The timestamp comparison/subtraction is 20-bit. There is no division or wide
variable multiplication in this module. `edges_reg` stores 21 × 17 bits and
is cleared for each accepted event. The `translate_off` simulation safety
check is excluded from synthesis. The RTL uses explicit bounded indices and
has no inferred latch in its clocked state machine by inspection; synthesis
warnings/reports remain authoritative.

Earlier integrated graph+Conv1 synthesis reports are retained under
`HW/verification/tiny_conv1_work/synthesis_reports/` as historical evidence,
not results for the absolute pipeline. They show zero BRAM, 704 distributed
RAM LUTs, 34 DSPs, and negative timing slack. The later low-memory attempt
failed with `std::bad_alloc`, while a separate multi-thread run was OOM-killed.
Those results motivate module-by-module synthesis but do not predict this
edge-only result.

## First OOC synthesis: `edges_gen_tiny`

Run on 2026-12-27 with Vivado 2025.2 (build 6299465), one synthesis thread,
part `xczu7ev-ffvc1156-2-e`, and the 10 ns clock constraint. The wrapper's
6 GiB virtual-memory ceiling and 300 s timeout were not reached. Synthesis
completed with zero errors and zero critical warnings. Vivado's synthesis
phase took 67 s; the full Tcl/report command took 1:47 wall time. `/usr/bin/time`
recorded a 3,617,584 KiB peak resident set, zero swap operations, and exit
status 0. Vivado reported 3,364 MiB peak PSS for `synth_design` and 4,443 MiB
peak process memory while producing reports.

| Resource / estimate | Result |
|---|---:|
| Total LUTs | 1,602 |
| Logic LUTs | 1,338 |
| LUTs used as distributed RAM | 264 |
| Flip-flops | 1,513 |
| RAMB36 / RAMB18 / URAM | 0 / 0 / 0 |
| DSP blocks | 0 |
| 10 ns clock WNS / TNS | +7.500 ns / 0.000 ns |
| Worst reported data path | 2.481 ns, 9 logic levels |

The 700×20 timestamp context is the 264-LUTM distributed RAM (`RAM64M8 × 33`).
Vivado reports the RTL's `ram_style="block"` request as infeasible and maps
the array to LUTRAM. The `context_valid` vector remains register/logic state.
No latches were reported. The log warns that package parameters are treated
as localparams, removes an unused `event_reg.valid` sequential element, and
repeats the infeasible block-RAM attribute warning. It also contains a
floorplanning advisory and an OOC `HD.CLK_SRC` timing warning; the latter says
clock delay/skew is not estimated. DRC completed with zero checks reported
and warns that OOC connectivity checks are incomplete.

This is a synthesis-only timing estimate for one module with an idealized
10 ns clock. It is not placed or routed timing and is not a timing-closure
claim. The historical 200 MHz target remains a later optimization goal. The
run also confirms the main resource concern identified by the RTL audit:
timestamp context storage consumes distributed RAM instead of block RAM.
No RTL changes were made. Review a memory-inference redesign separately
before applying any change to the golden functional baseline.

## Experimental complete BRAM-backed integration

The isolated experimental top under
`experiments/tiny_absolute_bram_integrated/` replaces Conv2–Conv4 with the
functionally verified generalized BRAM-backed engine. Phase 2M's directed
and reset/flow results are retained in `INTEGRATION_SUMMARY.md`. Phase 2N's
complete directed, randomized, and three-SHD functional results, actual
pooled captures, host C classifier comparisons, source/parameter hashes, and
limitations are in `FULL_REGRESSION_SUMMARY.md`.

The complete top also has measured OOC synthesis utilization and recovered
post-synthesis timing/DRC reports. See `INTEGRATED_SYNTHESIS_SUMMARY.md` for
the initial timed-out report attempt and
`INTEGRATED_TIMING_RECOVERY_SUMMARY.md` for the saved DCP, complete timing,
hierarchical utilization, memory inference, DRC, and methodology results.
At a 10 ns clock the recovered synthesized design has -16.042 ns WNS and
-28,759.766 ns TNS; this is not timing closure. These reports are for an
unplaced OOC synthesized design and do not represent routed board timing.

## `feature_gen_tiny_absolute` RTL audit

This standalone module depends on `mnist_pkg.sv` for graph types and
parameters; it does not instantiate the edge generator. It captures one event
and its 21 edge slots, then serially scans them. `sum_t` is 25 bits for up to
21 reconstructed 20-bit timestamps; `sum_f` is 14 bits for up to 21 channel
values in the 0–699 range; `num_edges` and the slot counter are both 5 bits.
There are no context memories in this module; event and edge metadata are
register-held.

The `CALCULATE_MEAN` state divides each sum by the variable five-bit
`num_edges` (guarded against zero) after adding half the count. This implements
positive integer nearest rounding with exact halves upward, matching the
historical C++ `std::round` behavior. The `QUANTIZE` state calls
`quantize_absolute` with constant denominators 1,000,000 and 700. The function
forms a 64-bit `value * 65535`, computes quotient and remainder, applies
nearest-even rounding, and clamps to 16 bits. Although the denominators are
constant at each call site, the function formal is variable-width; synthesis
will show whether Vivado specializes both divide/remainder pairs to constants.

Likely area and timing pressure is the two variable mean dividers and the
constant-denominator quotient/remainder arithmetic. Each is in a separate FSM
state, so they are not chained into one cycle, but each state can still contain
a long combinational arithmetic path. The Q16 multiplication is a constant
multiply with a 64-bit destination and may be wider than the mathematical
range requires. Synthesis reports will establish mapped LUT/DSP use and the
critical path. No functional arithmetic or widths were changed for this audit.

## Standalone feature generator result

Run on 2026-12-27 with the same Vivado build, part, one-thread setting, and
10 ns XDC. Synthesis took 82 s; the complete command took 2:01.94. Peak RSS
was 3,814,360 KiB, with zero swap operations. Synthesis completed with zero
errors and zero critical warnings. There were 26 overall Vivado warnings,
mostly package-parameter notices and removal of the unused `event_reg.valid`
element. The report phase also warns that OOC clock delay/skew and some
connectivity checks are incomplete.

| Resource / estimate | Result |
|---|---:|
| Total / logic LUTs | 1,568 / 1,568 |
| LUTRAM | 0 |
| Flip-flops | 861 |
| RAMB36 / RAMB18 / URAM | 0 / 0 / 0 |
| DSP48E2 blocks | 2 |
| 10 ns clock WNS / TNS | -8.131 ns / -53.357 ns |
| Failing setup endpoints | 13 of 1,365 |
| Worst reported path | 17.812 ns, 77 logic levels |

The two DSPs implement the timestamp and channel multiplications by 65,535.
No RAM was inferred. The source has two variable-divisor mean calculations
and constant-denominator quotient/remainder arithmetic in the quantizers;
Vivado mapped divider logic into LUT/carry logic rather than divider
primitives. The critical path starts at `num_edges_reg[2]` and ends at the
timestamp quantizer DSP input, with 45 LUT5s, 27 LUT6s, and four CARRY8s in
the listed path; the full design uses 149 CARRY8 cells. This points to
variable mean division/rounding feeding Q16
quantization as the main timing issue. The path/slack are synthesis estimates
before placement and routing. No combinational latch loops were reported.

Potential later work is to derive bounded exact arithmetic for legal neighbour
counts 1–21, inspect constant-denominator quantization, and narrow intermediate
widths only after proving all rounded results unchanged. Each change needs
independent exhaustive arithmetic checks and existing RTL regressions before
another synthesis comparison. The edge-generator BRAM mapping and integrated
graph/convolution synthesis remain out of scope.

## Integrated graph generator architecture audit

The exact source dependencies are `mnist_pkg.sv`, `edges_gen_tiny.sv`,
`feature_gen_tiny_absolute.sv`, and `generate_graph_tiny_absolute.sv`, in that
compile order. The wrapper gates the accepted event's `valid` with `ready`;
`ready` is low during reset, while a transaction is outstanding, or while
either stage reports busy. It tracks one outstanding input through the
feature-stage output pulse. There is no downstream backpressure port; the
single-outstanding rule holds wrapper `ready` low through output presentation.

The edge stage registers its event and edge vector and emits `edge_event` and
`generated_edges` together. The feature stage accepts that pulse while idle
and captures both values before scanning the edge slots. This is a registered
stage boundary: edge-array arithmetic is not combinationally chained into the
feature accumulator in the candidate-scan cycle. The wrapper's
`transaction_active` state and busy/ready gating form the main combinational
control boundary. Reset synchronously clears wrapper transaction state and
both modules. The edge stage clears context-valid bits when an event marked
`is_last` is emitted, so the following sample starts with empty temporal
context. The feature stage has no cross-event context.

The integrated timing report will show whether the standalone feature
division path remains critical after flattening and whether ready/busy and
interface logic change its endpoint or delay. No functional RTL was changed.

## Integrated graph generator result

`generate_graph_tiny_absolute` synthesized on 2026-12-27 with the same tool,
part, one-thread setting, and 10 ns XDC. Synthesis took 93 s; total command
wall time was 2:13.35. Peak RSS was 3,698,408 KiB and the process performed no
swap operations. Synthesis completed with zero errors and zero critical
warnings; Vivado reported four synthesis warnings. As in the standalone runs,
the log includes package-parameter notices, unused input-valid register
removal, and infeasible `ram_style="block"` warnings. The report phase warns
that OOC clock delay/skew and some connectivity checks are incomplete.

| Resource / estimate | Integrated result |
|---|---:|
| Total LUTs | 2,992 |
| Logic LUTs | 2,728 |
| Distributed RAM LUTs | 264 |
| Flip-flops | 2,381 |
| RAMB36 / RAMB18 / URAM | 0 / 0 / 0 |
| DSP48E2 blocks | 2 |
| 10 ns clock WNS / TNS | -8.131 ns / -53.357 ns |
| Failing setup endpoints | 13 of 1,365 |
| Worst reported path | 17.812 ns, 77 logic levels |

The standalone resource sum was 3,170 LUTs, 2,374 FFs, and two DSPs. The
integrated result is 178 LUTs lower and seven FFs higher. Hierarchical
utilization attributes 1,424 LUTs / 1,519 FFs to `u_edges_gen`, 1,568 LUTs /
861 FFs to `u_feature_gen`, plus one top-level FF. Flattening and top-level
optimization remove/restructure edge-stage interface and control logic; the
wrapper adds transaction tracking. This explains why standalone totals are
not additive. The two DSPs remain in the feature stage, and the 700×20 edge
timestamp memory remains 264 LUTRAMs (`RAM64M8 × 33`) with no BRAM.

The same critical path remains after integration: it starts at
`u_feature_gen/num_edges_reg[2]` and ends at
`u_feature_gen/quotient5/DSP_A_B_DATA_INST/A[0]`. Its 17.812 ns delay and 77
logic levels contain the same 45 LUT5s, 27 LUT6s, and four CARRY8s as the
standalone feature result. Thus the variable mean division/rounding feeding
the timestamp Q16 multiplier remains the timing bottleneck; the integrated
handshake and registered edge-to-feature boundary did not become critical.
These are OOC synthesis estimates before placement and routing, not a timing
closure result.

Potential optimization work remains limited to arithmetic restructuring in
the feature stage and a separately reviewed edge memory-inference redesign.
Neither was performed here. Convolution modules were not synthesized.

Generated logs and reports are under the two timestamped subdirectories of
`/tmp/tiny_absolute_ooc_runs/`. Essential reports and compact synthesis logs
are preserved under the matching `results/` module directories. Convolution
layers remain outside the allowlist. Completed results are summarized in
`results/MODULE_SUMMARY.md`.

## `vector_multiplication_tiny` arithmetic audit

The standalone module's exact RTL dependency is `vector_multiplication_tiny.sv`;
it does not depend on `graph_pkg`. Its actual Conv1 instance has no parameter
overrides, so the audited defaults are the synthesis configuration:
`INPUT_DIM=4`, `PRECISION_IN=16`, `PRECISION_WEIGHT=16`, `PRECISION_OUT=8`,
`MULTIPLIER=229`, and `ZERO_POINT=123`.

The feature and weight ports are signed `[16:0]` values. Conv1 supplies
nonnegative 16-bit feature values with an added sign bit. It decodes each
unsigned 16-bit stored weight and subtracts the Conv1 weight zero point 27166
in the surrounding convolution module, producing a signed 17-bit centered
weight. Conv1's input zero point is zero, so there is no input subtraction.
Bias is separately decoded from the memory word and passed as signed 32-bit.

Inside each MAC, the signed four feature×weight operations are mathematically
17×17→34-bit products. A signed 64-bit accumulator starts with sign-extended
bias and adds all four products in one combinational loop. The accumulator is
multiplied by signed Q32 multiplier 229 into a declared signed 96-bit
`product`; the signed quotient is an arithmetic right shift by 32. The low 32
bits are treated as the unsigned fractional remainder. Rounding is
nearest-even: increment when the fraction exceeds one half, or at exactly one
half when the quotient is odd. The signed output zero point 123 is then added,
and the result is clamped to 0–255. The MAC itself does not perform max
aggregation or activation. Conv1 initializes each channel maximum to 123 and
max-aggregates all message results, which supplies the quantized ReLU floor.

Conv1 instantiates eight MACs, one per output channel. Each MAC has four
parallel multiplier expressions in its combinational accumulator loop: eight
MACs therefore represent 32 message products per issued message. The MAC has
one output register stage (`output_matrix` and `out_valid`); its accumulator,
Q32 scaling, rounding, zero-point add, and saturation form a single
combinational path before that register. It can accept a new `in_valid` each
cycle. Conv1 separately constructs features, centered weights, and biases,
then schedules one message over ISSUE/COLLECT cycles and performs aggregation.
Its relative positional feature divider and context memories are not part of
this standalone MAC synthesis.

The 17×17 products fit the signed multiplier inputs of a DSP48E2; the four
products and 64-bit bias accumulation may map partly into DSP/cascade or
LUT/CARRY logic. The 64×32-declared Q32 multiply by a constant 229 may be
implemented as shift/add logic or DSP resources depending on Vivado's
optimization. The declared 96-bit product and quotient, low-32-bit remainder,
rounding comparator, and 0–255 saturation can also create LUT/carry cost. The
standalone OOC reports will identify actual mapping. No RTL was changed.

## Standalone MAC result

The parameter-matched run completed on 2026-12-27 with Vivado 2025.2, part
`xczu7ev-ffvc1156-2-e`, one thread, and the 10 ns clock. Synthesis took 50 s;
the full command took 1:28.87. Peak RSS was 3,726,916 KiB, with zero swap
operations. `synth_design` reported zero errors, zero warnings, and zero
critical warnings. The report phase emitted the OOC clock-source timing
warning and incomplete-connectivity DRC warning.

| Resource / timing item | Result |
|---|---:|
| LUTs / logic LUTs | 407 / 407 |
| Distributed RAM LUTs | 0 |
| FFs | 9 |
| BRAM / URAM | 0 / 0 |
| DSP48E2 | 4 |
| Reported WNS / TNS | `inf` / 0 ns |
| Critical setup endpoints | none constrained |
| Largest reported input-to-register path | 6.491 ns, 32 logic levels |

Vivado mapped the four signed 17×17 feature/weight products to four DSP48E2
blocks. Its final DSP report shows 30×18 input wiring for each primitive,
with the 34-bit product result retained. The constant Q32 multiply by 229
used no additional DSP; the 64-bit accumulation, constant scaling, rounding,
zero-point add, and saturation use LUT/CARRY logic (42 CARRY8 cells total).
No RAM or latch loops were inferred.

The timing summary's `WNS=inf` is not evidence of timing closure. This top has
no constrained register-to-register setup path. The worst listed combinational
path is from input `weight_matrix[3][1]` to `output_matrix_reg[1]/D`, at
6.491 ns and 32 logic levels, but is unconstrained because the OOC XDC has no
input delay. Clock-to-output is also reported separately. A meaningful
interface timing assessment needs appropriate input/output delay constraints
or the MAC embedded in a constrained parent; neither was added for this
standalone resource experiment.

### Preliminary Conv1 arithmetic estimate

`convolution_tiny_conv1` instantiates eight identical MACs (one per output
channel). Directly multiplying standalone MAC resources by eight gives an
arithmetic-core estimate of about **3,256 LUTs, 72 FFs, and 32 DSP48E2s**.
This is an estimate only, not measured Conv1 utilization. It excludes Conv1
context memories, weight storage, message construction, aggregation, control,
and any cross-instance optimization or interface overhead.

The 3,256-LUT estimate uses the original clock-only standalone result (407
LUTs per MAC). Multiplying the constrained characterization's 411 LUTs by
eight gives a separate timing-aware estimate of **3,288 LUTs, 72 FFs, and 32
DSP48E2s**. Neither is measured Conv1 utilization.

Potential optimization review areas are the 64/96-bit datapath widths and
LUT/CARRY implementation of constant scaling and saturation, but no changes
were made. Any narrowing or retiming must preserve signed rounding and
saturation behavior and pass the existing numerical regressions before a new
synthesis comparison.

The separate constrained characterization uses the same MAC top and no
registered wrapper. `clock_10ns_mac_io_delays.xdc` adds explicit 2 ns maximum
and 0 ns minimum input delays, plus 1 ns maximum and 0 ns minimum output
delays. These model assumed external interface budgets; they are not board
measurements. The original run remains the clock-only command with
`clock_10ns.xdc` selected by default. The constrained experiment writes to a
new result directory so none of the original reports or metadata are
overwritten.

The constrained run completed with 411 LUTs, 411 logic LUTs, 9 FFs, and four
DSP48E2s; LUTRAM, BRAM, and URAM remain zero. Compared with the original
clock-only run, only LUTs changed (+4); FF and DSP counts are unchanged. It
reported **WNS +1.552 ns, TNS 0 ns, zero failing endpoints, and zero
unconstrained endpoints** under those interface assumptions. The critical
path is `weight_matrix[3][1]` to `output_matrix_reg[0]/D`, 6.459 ns and 32
logic levels. Synthesis took 52 s (1:30.71 total wall time), with 3,744,924
KiB peak RSS and no swap operations. Synthesis had zero errors, warnings, or
critical warnings; report generation has standard OOC clock-source and
connectivity DRC warnings.

The first attempt at the constrained experiment was interrupted because
Vivado XDC does not support `remove_from_collection`; its partial log is
preserved under `results/vector_multiplication_tiny/timing_characterization/failed_xdc_attempt/`.
The corrected XDC uses explicit port patterns. The successful reports,
constraints, and metadata are kept separately under
`results/vector_multiplication_tiny/timing_characterization/constrained_io/`.

## `convolution_tiny_conv1` RTL and parameter audit

The standalone Conv1 synthesis uses `mnist_pkg.sv`,
`vector_multiplication_tiny.sv`, and `convolution_tiny_conv1.sv`, in that
order. It uses the unchanged golden `HW/mem_tiny/conv_1_weights.mem` through
the `WEIGHTS_PATH` string generic. The file hash is
`97a4408eef2cd89f61a731dde14533833aca2c997016d8bf96357e3b7d1ffb69`,
matching golden commit `46c462ed1dfd25086ad23c46fab61f271ab4cd83`.
Vivado confirms the generic resolved to this absolute path and `$readmemh`
read it successfully.

The Tiny configuration is 4 input features × 8 output channels, with eight
parallel `vector_multiplication_tiny` instances. Each MAC uses the verified
defaults: 16-bit input and weight precision (signed 17-bit ports), 8-bit
output, Q32 multiplier 229, and output zero point 123. Conv1 decodes packed
unsigned 16-bit weights and subtracts weight zero point 27166; input zero
point is zero. Each row is one 96-bit word: four 16-bit weights plus a signed
32-bit bias. The initialized array is 8 × 96 = 768 bits, folded into
constant logic rather than a writable memory.

Temporal and frequency context each have 700 × 16 = 11,200 bits; the validity
vector has 700 bits. The data arrays have indexed reads/writes and are not
reset bit-by-bit; validity clears on reset and sample end. The preliminary
mapping table lists each data array as 33 `RAM64M8`; the final cell-usage
summary reports 55 such primitives total (440 LUTs). The final utilization
report is authoritative after optimization. No BRAM or URAM is used. The 700
valid bits map to flip-flops and logic. The
message scheduler scans 21 neighbour slots plus one explicit self-loop, with
one prior same-channel context lookup; the current event updates context only
in DONE. Its IDLE/ISSUE/COLLECT/DONE FSM serializes 22 messages, while all
eight output MACs run in parallel for each message.

Position encoding is in Conv1, outside the MAC. `quant_position` performs
64-bit rational division and remainder, nearest-even rounding, and 16-bit
saturation for temporal and channel offsets; the self-loop uses a fixed
position value. The measured top therefore includes address selection,
feature construction, weight centering, MAC arithmetic, max aggregation, and
control. The variable division/remainder, rounding and MAC output paths are
potential timing pressure. No functional RTL was changed.

## Standalone `convolution_tiny_conv1` result

Run on 2026-12-27 with Vivado 2025.2 build 6299465, target
`xczu7ev-ffvc1156-2-e`, one synthesis thread, and the 10 ns clock-only XDC.
The 6 GiB virtual-memory ceiling and 300-second timeout were not reached.
`synth_design` took 126 s; the complete process took 2:50.04. Peak RSS was
3,865,948 KiB, with zero swap operations. Synthesis reported 0 errors,
0 critical warnings, and 24 warnings, primarily package-parameter notices.
The report stage noted missing OOC clock-source data; DRC says some
connectivity checks are incomplete for an OOC design.

| Resource / timing item | Result |
|---|---:|
| Total LUTs / logic LUTs / LUTRAM LUTs | 6,650 / 6,210 / 440 |
| Flip-flops | 1,726 |
| RAMB36 / RAMB18 / URAM | 0 / 0 / 0 |
| DSP48E2 | 32 |
| 10 ns WNS / TNS | -5.157 ns / -615.197 ns |
| Setup endpoints failing / total | 128 / 5,811 |
| Unconstrained internal endpoints | 0 |
| Inputs without input delay / outputs without output delay | 422 / 455 |
| Worst path | 15.138 ns, 69 logic levels |

The worst path starts at `slot_reg[4]/C` and ends at
`macs[0].mac/output_matrix_reg[0]/D`. It traverses 34 CARRY8 cells and a
DSP48E2 arithmetic chain. The estimated path is 6.443 ns logic plus 8.695 ns
unplaced route estimate. The report says timing constraints are not met.
Although internal setup endpoints have a clock, this clock-only OOC XDC has
no interface delays: 422 inputs and 455 outputs are reported without delay.
This is not a board interface budget, and the estimate is not placed/routed
timing or timing closure.

Vivado infers 32 DSP48E2 blocks, four per MAC, for trained-weight feature
products. It reports 496 CARRY8 cells across the design. The constant Q32
multiply by 229 adds no separately reported DSPs; accumulation, division,
rounding, saturation, and control use LUT/carry logic. Both context arrays
map to distributed RAM, not BRAM. The standalone MAC estimate was 3,256–3,288
LUTs, 72 FFs, and 32 DSPs. Measured Conv1 uses the same 32 DSPs but totals
6,650 LUTs and 1,726 FFs including context, position arithmetic, aggregation,
and control. Rebuilt hierarchy attributes 5,449 LUTs/65 FFs to the eight MAC
rows and 1,201 LUTs/1,661 FFs to the parent row. One MAC hierarchy row has a
large LUT attribution after flattening/rebuilding; treat that split as
hierarchical accounting, not a distinct RTL implementation. Total top-level
utilization is authoritative. The estimate matched DSP count but did not
predict total LUT/FF usage.

OOC DRC reports 32 each of DPIP-2 (DSP inputs not pipelined), DPOP-3 (PREG
not pipelined), and DPOP-4 (MREG not pipelined). These identify pipeline
opportunities, not synthesis failures. Later optimization candidates include
the position division path, message schedule, and BRAM organization for the
two 700×16 memories. None was implemented. Reports, log, resource usage, and
metadata are preserved under `results/convolution_tiny_conv1/`. Conv2–Conv4,
full-accelerator synthesis, implementation, and physical timing remain
untested.

## `convolution_tiny_int8` Conv2 architecture and synthesis attempt

The exact OOC dependencies are `mnist_pkg.sv` and
`convolution_tiny_int8.sv`. The standalone profile reproduces the verified
Conv2 wrapper defaults and weight path: 8 prior-layer features plus two
positions (10 message dimensions), 16 outputs, input/weight/output zero
points 123/131/147, input Q32 scale 261778656, and requantization multiplier
62865412. Vivado confirmed each value and loaded the actual `conv_2_weights.mem`.
Its SHA256 is `792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183`,
matching the golden commit.

The memory depth is 16 output rows × stride 2 = 32 64-bit words. For each
channel, the first word stores eight feature weights as bytes 0–7. The second
stores signed bias in bits 31:0 and the two position weights in bits 55:48 and
63:56. This matches `SW/export_fpga_weights_tiny.py` and the RTL's indexed
reads. Inputs and weights are centered by their respective zero points. A
40-bit signed accumulator starts from the sign-extended 32-bit bias and sums
10 centered products. A signed 72-bit product applies the Q32 multiplier;
round-to-nearest-even precedes output-zero addition, 0–255 saturation, max
aggregation, and the quantized ReLU floor at 147.

Unlike Conv1's eight parallel MAC instances, this module has one output
channel datapath and processes channels sequentially. Each `CALCULATE` cycle
contains the 10 input/position product terms for one output channel; all 16
channels are processed serially for an active graph message. `SELECT_EDGE`
skips disconnected or context-invalid slots; one explicit self-loop is always
processed. The message slot scans up to 21 neighbor positions plus self. The
context is 700×8 bytes = 44,800 bits plus 700 valid bits. Current event
features are captured at acceptance. Historical source context is read at a
selected neighbor address and updated only in FINISH; an `is_last` event
clears validity so the next sample cannot reuse old feature data. Reset
clears validity and control state, not the context payload bits.

Position encoding uses 64-bit quotient/remainder arithmetic, nearest-even
rounding, and 8-bit saturation with the Conv2 input scale and zero point.
The nominal time and channel denominator arguments are 20,000 and 200. The
centered 8-bit message products, accumulation, Q32 multiplication, rounding,
and saturation are combinational in a channel calculation. The message
features and packed weight words use dynamic indexing. These choices can
create long arithmetic and mux paths.

### Conv2 synthesis attempt result

Preflight found no active Vivado/XSim process, 9.1 GiB available RAM, 4.7 GiB
free swap, 5.8 GiB temporary space, and 55 GiB on the repository filesystem.
The run used Vivado 2025.2 build 6299465, `xczu7ev-ffvc1156-2-e`, one thread,
the 10 ns clock-only XDC, a 6 GiB virtual-memory ceiling, and a 300 s timeout.
The only launch ran 3:40.65, below the timeout, and ended with status 139.

Elaboration and early optimization completed, but Vivado printed a warning
that the 700×8 `context_features_reg` could be implemented as 44,800
registers. Its preliminary ROM report maps the 32×64 weight array to LUTs.
The preliminary DSP report shows operator shapes, not final DSP utilization.
Vivado then failed during timing optimization with
`tcmalloc: allocation failed 8192`, abnormal termination, and a segmentation
fault. Peak RSS was 5,493,808 KiB with zero swap operations. Kernel journal
inspection found no OOM-kill entry; therefore a kernel OOM kill is not
confirmed. Resource/allocator pressure near the configured virtual-memory
ceiling is plausible, but the exact failure trigger is unproven. No identical
retry was made. Final resource and timing reports do not exist, and no final
Conv2 utilization or WNS/TNS should be inferred from the partial output.

### Conv1 versus Conv2 architecture

Conv1 has eight output MACs operating in parallel, four products per output,
16-bit feature inputs, and two 700×16 context arrays (22,400 payload bits).
Its completed synthesis measured 32 DSP48E2, 6,650 LUTs, 1,726 FFs, and 440
LUTRAM LUTs; its worst clock-only estimate was -5.157 ns WNS. Conv2 has a
single channel datapath reused for 16 channels, ten product terms per channel
calculation, 8-bit layer features, and one 700×8 context array (44,800
payload bits), twice Conv1's context payload. Conv2's synthesis did not reach
final mapping, so resource and timing totals cannot be compared. The early
register warning and wide-multiplier pipeline warning identify areas to
review before any separately approved optimization; the functional RTL was
not changed.

Partial log, resource-use output, and crash reports are in
`results/convolution_tiny_int8_conv2/`. The runner accepts a profile argument;
only `conv2` is currently enabled for this top. Conv3 and Conv4 profiles have
not been enabled or synthesized.

The isolated memory-inference follow-up is documented in
`experiments/context_memory/README.md`: a GUI-tested 700×64 synchronous
prototype inferred two RAMB36E2 blocks in its own OOC run. This does not
change the shared INT8 engine. A separate functionally verified BRAM-backed
Conv2 copy has since completed one OOC run; its detailed result follows.

## Experimental BRAM-backed Conv2 OOC result

Only `experiments/conv2_bram/convolution_tiny_int8_bram.sv` was synthesized as
the top, with its experimental context memory and required package. The first
run script also parsed the unchanged golden engine source, but the synthesized
hierarchy contains only the experimental top and `context_mem`; no golden
engine instance or cells were present. The script has since been corrected to
read only the exact dependencies; the successful synthesis was not repeated.
Vivado 2025.2 confirmed the 8→16 Conv2 parameters, 10 message dimensions, and
loaded the actual Conv2 weight memory (SHA256
`792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183`). The
source and weight hashes remain as recorded in the experiment's run metadata.

Final utilization is 4,100 LUTs (all logic), 1,860 FFs, 3 RAMB36E2, 0
RAMB18E2, 0 URAM, and 3 DSP48E2. The hierarchy assigns 3,918 LUTs, 701 FFs,
and two RAMB36E2 to `context_mem`. Its 700×64 / 44,800-bit payload is reported
as two RAMB36E2 blocks (one 1024×36 and one 1024×28 mapping); it was not
expanded to payload registers and no LUTRAM was reported. The top-level row
has 182 LUTs, 1,159 FFs, one additional RAMB36E2, and three DSP48E2. The
extra generated RAMB36E2 is not semantically labelled in the final RAM report.
The preliminary ROM report lists `weight_words` as LUT and `p_0_out` as both
LUT and Block RAM, so the final attribution for the weight ROM is ambiguous.

The clock-only 10 ns timing estimate has WNS -8.140 ns, TNS -1908.137 ns, and
256 failing setup endpoints out of 3,369. There are zero unconstrained
internal endpoints, 454 inputs without input delays, and 595 outputs without
output delays. The worst estimated path runs from
`edges_reg_reg[3][dt][0]/C` to `maxima_reg[0][0]/CE`: 18.035 ns total, 7.317 ns
logic, 10.718 ns estimated route, and 85 logic levels. This does not meet the
10 ns synthesis estimate and is not placed-and-routed timing or timing
closure. The log records 36 CARRY8 cells on the worst path and 278 CARRY8
cells overall. Vivado reports 0 synthesis errors and 0 critical warnings;
the synthesis summary has 24 warnings, chiefly package parameters treated as
localparams. Timing/DRC reports add the unset OOC `HD.CLK_SRC` and incomplete
connectivity-check warnings.

Synthesis took 93 s; full command elapsed time was 2:15.88. `/usr/bin/time`
measured 3,777,568 KiB peak RSS and zero swap operations. Vivado reports
`synth_design` peak PSS 3,547.843 MB and peak VSS 5,799.973 MB; full-process
peak VSS was not recorded by `/usr/bin/time`. The run used one thread, a
6 GiB virtual-address ceiling, 300 s timeout, and repository-local `TMPDIR`.

Compared with the original shared Conv2 attempt, this run completed; the
original stopped during timing optimization without final utilization, so
exact LUT/FF savings cannot be claimed. The standalone memory prototype used
two RAMB36E2 and 937 LUTs / 701 FFs, but its figures are not directly
subtractable from the complete engine. The experimental context hierarchy's
3,918 LUTs suggest the 700-bit validity/address-selection logic merits later
review. No RTL was changed during synthesis and no optimization was applied.

Reports, logs, run environment, and resource-use data are preserved under
`experiments/conv2_bram/results/synthesis/run_20261228_01/`. The detailed
functional and synthesis record is in
`experiments/conv2_bram/VERIFICATION_SUMMARY.md` and
`experiments/conv2_bram/results/synthesis/run_20261228_01/run_metadata.md`.

## Generalized BRAM-backed Conv2–Conv4 functional experiment

`experiments/int8_bram_generalized/` contains a separate parameterized packed
context store and shared experimental engine for 8-, 16-, and 32-feature
inputs. The 64-, 128-, and 256-bit memory tests and the Conv2/Conv3/Conv4
directed, randomized, and three-SHD fixture regressions passed 61,661,217
checks with zero errors, including a separate 551-check handshake/reset test.
The tests ran sequentially through Vivado 2025.2 GUI XSim. Direct CLI XSim
still raises its Tcl runtime exception before testbench execution. The
generalized engine has since been synthesized sequentially for Conv2, Conv3,
and Conv4. The 700×64, 700×128, and 700×256 context payloads mapped to 2
RAMB36E2, 4 RAMB36E2, and 7 RAMB36E2 plus 1 RAMB18E2 respectively. All three
runs completed without synthesis errors or critical warnings, but all fail
the initial 10 ns setup estimate. Results, hashes, timing paths, resource
telemetry, and report locations are in
`experiments/int8_bram_generalized/SYNTHESIS_SUMMARY.md`.

## Standalone Tiny global mean pool OOC synthesis

The standalone `tiny_mean_pool` run used the verified instance configuration:
64 channels, 16,384 maximum events, 15-bit count, and 22-bit channel sums.
Vivado 2025.2 synthesized the source alone with the same ZCU104 part, 10 ns
clock, single thread, 6 GiB virtual-memory limit, 300-second timeout, and
repository-local temporary directory. It measured 3,092 LUTs, 1,990 FFs,
515 CARRY8 cells, no LUTRAM/BRAM/URAM/DSP, and WNS/TNS of -8.878/-4,545.717
ns with 512 failing setup endpoints. The critical path is from channel-sum
state through the variable divide/remainder and rounding logic to an output
register. Inputs/outputs have no interface-delay constraints; there are zero
unconstrained internal endpoints. The synthesis estimate fails the 10 ns
constraint and is not timing closure. The standalone subtotal after adding
pooling is 32,593 LUTs, 12,913 FFs, 14.5 BRAM36 equivalents, and 43 DSPs; it
does not represent a complete integrated synthesis. Details and preserved
reports are in `results/tiny_mean_pool/SYNTHESIS_SUMMARY.md`.

## Complete BRAM-backed Tiny integration OOC attempt

The isolated experimental top `tiny_graph_pool_absolute_bram` completed
`synth_design` for the absolute graph generator, Conv1, generalized BRAM
Conv2–Conv4, and mean pooling. Utilization measured 31,961 LUTs, 12,919 FFs,
14 RAMB36E2, one RAMB18E2, and 43 DSP48E2. The three context payloads mapped
to their expected BRAM counts. The existing 300-second timeout expired while
Vivado generated post-synthesis timing reports, after writing flat and
hierarchical utilization reports. Integrated WNS/TNS, worst path, and DRC
results are unavailable; no timing closure is claimed. See
`experiments/tiny_absolute_bram_integrated/INTEGRATED_SYNTHESIS_SUMMARY.md`
and its persistent `results/synthesis/run_20261228_204702/` files. The
attempt was not retried.

## Complete pipelined integrated accelerator

The isolated complete Tiny graph-to-pool pipeline has now completed OOC
synthesis. Its report is in
experiments/tiny_absolute_pipelined_integrated/INTEGRATED_PIPELINED_SYNTHESIS_SUMMARY.md.
The context payloads remain BRAM-backed. The global critical path moved to
mean-pool sum-to-output arithmetic (WNS −8.928 ns at 10 ns); timing closure
has not been achieved. The persistent checkpoint and reports are in
experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/.
