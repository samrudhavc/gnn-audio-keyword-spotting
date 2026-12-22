# Tiny Conv1 fixed-point implementation and verification

## Repository cleanup

The verified Conv1 baseline and synthesis reports were committed previously as
`ec982dd`. The generated XSim libraries, disposable Vivado project copies and
older source backups were moved to the external dated backup; its
`BACKUP_MANIFEST.txt` records original paths. The four Tiny weight memories,
trained checkpoints, datasets, virtual environment, active Vivado projects,
and the tracked numerical RTL and reference vectors were retained.

The synthesis reports referenced below are post-synthesis estimates, not routed
timing closure. Historical sections describe their status at the time they
were written. Recreate a simulation working directory and recompile its XSim
snapshot before using command examples that refer to removed generated builds.
After cleanup, Vivado 2025.2 rebuilt the integrated active-reset test and
passed 314 checks with zero errors. XSim failed to initialize in the sandbox;
the same compiled snapshot passed when run outside it.

## 2026-12-22 baseline preservation and synthesis results

The verified RTL, selected testbenches, reference scripts, Conv1 weights, and
reference memories were committed in `ec982dd`. No arithmetic RTL was optimized. The integrated testbench calls
`$finish` after its successful summary. Recompilation and elaboration with XSim
2025.2 succeeded, but two `xsim integrated_finish -runall -testplusarg
DIR=../integrated_directed -testplusarg N=32` attempts exited before simulation
with `ERROR: unexpected exception when evaluating tcl command` while reporting
shell status 0. Therefore the termination change has not yet passed runtime
regression in this environment. The 393,960 prior checks, including 314 reset
checks, remain historical results, not a new regression result.

Before synthesis `free -h` reported 10 GiB available of 15 GiB RAM and all
8 GiB of `/dev/zram0` swap unused. From `synthesis/`, Vivado 2025.2 ran
`ulimit -v 7340032; timeout 300 /opt/Xilinx/2025.2/Vivado/bin/vivado -mode
batch -nojournal -nolog -source ../synth_ooc.tcl`. The script uses one thread,
the xczu7ev-ffvc1156-2-e part, and a 10 ns clock. Integrated out-of-context
synthesis completed with 0 errors, 0 critical warnings and 30 warnings; peak
reported aggregate PSS was 4867.508 MiB. Reports are retained in
`synthesis_reports/`; the generated checkpoint and tool logs are excluded.

Synthesis utilization: 8974 CLB LUTs (including 704 distributed RAM LUTs),
4143 registers, 34 DSPs, zero block RAM tiles, and zero latch registers.
Final RAM mapping lists graph time context and both Conv1 feature contexts in
distributed RAM; Vivado warned that the graph block-RAM attribute was infeasible.
The two Conv1 contexts each have 700 16-bit entries and a 700-bit valid vector.
The eight parallel MACs contain 64-bit accumulators and 96-bit intermediates;
position rounding uses 64-bit division and remainder. These code widths do not
by themselves imply that every operator remains full width after synthesis.

The 10 ns post-synthesis timing estimate fails: WNS -5.217 ns, TNS -654.054 ns,
142 failing setup endpoints. The worst path runs from Conv1 slot state to a MAC
output register, with 69 logic levels and estimated 15.198 ns data-path delay.
The DRC reports 100 DSP pipeline warnings. Clock source location was not set for
out-of-context timing; placement, routing, complete interface constraints, and
physical timing closure have not been evaluated. Standalone synthesis was not
needed to obtain integrated results; further breakdown and arithmetic changes
should follow baseline commit and numerical regression. The prior float32 versus
integer discrepancies and dataset/reference regeneration limitations remain.

## 2026-12-22 active-reset and synthesis follow-up

`HW/tb/tb_tiny_graph_conv1_reset.sv` seeds contexts, then resets during graph
processing and separately during Conv1 processing. It checks each stage is
actually busy, watches 130 cycles for an aborted output, and compares the
first post-reset event, edges, graph features, and all eight Conv1 channels to
the independent directed reference. XSim 2025.2: **314 checks, zero errors**.
This is an end-to-end stale-context check; graph context clearing prevents a
stale edge from reaching Conv1, so it does not independently observe the
internal Conv1 context RAM contents.

