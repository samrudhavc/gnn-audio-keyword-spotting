# Pipelined INT8 engine implementation summary

Date: 2026-12-28
Worktree: `/home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-timing`
Branch/HEAD: `fedora_tiny_timing_dev` / `1a6ed2b39145cb7a26ec6261d585148b23fc0cb4`

## Isolated files and dependencies

- `convolution_tiny_int8_bram_pipelined.sv` — new parameterized experimental
  engine. It instantiates the existing verified
  `tiny_context_memory_bram_param.sv` and does not edit the golden engine or
  verified generalized BRAM engine.
- `tb_int8_bram_pipelined_equiv.sv` — parameterized transaction scoreboard
  comparing the generalized BRAM engine, pipelined engine, and independent
  integer reference fixtures.
- `run_directed_gui.tcl` — temporary Vivado GUI setup used for the bounded
  directed run. It is not a production regression runner yet.

RTL compile dependencies are `HW/src/mnist_pkg.sv`, the existing parameterized
context memory, the existing generalized BRAM engine, and the two new files.
Layer weights and directed fixtures are read from the preserved worktree.
Only one context memory instance exists per experimental convolution instance;
no duplicate payload store was added.

## Pipeline and scheduling

The unchanged `IDLE → SELECT_EDGE → POSITION_PREP` front end retains the
synchronous registered context read in `SELECT_EDGE`. The following
`POSITION_PREP` state only consumes `context_read_data` when
`context_read_valid` is high. Self-loop data still comes from captured current
features. It registers the full selected feature word and the exact existing
quantized time and channel bytes once for that edge.

`CHANNEL_PIPE` then issues output-channel tokens while the message is stable:

1. Stage 1 registers four signed 40-bit partial sums. The 32-bit signed bias
   is seeded into group 0. `GROUP_SIZE=ceil((INPUT_FEATURES+2)/4)` partitions
   the terms: 3/3/3/1 for Conv2, 5/5/5/3 for Conv3, and 9/9/9/7 for Conv4.
2. Stage 2 registers their signed 40-bit sum.
3. Stage 3 registers Q32 requantization, nearest-even rounding, output-zero
   addition, and 8-bit saturation.
4. The retirement edge updates the tagged output-channel maximum.

Valid, slot, channel, and `is_last` tags travel through all arithmetic
registers. The event and edge metadata remain in the single outstanding
`event_reg`/`edges_reg` transaction; the engine cannot accept another event
until `FINISH`. Channels issue on consecutive `CHANNEL_PIPE` cycles (the RTL
supports channel-token II=1 within one edge). This is not an independent
saturated-II measurement. The final token drains before the slot advances, so
max updates across edges remain in order. Context write/valid clear happens
only in `FINISH`, after the final token retired. Reset clears all pipeline
valids, returns to IDLE, clears context validity via the shared memory, and
suppresses any pending output pulse.

Arithmetic latency from the clock edge that captures a partial-sum token to
the edge that retires its max update is 3 cycles. A position-preparation cycle
is incurred once per active message/edge. Event latency also includes graph
slot traversal and all edge/channel work. All these are cycle counts, not a
frequency or throughput claim.

## Arithmetic preservation

The new engine retains the generalized engine's input/weight zero-point
subtraction expressions, weight layout and low-byte-first feature packing,
position function, bias sign extension, signed 40-bit accumulator storage,
signed 72-bit Q32 product/result path, arithmetic shift by 32, low-32-bit
remainder, ties-to-even rounding, output-zero addition, 0…255 clamp, and
unsigned max aggregation.

Partial additions remain 40-bit two's-complement additions. Addition modulo
2^40 is associative, and all terms are partitioned exactly once with the bias
in group 0; thus regrouping preserves the final 40-bit accumulator bit
pattern, including wrap semantics. The source-level input/product sizing
remains the same as the verified engine. No parameter, weight, positional
constant, or output reference was changed.

## Bounded validation

Vivado 2025.2 `xvlog` compiled the new engine and testbench with the verified
context memory/generalized engine. `xelab --mt off` elaborated Conv2, Conv3,
and Conv4 using their actual weight files. A GUI-launched Vivado XSim run then
executed the 32-event, 5-sample directed fixture sequentially for all profiles.
The GUI project and temporary compile files were under `/tmp/phase3a2`; no
verified project was modified. Each run terminated through `$finish`.

| Profile | Accepted | Golden outputs | Pipelined outputs | Feature comparisons (both paths combined) | Checks | Errors | Golden latency min/max/avg | Pipelined latency min/max/avg |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Conv2 | 32 | 32 | 32 | 1,024 | 6,867 | 0 | 40 / 376 / 150.00 cycles | 44 / 464 / 181.50 cycles |
| Conv3 | 32 | 32 | 32 | 2,048 | 11,923 | 0 | 56 / 728 / 276.00 cycles | 60 / 816 / 307.50 cycles |
| Conv4 | 32 | 32 | 32 | 4,096 | 22,035 | 0 | 88 / 1,432 / 528.00 cycles | 92 / 1,520 / 559.50 cycles |
| **Total** | **96** | **96** | **96** | **7,168** | **40,825** | **0** | — | — |

Every pipelined feature byte matched both the generalized BRAM engine and the
independent integer reference; output event and all edge metadata matched.
The pipeline completed each event exactly once. Measured pipelined average
event latency is 31.5 cycles higher in each directed profile. The test driver
waits for both engines before offering each next event, so its event spacing
does not measure sustainable throughput or top-level acceptance interval.

Vivado GUI run memory telemetry reported about 10.36 GB peak process memory
and about 0.56 GB peak XSim kernel memory; no swap pressure appeared in the
preflight/observed checks. The direct XSim runtime was not used. A first GUI
start inside the sandbox could not connect to X11; the unsandboxed GUI run
worked after correcting the temporary Tcl property syntax. That correction
was in `/tmp` only.

## Files and hashes

| File | SHA-256 |
|---|---|
| `convolution_tiny_int8_bram_pipelined.sv` | `72b622582ec595558ca94880c9d2e486ba9464848626e4571b5cbc889ebf2bd2` |
| `tb_int8_bram_pipelined_equiv.sv` | `f0d8763b8a39ee06f1cabdbe1873817e8cff5033f53b8c879e6ce47121d0a710` |
| `run_directed_gui.tcl` | `d0a252f5f5898916904f853caad52a7d1ab88567f59695c1444545fb812be6c3` |

The protected source and weight hashes remain as documented in
`CRITICAL_PATH_INVESTIGATION.md`; the baseline RTL, wrappers, generalized
engine, parameterized context memory, and trained parameter files were not
edited. No synthesis was run.

## Remaining validation before synthesis

This is a bounded directed numerical smoke pass, not the complete pipeline
verification. Still required:

- Dedicated pipelined reset/held-valid/ready-busy regression, including reset
  while tokens occupy each stage and explicit accepted/completed/aborted
  accounting.
- Explicit arithmetic boundary vectors for negative and positive centered
  products, accumulator bounds, both nearest-even tie parities, saturation,
  and ReLU/max thresholds. The 32-event fixture is not claimed to cover every
  one of these exact boundaries.
- Full directed, 20-sample randomized, and three-SHD-fixture equivalence for
  each of Conv2, Conv3, and Conv4 before any synthesis attempt.
- Independent saturated channel-token II and event acceptance/completion
  interval measurement.
- Synthesis of the experimental engine only after those checks pass; no
  timing improvement is yet measured or claimed.
