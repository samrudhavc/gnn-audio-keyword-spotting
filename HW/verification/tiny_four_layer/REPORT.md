# Tiny four-layer behavioral verification

The existing graph generator and Conv1 RTL remain unchanged. The user-approved
removal of `HW_GNN_ACCELERATOR` remains a separate working-tree change.

## Checkpoint and memory

`cd SW && ../.gcnn-audio-env/bin/python verify_tiny_checkpoint_all.py` loaded
the stored trained checkpoint without re-quantization, independently decoded
every existing FPGA memory row and compared 3064 weights/biases: zero errors.

| Layer | Input × output | Input ZP | Weight ZP | Output ZP | Q32 multiplier | Q32 input / weight / output scales |
|---|---|---:|---:|---:|---:|---|
| 1 | 4 × 8 | 0 | 27166 | 123 | 229 | 65537 / 916684 / 261778656 |
| 2 | 10 × 16 | 123 | 131 | 147 | 62865412 | 261778656 / 72761528 / 302987200 |
| 3 | 18 × 32 | 147 | 114 | 135 | 45890364 | 302987200 / 39883640 / 263328320 |
| 4 | 34 × 64 | 135 | 119 | 118 | 48936452 | 263328320 / 79158880 / 425956000 |

The checker also verifies that stored observer scales and multiplier `m`
match their stored Q32 values, and that stored weights and biases are integral.

Conv2--4 memories contain `input_features/8` 64-bit words of eight feature
weights per channel followed by one 64-bit word containing a signed 32-bit bias
and positional weights in bits 55:48 and 63:56. Input features precede the two
position features. Position quantization uses each checkpoint input scale and
zero point, nearest-even rounding and saturation. Message MAC subtracts input
and weight zero points, uses signed bias, and rounds Q32 to nearest-even before
output zero-point addition, saturation and max aggregation with the quantized
ReLU threshold. No sample-specific corrections are used.

`SW/tiny_four_layer_reference.py` constructs sources independently from graph
events/edge slots and uses the preceding integer layer outputs. Its PyTorch
comparison uses the unmodified model separately. On SHD samples 0, 1, 2 the
integer vs PyTorch final feature mismatches were 184, 198, 3248 respectively;
maximum absolute errors 2, 1, 4. Predictions agree on all three (9, 13, 13;
labels 10, 11, 7). These are not a test-set accuracy measurement. Differences
propagate through the model. Re-running each PyTorch layer on the same prior
integer-layer outputs gave **zero** differences in Conv2, Conv3 and Conv4 on
all three samples. Thus the observed final-output differences on these samples
originate in earlier Conv1 differences, not a newly observed later-layer
difference. This does not prove identical behavior on other data.

Error distributions below use integer minus PyTorch; omitted values are zero.

| Sample | Layer | Nonzero delta: count | Max absolute |
|---|---:|---|---:|
| 0 | 2 | -2:1, +1:3 | 2 |
| 0 | 3 | -1:10, +1:12 | 1 |
| 0 | 4 | -1:107, +1:76, +2:1 | 2 |
| 1 | 2 | -1:9, +2:1 | 2 |
| 1 | 3 | -1:5, +1:14, +2:1 | 2 |
| 1 | 4 | -1:83, +1:115 | 1 |
| 2 | 2 | -2:11, -1:51, +1:11 | 2 |
| 2 | 3 | -3:12, -2:5, -1:118, +1:225, +2:10 | 3 |
| 2 | 4 | -3:40, -2:164, -1:1239, +1:1486, +2:290, +3:27, +4:2 | 4 |

## XSim verification

`convolution_tiny_int8.sv` is an initial shared Conv2--4 module with per-channel
context, one output-channel calculation at a time, explicit self-loop, and
single-event ready/valid interface. `tiny_graph_conv2.sv` connects the verified
graph+Conv1 to Conv2 using one outstanding event. No physical timing or
synthesis result is claimed.

`tiny_graph_conv3.sv` and `tiny_graph_conv4.sv` extend the same one-outstanding
handshake through later layers. For the configured 8/16/32 input feature counts,
centered 8-bit features and weights are each at most 255 in magnitude. With at
most 34 products and a signed 32-bit bias, a 40-bit accumulator is sufficient;
the 72-bit product also covers multiplication by these Q32 multipliers. The
packing implementation assumes the input-feature count is a multiple of eight.
The positional divide/remainder and parallel feature products are combinational;
their post-synthesis cost and timing are not yet measured.