From `HW/verification/tiny_conv1_work/integrated_reset`, with `TMPDIR` set to
the absolute `HW/verification/tiny_conv1_work/tmp` directory:

```
xvlog -sv ../../../src/mnist_pkg.sv ../../../src/edges_gen_tiny.sv ../../../src/feature_gen_tiny.sv ../../../src/generate_graph_tiny.sv ../../../src/vector_multiplication_tiny.sv ../../../src/convolution_tiny_conv1.sv ../../../src/tiny_graph_conv1.sv ../../../tb/tb_tiny_graph_conv1_reset.sv
xelab -mt off tb_tiny_graph_conv1_reset -s integrated_reset
xsim integrated_reset -runall
```

Before one new synthesis attempt, `free -h` showed 3.8 GiB available RAM and
only 216 KiB free of 8 GiB swap. Vivado 2025.2 was run once, with
`general.maxThreads=1`, a shell virtual-address limit of 3145728 KiB per
process, and a 120-second timeout. It aborted during synthesis with
`std::bad_alloc` under that limit. This is a resource-limited failure and does
not prove an RTL synthesis error. No utilization or timing reports were
produced. The earlier uncapped multi-thread attempt was killed by the kernel
OOM killer. No repeated uncapped attempt was made. See the local ignored log
`integrated_reset/vivado_limited.log` and the generated crash dump for details.

RTL review identifies potential efficiency costs: asynchronous feature-context
reads mapped to distributed RAM in the previous incomplete synthesis; the
context-valid vector is 700 bits; eight parallel MACs use wide 64-bit
accumulators and 96-bit requantization intermediates; combinational rational
position division/remainder and associated arithmetic may create significant
logic and timing pressure. The current wrapper serializes events and leaves
the graph stage idle while Conv1 runs. Exact resource cost, latch status and
timing remain unverified until synthesis completes. These are review findings,
not measured savings; no verified arithmetic or graph RTL was changed.

The candidate staging list is in `COMMIT_CANDIDATES.md`. The testbench termination issue described in the latest follow-up above has since been addressed.

## Integrated verification update

`HW/src/tiny_graph_conv1.sv` connects the unchanged verified graph generator to
Conv1. It accepts a new input only when both stages are ready and no prior
transaction is outstanding. This conservative one-event policy eliminates the
need for an intermediate FIFO. The input uses `in_event.valid && ready`; the
output `out_event.valid` is a one-cycle pulse with no output backpressure.
Consumers must accept every output pulse. `busy` is the inverse of `ready`.
The wrapper forwards graph edge data and graph input features with the matching
Conv1 output and asserts in simulation if the Conv1 receiver is busy when a
graph output arrives.

The test `HW/tb/tb_tiny_graph_conv1.sv` compares output events, graph edges,
graph feature pairs and all eight output channels to independent generated
references. It also checks the one-outstanding-event protocol. XSim 2025.2:

| Dataset | Samples | Events | Edges | Output features | Checks | Numeric errors | Protocol errors |
|---|---:|---:|---:|---:|---:|---:|---:|
| Directed | 5 | 32 | 220 | 256 | 352 | 0 | 0 |
| Random | 20 | 4671 | 19427 | 37368 | 51381 | 0 | 0 |
| SHD 0 | 1 | 11273 | 159422 | 90184 | 124003 | 0 | 0 |
| SHD 1 | 1 | 9386 | 136625 | 75088 | 103246 | 0 | 0 |
| SHD 2 | 1 | 10424 | 138353 | 83392 | 114664 | 0 | 0 |
| Total | 28 | 35786 | 454047 | 286288 | 393646 | 0 | 0 |

The directed stimuli include 21 neighbours plus self-loop, same-channel
replacement, channels 0 and 699, temporal boundaries, and sample transitions.
The separate standalone Conv1 directed test passed 261 checks on 29 events,
including full-range input features. Its active/idle reset and handshake test
passed 13 checks. Earlier standalone MAC and Conv1 passing results remain as
reported below. Directed data are generated by
`SW/generate_tiny_integrated_directed.py` followed by
`SW/generate_tiny_conv1_random_reference.py`, using the project's C++ graph
generator and the checkpoint-derived integer reference.

