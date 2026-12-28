# Tiny absolute graph-to-pool BRAM integration

## Scope and preserved baseline

This is an isolated experiment under
`HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/`.
No golden RTL, generalized BRAM engine, trained parameter file, checkpoint,
golden integration project, or prior synthesis result was changed.

- Branch: `fedora_hw_dev`
- Golden commit/tag: `46c462ed1dfd25086ad23c46fab61f271ab4cd83` /
  `tiny-absolute-rtl-verified-v1`
- Golden functional baseline: 5,514,662 checks, zero errors
- Generalized INT8 BRAM functional baseline: 61,661,217 checks, zero errors
- Vivado: 2025.2; target part: `xczu7ev-ffvc1156-2-e`

## Architecture and dependencies

The experimental top `tiny_graph_pool_absolute_bram` connects live outputs:

```text
edges_gen_tiny + feature_gen_tiny_absolute
  -> convolution_tiny_conv1 (golden Conv1)
  -> convolution_tiny_int8_bram_generalized (Conv2)
  -> convolution_tiny_int8_bram_generalized (Conv3)
  -> convolution_tiny_int8_bram_generalized (Conv4)
  -> tiny_mean_pool
```

The top is deliberately separate from `tiny_graph_pool_absolute` and all
golden wrappers. `tiny_graph_conv1_absolute` contains the golden graph
generator and Conv1. Conv2–Conv4 use the already verified parameterized BRAM
engine and `tiny_context_memory_bram_param`. Pooling uses the unchanged
`tiny_mean_pool`.

The isolated simulation source list is configured by
`setup_integrated_gui.tcl`: `mnist_pkg.sv`, edge generator, absolute feature
generator, absolute graph wrapper, Tiny MAC, Conv1, Conv1 graph wrapper, the
golden INT8 engine and absolute Conv2–Conv4 wrappers (golden comparison side),
mean pool, generalized context memory, generalized INT8 engine, experimental
top, and the two integration testbenches.

## Parameter configuration and payloads

All layer parameters match the verified generalized functional/synthesis
profiles. Each INT8 layer uses 8-bit input/output values, 700 context
addresses, a 40-bit signed accumulator and a 72-bit product/requantization
path. Feature bytes remain low-byte-first in each packed context word.

| Layer | Input → output | Precision (input/weight/output) | Input/weight/output ZP | Input scale Q32 | Requant multiplier Q32 | Context |
|---|---:|---:|---:|---:|---:|---|
| Conv1 | 4 → 8 | 16 / 16 / 8 | 0 / 27166 / 123 | N/A (no input-scale generic in the MAC) | 229 | Existing Conv1 context |
| Conv2 | 8 → 16 | 8 / 8 / 8 | 123 / 131 / 147 | 261778656 | 62865412 | 700 × 64 bits |
| Conv3 | 16 → 32 | 8 / 8 / 8 | 147 / 114 / 135 | 302987200 | 45890364 | 700 × 128 bits |
| Conv4 | 32 → 64 | 8 / 8 / 8 | 135 / 119 / 118 | 263328320 | 48936452 | 700 × 256 bits |

The four modules load `HW/mem_tiny/conv_{1,2,3,4}_weights.mem` respectively.
The full graph edge vector and event metadata pass through each INT8 stage.
The graph feature representation remains the recovered historical absolute
representation; Conv1 message positional inputs retain their verified
relative-position encoding.

## Transaction and backpressure design

The source input is accepted only when the top-level `ready` is high. That
signal requires all convolution stages and pooling to be ready, and no prior
top-level transaction to be outstanding. The top holds one transaction in
flight. This conservative schedule prevents a non-stallable event pulse from
reaching a busy downstream stage. Each stage receives the preceding stage's
live event, edge vector, and feature array. The testbench drives a valid event
until an acceptance edge and uses per-stage transaction-order scoreboards; it
does not require stage valid pulses to line up by cycle.

Pool `out_valid` is held until `pooled_ready`. While the pool is dividing or
holding an output, its input-ready signal blocks top-level event acceptance,
so a non-stallable Conv4 pulse cannot be lost and a pending pooled result
cannot be overwritten. Reset clears stage control and validity state and
clears the pool's pending output. The testbench exercised reset during a
live convolution transaction, during idle, and while a pooled result was
pending.

## Directed live-cascade result

Vivado GUI-launched XSim ran the existing directed fixture with 5 samples,
32 events and 220 connected edges. Every stage was checked against the golden
complete accelerator and its independent integer reference. Packed edge words
were checked at each experimental convolution boundary; each word includes
all 21 slots and their connectivity/time-difference fields.