| Test | Events | Checks | Errors | Latency cycles min/max/avg |
|---|---:|---:|---:|---|
| Conv2 directed | 29 | 493 | 0 | 40/376/160.28 |
| Conv2 random | 4671 | 79407 | 0 | 40/312/106.55 |
| Conv2 SHD 0 | 11273 | 191641 | 0 | 40/376/266.27 |
| Conv2 idle/active reset | — | 1637 | 0 | — |
| Graph→Conv2 directed | 32 | 832 | 0 | 156/492/266.00 |
| Graph→Conv2 random | 4671 | 121446 | 0 | 156/428/222.55 |
| Graph→Conv2 SHD 0 | 11273 | 293098 | 0 | 156/492/382.27 |
| Conv3 directed | 29 | 957 | 0 | 56/728/296.55 |
| Conv3 random | 4671 | 154143 | 0 | 56/600/189.09 |
| Conv3 SHD 0 | 11273 | 372009 | 0 | 56/728/508.54 |
| Graph→Conv3 directed | 32 | 1888 | 0 | 212/1220/542.00 |
| Graph→Conv3 random | 4671 | 275589 | 0 | 212/1028/411.64 |
| Graph→Conv3 SHD 0 | 11273 | 665107 | 0 | 212/1220/890.81 |
| Conv3 idle/active reset | — | 1669 | 0 | — |
| Conv4 directed | 29 | 1885 | 0 | 88/1432/569.10 |
| Conv4 random | 4671 | 303615 | 0 | 88/1176/354.18 |
| Conv4 SHD 0 | 11273 | 732745 | 0 | 88/1432/993.08 |
| Conv4 idle/active reset | — | 1733 | 0 | — |
| Graph→Conv4 directed | 32 | 3973 | 0 | 300/2652/1070.00 |
| Graph→Conv4 random | 4671 | 579209 | 0 | 300/2204/765.82 |
| Graph→Conv4 SHD 0 | 11273 | 1397857 | 0 | 300/2652/1883.90 |
| Graph→Conv4 SHD 1 | 9386 | 1163869 | 0 | 300/2652/1930.30 |
| Graph→Conv4 SHD 2 | 10424 | 1292581 | 0 | 300/2652/1786.52 |
| Shared INT8 arithmetic | — | 21 | 0 | — |
| Graph→Conv4 reset, all five stages | — | 15660 | 0 | — |
| Graph→Conv4 held-valid input | 2 | 133 | 0 | — |
| Conv2/3/4 sample-boundary stale context | — | 19/35/67 | 0 | — |

The five complete-pipeline datasets represent 28 samples, 35,786 events,
454,047 graph edges, 2,290,304 final output values and 4,437,489 checks, with
zero numerical or protocol errors. The final testbench checks accepted-event
counts, each layer's output count, ready/busy complementarity, and per-stage
receiver assertions on all five datasets.
The reset test exercises active graph generation and each of Conv1--Conv4;
the held-valid test checks two ordered accepted events while the input is held
valid during busy. The output has no ready signal and must always be consumed.

The directed throughput test measured acceptance intervals of 301--2653 cycles
(average 1092.23), and the randomized test measured 301--2205 (average 766.72).
SHD samples 0, 1 and 2 each measured 301--2653 cycles, with averages
1885.04, 1931.47 and 1787.67 cycles per accepted event respectively.
Latency depends on the number of connected neighbours. This
is a simulated cycle count, not a measured FPGA throughput. At the hypothetical
100 MHz clock and that directed-set average, the arithmetic rate would be about
91,556 events/s; timing closure at that clock is not established.

Commands: `SW/tiny_four_layer_reference.py` generates references. XSim was
compiled in `HW/verification/tiny_four_layer/sim2` with `xvlog -sv` on the
shared module/testbench, `xelab -mt off tb_tiny_int8 -s conv2_test`, then
`xsim conv2_test -runall -testplusarg BASE=../../tiny_conv1_work/<dataset>
-testplusarg REFS=../<dataset> -testplusarg N=<event_count>`. Conv3 uses
`xelab -mt off -generic_top LAYER=3 -generic_top
WEIGHTS_PATH=../../../mem_tiny/conv_3_weights.mem tb_tiny_int8 -s conv3_test`.
Simulation runs outside the sandbox because XSim failed to initialize in it.
`bash HW/verification/tiny_four_layer/run_graph_conv4.sh integrated_directed`
rebuilds the complete test using `xelab -mt off`, runs XSim and checks its
success line even if XSim returns zero after a fatal. Dataset arguments include
`random` and `sample_0`, `sample_1`, `sample_2`.

To regenerate the references and PyTorch comparisons from the repository root:

```
cd SW
../.gcnn-audio-env/bin/python verify_tiny_checkpoint_all.py
../.gcnn-audio-env/bin/python tiny_four_layer_reference.py directed random integrated_directed sample_0 sample_1 sample_2
```

These commands require the existing processed SHD dataset and the project's
compiled C++ edge generator; they do not retrain or re-quantize the checkpoint.
The earlier Conv1 report records its approximately 46-cycle standalone engine;
the table above records Conv2--4 separately.

## Vivado GUI

With `Tiny_Graph_Verification.xpr` open in Vivado 2025.2, use:

```
set root /home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main
set dataset integrated_directed
set event_count 32
source $root/HW/verification/tiny_four_layer/vivado_four_layer.tcl
run all
```

The script was validated in a temporary `save_project_as` copy, including
simulation: 3973 checks, zero numerical/protocol errors. The existing project
may load old waveform views and warn that unrelated signals are missing.
Create a new wave view with `clk`, `reset`, `in_event`, `ready`, `busy`,
`event1`, `event2`, `event3`, `out_event`, `f1`, `f2`, `f3`, `f4`, plus the
internal per-layer `slot`, `channel_index`, `state`, `ready` and `busy`.
Avoid adding the testbench reference arrays to the waveform database. The GUI
used Vivado's default `xelab --mt 8`; CLI regression uses `-mt off`.

## Limitations

No complete SHD test-set accuracy or prediction-agreement measurement was run;
the three examples above are not a meaningful accuracy estimate. Standalone
Conv2--4 directed, randomized, SHD 0, and reset tests passed; reset and held
valid were tested end-to-end, rather than exhaustively at every possible cycle.
The design implements only
graph and convolution stages; pooling and classification remain in software.
The new layers have not been synthesized, placed or routed; resource usage,
timing closure and physical throughput are unknown. The previous Conv1-only
OOC report does not establish timing for this larger design. The user-requested
separate commit groups are listed in `COMMIT_CANDIDATES.md`; no four-layer
implementation commit has been created.