All integrated test runs measured 116 cycles input-to-output latency and an
average interval of 117 cycles between accepted events. At a hypothetical
100 MHz, that is approximately 854701 events/s; it is a behavioral cycle-rate
calculation, not a demonstrated FPGA clock frequency or timing closure.
The testbench sends a new event as soon as ready is observed. It does not test
an output-ready interface (there is none) or reset during an integrated
transaction. Standalone Conv1 reset was tested separately.

Example command from `HW/verification/tiny_conv1_work/integrated`, after
compiling the RTL and testbench as shown in `xvlog.log`/`xelab.log`:

```
xsim integrated_directed -runall -testplusarg DIR=../integrated_directed -testplusarg N=32 -log directed.log
```

The output snapshots and logs for all sample runs are in `integrated/`.

### Vivado GUI setup

Open the existing `VIVADO/Tiny_Graph_Verification/Tiny_Graph_Verification.xpr`
in Vivado 2025.2. In its Tcl console run:

```
set root /home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main
source $root/HW/verification/tiny_conv1_work/vivado_add_integration.tcl
run all
```

The script adds missing RTL/testbench files, sets the simulation top, supplies
the absolute weight-memory path and sample-0 reference plusargs, and launches
behavioral simulation. It was tested in Vivado against a `save_project_as`
copy of the existing project; sample 0 passed 124003 checks. Vivado may open
old waveform configurations and warn that their old testbench signals are
absent; create a new waveform view for `tb_tiny_graph_conv1`. Inspect `clk`,
`reset`, `in_event`, `ready`, `busy`, `out_event`, `out_edges`,
`out_t_feature`, `out_f_feature`, `out_features`, and under `dut` inspect
`graph_event`, `graph_edges`, `graph_ready`, `conv_ready`, `outstanding`,
`conv1.state`, `conv1.slot`, and `conv1.maxima`. Large testbench reference
arrays need not be added to the waveform. Close and relaunch simulation after
changing dataset plusargs; the script defaults to sample 0.

### Synthesis status and system memory

The previous out-of-context synthesis did not complete. The kernel journal at
2026-12-21 13:39:12 reports a global out-of-memory kill of Vivado PID 209599;
its log ends at technology mapping. The earlier log listed preliminary
distributed RAM mappings for the graph time context and two 700x16 Conv1
context memories; these are not final utilization numbers. On resumption the
machine showed about 4.4 GiB available RAM and essentially full 8 GiB swap.
Synthesis was deferred to avoid another OOM. There is no completed utilization,
DRC, latch, or timing report and no timing-closure claim. The log did reach RTL
elaboration and inferred preliminary DSP and RAM structures, but that does not
establish synthesis success.

## Earlier fixed-point implementation update (historical)

`HW/src/convolution_tiny_conv1.sv` implements 21 neighbour slots and a separate
self-loop using per-channel 16-bit feature context, eight parallel instances of
`vector_multiplication_tiny`, max aggregation with floor 123, and context clear
on `is_last`. The input accepts a valid event only while `ready` is high; the
output is a one-cycle valid pulse and has no output backpressure. Context is
assumed consistent with the verified graph edges. Simulated transaction time
is approximately 46 cycles; this is not a synthesis or timing result. Weight
memory path is a module parameter. Position quantization uses rational
nearest-even division by `20000*65537` for time and `200*65537` for channel,
with numerators multiplied by 2^32, clamped to 16 bits. MAC uses a signed
64-bit accumulator, 96-bit product, Q32 nearest-even, output clamp to 0..255,
and max with 123. There is no sample-specific correction.

From `SW/`, `../.gcnn-audio-env/bin/python tiny_conv1_integer_reference.py 0 1 2`
generated integer and PyTorch outputs separately, with these final-output
differences (integer minus PyTorch):

| SHD sample | Nodes | integer vs PyTorch: -1 | equal | +1 | max abs |
|---|---:|---:|---:|---:|---:|
| 0 | 11273 | 1 | 90182 | 1 | 1 |
| 1 | 9386 | 1 | 75085 | 2 | 1 |
| 2 | 10424 | 1 | 83388 | 3 | 1 |

Using the unchanged downstream model, the original and integer Conv1 both
produce predictions 9, 13 and 13 for samples 0, 1 and 2 respectively (labels
10, 11 and 7). This is a three-sample prediction comparison, not an accuracy
measurement.