| Measurement | Result |
|---|---:|
| Accepted input events | 32 |
| Golden / BRAM Conv1 outputs | 32 / 32 |
| Golden / BRAM Conv2 outputs | 32 / 32 |
| Golden / BRAM Conv3 outputs | 32 / 32 |
| Golden / BRAM Conv4 outputs | 32 / 32 |
| Golden / BRAM pooled samples | 5 / 5 |
| Testbench checks | 44,339 |
| Numerical, metadata, pool, or protocol errors | 0 |
| Cycles with golden/experimental top-ready disagreement | 0 |

Each implementation's stage outputs matched the integer fixtures. The
feature-byte comparison counts below include the golden and experimental
output arrays independently:

| Stage | Feature-byte comparisons (both implementations) | Golden latency min/max/avg cycles | BRAM latency min/max/avg cycles |
|---|---:|---:|---:|
| Conv1 | 512 | 115 / 115 / 115 | 115 / 115 / 115 |
| Conv2 | 1,024 | 155 / 491 / 265 | 155 / 491 / 265 |
| Conv3 | 2,048 | 211 / 1,219 / 541 | 211 / 1,219 / 541 |
| Conv4 | 4,096 | 299 / 2,651 / 1,069 | 299 / 2,651 / 1,069 |
| Pool | 640 |  — |  — |

Pool latency from acceptance of each sample's final input event through
pooled-valid was 856.8 cycles average for both implementations. Pool output
bytes were compared against the independent pooled fixture and remained
stable under the directed output hold. The test sends input events
conservatively and waits for each Conv4 result, so it does not report a
sustainable streaming acceptance interval.

## Directed flow/reset result

The separate flow/reset test passed 2,758 checks with zero errors:

- 5 events accepted; 4 Conv4 transactions completed.
- One accepted event was intentionally aborted by reset during active
  processing.
- Two pooled results were accepted; one third pending pooled result was
  intentionally discarded by reset before acceptance.
- The pending pooled data stayed stable for five cycles under backpressure.
- A held-valid event remained asserted through 300 busy cycles and was
  accepted once ready returned.
- The same-channel two-event sample and a one-event post-reset recovery sample
  completed; their final events/features/edges matched between golden and
  BRAM cascades. Pool outputs matched and both pool error flags stayed clear.
- Idle reset and active reset cleared valid state and restored ready.

Accepted/completed/reset-aborted counts are distinguished in the testbench.
This small test does not independently measure long-stream sustainable event
throughput or a numeric inter-acceptance interval. It also is not a full
cycle-by-cycle comparison of every internal stage ready signal.

## Reproduction commands

From the repository root, with Vivado settings loaded and a working desktop
display, the validated sequential entry point is:

```bash
source /opt/Xilinx/2025.2/Vivado/settings64.sh
export TMPDIR="$PWD/HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/tmp"
vivado -mode gui \
  -source "$PWD/HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/run_directed_gui.tcl" \
  -log "$PWD/HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/logs/vivado_gui_regression.log" \
  -journal "$PWD/HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/logs/vivado_gui_regression.jou"
```

The run script first configures `tb_tiny_graph_pool_absolute_bram` with
`BASE=HW/verification/tiny_absolute_graph/directed`,
`REFS=HW/verification/tiny_absolute_layers/directed`,
`POOL=HW/verification/tiny_absolute_pool/directed`, `N=32`, and `S=5`. It
closes that simulation before selecting and launching
`tb_tiny_graph_pool_absolute_bram_flow_reset`. The xelab property
`xsim.elaborate.mt_level` is set to `off`; the generated xelab command
contained one `--mt off` and no duplicate threading option. The project and
simulation databases are isolated under this experiment's `gui_project/`.

The full Vivado transcript is in `logs/vivado_gui_regression.log`; concise
per-run output excerpts are in `logs/directed_result.log` and
`logs/flow_reset_result.log`. An initial Tcl option-syntax failure is
preserved as `logs/setup_property_failure_preserved.log`. An initial sandbox
X11 launch failure is also retained in `logs/vivado_directed_and_flow.log`.
Host display access was then used for the successful run. The two simulation
tops compiled/elaborated and reached `$finish`. The runner's final status
message was subsequently changed to brace-quoted Tcl text to avoid expanding
the literal `$finish`; simulations were not rerun for that message-only fix.

## Source and parameter hashes

| File | SHA-256 |
|---|---|
| `HW/src/edges_gen_tiny.sv` | `d60f3f2fc8419f5cfc4567f998496931e2efdc31b15513a585ae4aae0dcb54eb` |
| `HW/src/feature_gen_tiny_absolute.sv` | `54284dfcc2b6a4a2594a8fec1004c2067c06953f5246ba7e0a328f284182b5f9` |
| `HW/src/generate_graph_tiny_absolute.sv` | `d0a27bcca087976e66bdc8a47b594f8f686f2e5ff041546e06dbc007a92bae59` |
| `HW/src/convolution_tiny_conv1.sv` | `414d431114ff9655b4151fb31162c1b44567cef2b72f3ba244ed8200c8159e27` |
| `HW/src/convolution_tiny_int8.sv` | `b919abff07c94daacac85eddacbd8a984435ec58c6139cf2a294991ad3c16f81` |
| `HW/src/tiny_graph_conv1_absolute.sv` | `3666c533ce6c6d43444f492af098fd32d89e4e29a2dbe25fb068a55c88e08955` |
| `HW/src/tiny_graph_conv2_absolute.sv` | `a9cbc186dd8b13c56a7a976a5787e955624c3c808ee68bb010edaba6e33205a5` |
| `HW/src/tiny_graph_conv3_absolute.sv` | `633370960bd64a50328d8a8104e37e6af7bcb7e3ab031c7352badaa06751ab15` |
| `HW/src/tiny_graph_conv4_absolute.sv` | `b597d033d8fe4349b7bb5b7d92b39bdbfe530b2a044fd228575999c7b86c29d6` |
| `HW/src/tiny_mean_pool.sv` | `f3af633911597a015274ac82b23ea325ad591bbc8417cfcdbf827d88cddad37c` |
| `HW/src/tiny_graph_pool_absolute.sv` | `81bdd71bb2b370cbab483d6f42ecb09e8599aaba457ab382d1c63b4eae0f5387` |
| Generalized BRAM context | `b7a271f82b0bfc1eea5d2c566f897332a9cbb65cb3f76bca37a0760eae13368c` |
| Generalized INT8 engine | `a587d8d15a22a685842d6b523396153bf8536bee1084ea40484c4cb9b83b8c7a` |
| Conv1 weight memory | `97a4408eef2cd89f61a731dde14533833aca2c997016d8bf96357e3b7d1ffb69` |
| Conv2 weight memory | `792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183` |
| Conv3 weight memory | `85ab9b434580a09d1301d8b347891b4b790cdd5b5dcb4412e1b2918474e33506` |
| Conv4 weight memory | `a9e404d30b0b72fd996befbf4b9c129888ce9050938b8237a27a6a948c7c62e9` |
| Float checkpoint | `a394cf54c273a23cdef1c83861090849a99ccd79c549bcfa75aa8372d94ecb5a` |
| Calibrated checkpoint | `375ece2c766b10879c0bc98c548bbe36c7df57c3d1175cc948f2c6416ab3d2b4` |
| Quantized checkpoint | `944c4e7319411d8d687dd57ff41a99f33e90ecdac4ea39928f29a725e88e60e7` |
| Host classifier parameters | `7f0f83e4960af95e3d5c9db10b546a33c3d29d590985dcc0c6794ab856200993` |

New experimental files:

| File | SHA-256 |
|---|---|
| `tiny_graph_pool_absolute_bram.sv` | `61ed8b3112df8a6df7b87b4aa6d6cbbfc77ff020cc5e9d576fd59f2921f11cae` |
| `tb_tiny_graph_pool_absolute_bram.sv` | `cad5cf185551738146338c9995b017aea5b5f4ceb5ce65fb068248720b5fc0fa` |
| `tb_tiny_graph_pool_absolute_bram_flow_reset.sv` | `540a0bc7072c62f144debb3d486e6c7a1209203e56555a5bfacd953d74b6d90f` |
| `setup_integrated_gui.tcl` | `f8deb21a364c4aabc5d4bba03e51fded8e912a0d631475af81729f3a40a101a2` |
| `run_directed_gui.tcl` | `80b7cf0f978972ebb66e925201346abecd42039d7e831806bea2394ce2d63a13` |

## Limits and next verification step

This verifies only the 32-event directed dataset and directed flow/reset
scenarios. The 20-random-sample and three-SHD live cascaded runs have not been
launched. No full-test RTL simulation, integrated synthesis, timing closure,
or physical ZCU104 execution is claimed. Vivado reported approximately
10.6 GB peak process memory during GUI simulation startup; future runs should
remain sequential and be preceded by a memory check.

After review, the next simulation matrix should configure `dataset=random`
with `N=4671`, `S=20`, then each SHD sample with `(N,S)` equal to
`(11273,1)`, `(9386,1)`, and `(10424,1)`, closing each simulation before
launching the next. Compare all layer outputs and pooled values using the same
transaction scoreboard and fixture directories.