The integer reference models exact rational position transforms as well as the
integer MAC. For sample 0 its event, edge, and feature words match the verified
SHD graph memories numerically. `SW/generate_tiny_conv1_random_reference.py`
independently replays 20 random samples using the checkpoint.

`SW/diagnose_tiny_conv1_fidelity.py` reports the previously identified message:
input `[18779,32768,6799,0]`, centered weights `[2344,-13277,-18549,-9966]`,
bias 1295502976, exact accumulator 778345565, PyTorch float32 accumulator
778345600, exact Q32 scaled value 41.499998044455 and PyTorch float32 scaled
value 41.5. Nearest-even gives 41 and 42, respectively; adding 123 gives 164
and 165. Both floating accumulation and scaling incur float32 rounding; this
particular observed discrepancy is a boundary crossing caused by those
roundings, not a shown RTL integer arithmetic error. Converting the exact
accumulator to float32 before scaling differs from PyTorch on three message
values in sample 0, so the full difference is not universally captured by a
single final float conversion.

XSim commands, from `HW/verification/tiny_conv1_work/sim` with `TMPDIR` set to
the absolute path of `HW/verification/tiny_conv1_work/tmp`:

```
xvlog -sv ../../../src/mnist_pkg.sv ../../../src/vector_multiplication_tiny.sv ../../../src/convolution_tiny_conv1.sv ../../../tb/tb_convolution_tiny_conv1.sv
xelab tb_convolution_tiny_conv1 -s conv1
xsim conv1 -runall -testplusarg DIR=../sample_0 -testplusarg N=11273
xsim conv1 -runall -testplusarg DIR=../sample_1 -testplusarg N=9386
xsim conv1 -runall -testplusarg DIR=../sample_2 -testplusarg N=10424
xsim conv1 -runall -testplusarg DIR=../random -testplusarg N=4671
```

Results: sample 0 101457 checks; sample 1 84474; sample 2 93816; random 42039
across 20 samples; all zero errors. Each check includes event/edge forwarding
or one output channel. These are standalone Conv1 tests supplied with graph
reference outputs, not a graph-generator-to-Conv1 integrated simulation.
The graph generator regressions passed: directed 182 checks, random 126120
checks, SHD 304374 checks, all zero errors. `graph_directed/run.tcl` and
`graph_random/run.tcl` limit simulation because their original testbenches do
not call `$finish`; the SHD simulation uses `-runall`.

`HW/tb/tb_tiny_mac_boundaries.sv` passed five XSim checks: zero, positive and
negative halfway ties, and upper and lower saturation. Compile it with the MAC
using `xvlog -sv`, elaborate `tb_tiny_mac_boundaries`, then run with XSim
`-runall` as in `boundaries/xsim.log`.

Limitations at the time of that update: dedicated directed Conv1 boundary and reset tests,
more extensive signed/rounding/saturation MAC boundary tests, integrated streaming
simulation, actual synthesis/resource/timing validation and prediction or
accuracy impact assessment have not been completed. The current SHD vectors
exercise same-channel replacement, neighbours and self-loops but do not by
themselves establish complete boundary coverage. Do not claim full Conv1
verification or FPGA timing closure on these results.

## Earlier investigation (historical)

## Status

At the time of this earlier investigation Conv1 RTL had not been implemented. The checkpoint-derived test
below demonstrates a mismatch between the existing integer MAC and the actual
trained software. Do not treat the existing 48 standalone MAC vectors as proof
of complete model equivalence. No verified graph generator RTL was changed.

## Checkpoint and numerical findings

The checkpoint `SW/checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt`
loads strictly into the configured Tiny model after creating the saved qlinear
modules. Epoch 20, global step 9180. Conv1 is in quantize mode; dimensions are
4 -> 8. Input, weight and output zero points are 0, 27166 and 123. Q32 input,
weight, output and requantization scales are respectively 65537, 916684,
261778656 and 229. The latter corresponds to 5.3318217396736145e-08.
`HW/mem_tiny/conv_1_weights.mem` has eight 96-bit words with four unsigned
16-bit weights and one signed 32-bit bias per output.

The software constructs `[source.x[0], source.x[1], relative_time,
relative_channel]` and quantizes all four inputs. For normalized positions,
relative time is `-50*(source.t-target.t)` and relative channel is
`3.5*((source.f-target.f)+1/7)`. It removes existing self-loops, inserts one
per node, applies qlinear and requantization to each message, clamps to 8 bits,
max-aggregates by target, then clamps at output zero point 123 for ReLU.
Unlike the integer RTL, qlinear executes floating-point operations, including
floating-point rounding. Position normalization and subtraction also occur in
float32, so exact integer formulas need independent validation.

Base convolution cannot be used unchanged: its default channel count,
precision, multiplier, zero points, weight layout assumptions and scheduling
are for the Base architecture; it also arranges array indices differently from
the source feature order in the trained layer. The source-feature context is
the latest prior event per channel, and must be updated after processing the
current event so an edge in slot 0 can use the previous event while the
self-loop uses current features. Context must be invalidated between samples.

## Real SHD checkpoint reference

Command from `SW/`:

```
../.gcnn-audio-env/bin/python diagnose_tiny_conv1_fidelity.py
```

For test sample 0: 11,273 nodes, 170,695 messages including self-loops,
1,365,560 output message values. With identical model-quantized inputs, an
exact integer MAC and Q32 ties-to-even requantization disagree with the model
on one message value. The mismatch survives aggregation: 1 of 90,184 outputs
differs. At message 63540, source 4030, target 4109, output channel 4, input is
`[18779, 32768, 6799, 0]`; exact integer accumulator is 778345565. Integer
result is 164 while the checkpoint model gives 165. Rounding the exact integer
accumulator to float32 before scaling does not reproduce the model either:
three message values differ over this sample. No expected value was adjusted.

`reference/shd_conv1_expected.mem` contains the trained model's eight output
bytes per node, channel 0 in the least significant byte. The companion
`reference/shd_conv1_integer_mac.mem` contains the comparison result, not the
expected values. These references use the actual preprocessing and model.

## XSim

Vivado 2025.2 was used. The default `/tmp` allocation was over quota; setting
`TMPDIR` to `HW/verification/tiny_conv1_work/tmp` allowed elaboration.

From `HW/verification/tiny_conv1_work/shd`, with symlinks to the existing SHD
reference memories:

```
xvlog -sv ../../../src/mnist_pkg.sv ../../../src/edges_gen_tiny.sv ../../../src/feature_gen_tiny.sv ../../../src/generate_graph_tiny.sv ../../../tb/tb_generate_graph_tiny_shd.sv
xelab tb_generate_graph_tiny_shd -s graph_shd
xsim graph_shd -runall
```

Result: 11,273 events, 159,422 edges, 304,374 checks, zero edge, feature or
protocol errors. Simulated latency 70 cycles. This is not timing closure.

From `HW/verification/tiny_conv1_work/mac`, with `TMPDIR` set as above:

```
xvlog -sv ../../../src/vector_multiplication_tiny.sv ../../../tb/tb_tiny_conv1_model_rounding.sv
xelab tb_tiny_conv1_model_rounding -s conv1_rounding
xsim conv1_rounding -runall
```

The self-checking test intentionally fails: expected 165, got 164. Some XSim
versions return a zero shell exit status after `$fatal`; inspect the log.

## Remaining implementation plan

1. Characterize PyTorch CPU float32 qlinear operation ordering and rounding,
   including the documented failing vector and additional boundary vectors;
   decide a synthesizable implementation that meets the actual equivalence
   requirement. Check positional quantization against actual normalized
   float32 positions over all legal timestamps and channels.
2. Implement a Tiny-specific ready/valid Conv1 with per-channel source feature
   storage, separate previous-same-channel and current self-loop handling,
   eight checkpoint weight rows, max aggregation, and ReLU. Clear context at
   sample boundaries and document throughput/backpressure.
3. Add directed and random self-checking tests, run the real-SHD outputs above,
   and rerun functional and random graph regressions. Diagnose all mismatches.
4. Assess resource use and timing separately; behavioral XSim is insufficient.

Only the SHD graph regression was rerun here; functional and random graph
regressions, complete Conv1 RTL, its self-checking testbench, and integrated
Conv1 SHD simulation remain outstanding.
