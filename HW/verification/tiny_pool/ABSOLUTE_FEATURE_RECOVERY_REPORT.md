# Tiny absolute graph-feature recovery

Date: 2026-12-27
Repository: `fedora_hw_dev`, baseline `bf61de3`
Checkpoint: `best_model_tiny_quantized.ckpt`, SHA256
`944c4e7319411d8d687dd57ff41a99f33e90ecdac4ea39928f29a725e88e60e7`

## Result

The accuracy regression came from using the newer relative node features with
checkpoints trained on historical absolute node features. The historical
implementation from commit `53279b9` was restored as an opt-in software backend.
Using its absolute node features, the unchanged float, calibrated, and saved
quantized checkpoints recover 87.8975%, 88.3834%, and 88.2951% accuracy on all
2,264 SHD test samples, respectively. The quantized checkpoint is unchanged.

The graph topology is unchanged. For SHD samples 0, 1, and 2, the absolute
edge memories compare byte-for-byte equal to the prior verified graph memories.
Only the two graph-generator node-feature values differ between the absolute
and relative representations. Conv1 positional message features and all
Conv1–Conv4 arithmetic/weight memories remain unchanged.

For context, the previous relative-feature evaluation measured 9.4081% float,
7.0671% calibrated/saved-quantized, and 7.0230% integer-reference accuracy;
the prior quantized/hardware prediction agreement was 2,262/2,264. With the
absolute representation, the saved quantized accuracy is 88.2951%, and the
exact integer-reference prediction agreement is 2,264/2,264.

## Files added or modified

- Software selector/config and isolated historical extension:
  `SW/data/dataset.py`, `SW/data/edge_generator_absolute.cpp`,
  `SW/data/edge_generator_absolute.py`, and
  `SW/configs/digits_tiny_aug_absolute.yaml`.
- Evaluation/reference tools: `SW/evaluate_tiny_checkpoints_absolute.py`,
  `SW/evaluate_tiny_integer_shd.py`,
  `SW/analyze_tiny_absolute_quantization.py`,
  `SW/generate_tiny_absolute_references.py`, plus the config/path additions in
  `SW/tiny_four_layer_reference.py` and `SW/generate_tiny_pool_reference.py`.
- Isolated RTL path: `HW/src/feature_gen_tiny_absolute.sv`,
  `HW/src/generate_graph_tiny_absolute.sv`,
  `HW/src/tiny_graph_conv{1,2,3,4}_absolute.sv`, and
  `HW/src/tiny_graph_pool_absolute.sv`.
- New self-checking testbenches:
  `HW/tb/tb_feature_gen_tiny_absolute.sv`,
  `HW/tb/tb_tiny_graph_conv{1,2,3,4}_absolute.sv`,
  `HW/tb/tb_tiny_graph_pool_absolute.sv`, and
  `HW/tb/tb_tiny_graph_pool_absolute_flow_reset.sv`.
- Absolute reference fixtures are separated into
  `HW/verification/tiny_absolute_graph/`,
  `HW/verification/tiny_absolute_layers/`, and
  `HW/verification/tiny_absolute_pool/`. Evaluation summaries and this report
  are under `HW/verification/tiny_pool/`.

## Software evaluation

The historical backend is selected using
`configs/digits_tiny_aug_absolute.yaml` (`absolute_cpp_53279b9`). The default
configuration and active relative extension remain available and unchanged.
The historical source is built into a separate PyTorch extension under
`/tmp/tiny_edge_generator_absolute_53279b9`; the active `edge_generator`
extension is not replaced. The absolute extension used for reference output
generation is
`/tmp/tiny_edge_generator_absolute_53279b9/tiny_edge_generator_absolute_53279b9.so`,
SHA256 `06e534c62c62e471de2ba9c1ac0e6a6710780f5f28ebd732e96de379d95bdd71`.
The path and hash are also recorded in `tiny_absolute_graph/metadata.json`.

All three checkpoint evaluations use the same numeric processed sample IDs,
ordered labels, no training augmentation, and `model.eval()`. The model is
loaded with the configuration appropriate to the saved stage; the quantized
checkpoint is loaded directly and is not calibrated or requantized.

| Checkpoint | Correct | Accuracy | Mean cross-entropy | SHA256 |
|---|---:|---:|---:|---|
| Float, epoch 99 | 1,990 / 2,264 | 87.8975% | 0.39804875 | `a394cf54c273a23cdef1c83861090849a99ccd79c549bcfa75aa8372d94ecb5a` |
| Calibrated, epoch 19 | 2,001 / 2,264 | 88.3834% | 0.36988018 | `375ece2c766b10879c0bc98c548bbe36c7df57c3d1175cc948f2c6416ab3d2b4` |
| Saved quantized, epoch 20 | 1,999 / 2,264 | 88.2951% | 0.35930461 | `944c4e7319411d8d687dd57ff41a99f33e90ecdac4ea39928f29a725e88e60e7` |

The full matrices, class counts, logits, and sample predictions are preserved
in `absolute_checkpoint_evaluation.json`. The quantized model and the software
integer reference using exact integer neighbor sums and rational Q16 conversion
agree on all
2,264 predicted classes. Each is correct on 1,999 samples. They have 77
one-byte pooled-feature differences over 76 samples (maximum absolute byte
difference 1); the maximum logit difference is 0.3072701 and mean per-sample
maximum logit difference is 0.0025263. Integer-reference mean cross-entropy is
0.35923389. These are software results, not a claim that all 2,264 samples
were simulated in RTL.

## Graph feature and message arithmetic

For a target node, the historical graph generator visits eligible neighboring
channels in ascending channel order, using radius 100 and stride 10. It emits
the same directed edges as the relative generator and stores the most recent
event per channel. For the connected source nodes `S`:

```text
mean_t = std::round(sum(source_timestamp_us) / |S|)
mean_f = std::round(sum(source_channel) / |S|)
node_t = mean_t / 1,000,000
node_f = mean_f / 700
```

With no connected neighbors, both node features are zero. Current-event
context becomes the latest context only after its incoming neighbors are
selected. Conv1 still builds each message as the two absolute node features
from the source followed by the existing relative-time and relative-channel
message features. It still inserts one self-loop per node and performs the
existing max aggregation and quantized ReLU.

`feature_gen_tiny_absolute.sv` reconstructs each source coordinate from the
existing edge slots:

```text
source_t = current_t - edge_dt
source_f = current_f + slot_channel_offset
```

It accumulates timestamp in 25 bits (maximum 21,000,000), channel in 14 bits
(maximum 14,679), and neighbor count in 5 bits (maximum 21). The 20-bit mean
timestamp and 10-bit mean channel use positive nearest-integer rounding with
half ties upward, matching `std::round` for exact integer sums. Empty-neighbor
features are zero. Position-message construction and all convolution
quantization parameters are preserved.

The original C++ accumulation variables are `float`. For SHD sample 2, exact
integer sums produce seven timestamp means one microsecond below the historical
float-accumulator result. In samples 0–2 those means quantize to the same Q16
feature bytes. This is recorded as a remaining arithmetic corner requiring
full RTL simulation and further quantized impact measurement; no sample-specific
correction was added.

## Q16 conversion audit

The Conv1 input observer has zero point 0 and Q32 scale 65,537
(float32 scale `1.5259021893143654e-05`). The resource-conscious absolute RTL
uses nearest-even integer conversion:

```text
q = clamp(round_nearest_even(mean * 65,535 / denominator), 0, 65,535)
denominator = 1,000,000 for timestamp; 700 for channel
```

An exhaustive check covers every integer timestamp mean from 0 through
1,000,000 and every channel mean from 0 through 699. Float32 normalization
recovers every integer mean exactly. The rational RTL formula differs from
checkpoint PyTorch quantization at 1,304 of 1,000,001 timestamp values, always
by one code (`-1`: 651, `+1`: 653); it differs at zero channel values. These
are scale-boundary effects, not edge or node-order differences. The complete
SHD software integer evaluation with exact integer means and rational Q16 conversion retained
100% prediction agreement, the same accuracy, and the byte/logit deltas
reported above. The exhaustive boundary list remains in
`absolute_quantization_exhaustive.json`; no lookup or sample-specific correction
table is used.

On the three real SHD fixtures, the RTL rational input bytes differ from the
checkpoint PyTorch observer at 11, 2, and 13 node rows respectively, each by
one timestamp code. The channel code matches. The integer-mean vs historical
float-mean discrepancy appears on seven sample-2 timestamp means, but it does
not change any quantized feature byte on these three samples.

## Generated references

The separate `HW/verification/tiny_absolute_graph/` fixture set contains
directed, deterministic random, and three SHD samples. Each includes event,
edge, rational-feature, PyTorch-feature, and independent integer Conv1 words.
The full four-layer references are in `tiny_absolute_layers/`; pooled and
classifier references are in `tiny_absolute_pool/`. Reference generation
commands, run from `SW/`, are:

```bash
../.gcnn-audio-env/bin/python generate_tiny_absolute_references.py
../.gcnn-audio-env/bin/python tiny_four_layer_reference.py \
  --config configs/digits_tiny_aug_absolute.yaml \
  --base-dir ../HW/verification/tiny_absolute_graph \
  --output-dir ../HW/verification/tiny_absolute_layers \
  directed random sample_0 sample_1 sample_2
../.gcnn-audio-env/bin/python generate_tiny_pool_reference.py \
  --config configs/digits_tiny_aug_absolute.yaml \
  --base-dir ../HW/verification/tiny_absolute_graph \
  --conv-dir ../HW/verification/tiny_absolute_layers \
  --output-dir ../HW/verification/tiny_absolute_pool --skip-header \
  --datasets directed random sample_0 sample_1 sample_2
../.gcnn-audio-env/bin/python evaluate_tiny_integer_shd.py \
  --config configs/digits_tiny_aug_absolute.yaml \
  --graph-feature-quantization rtl_integer_mean \
  --progress ../HW/verification/tiny_pool/absolute_rtl_integer_mean_progress.json
```

Reference fixture totals are:

| Fixture | Samples | Events | Connected graph edges |
|---|---:|---:|---:|
| Directed | 5 | 32 | 220 |
| Random | 20 | 4,671 | 19,427 |
| SHD sample 0 | 1 | 11,273 | 159,422 |
| SHD sample 1 | 1 | 9,386 | 136,625 |
| SHD sample 2 | 1 | 10,424 | 138,353 |

Software four-layer references were computed for all fixture rows. On the
three SHD samples, they also record layer-by-layer differences from the
checkpoint float32 path. Integer Conv2/3/4 outputs are derived from the
preceding integer layer, not from PyTorch outputs. Pool references are
available for directed, random, and all three SHD samples.

The C host classifier was first checked against software-generated pooled
references (645 checks, zero errors). It has now also consumed the three
RTL-captured absolute pooled vectors. That RTL-to-C run passed 1,278
intermediate/prediction checks with zero errors. The RTL pooled bytes match
both the integer and PyTorch references exactly for these three samples.
Maximum C logit difference against either software reference is `7.6571e-6`.
Predictions are 10, 18, and 7 for labels 10, 11, and 7 respectively: the
three-sample accuracy is 2/3, while prediction agreement among RTL, integer,
and PyTorch references is 3/3.

## RTL and Vivado status

New isolated absolute-feature modules and wrappers were added alongside the
relative baseline. The four convolution layer implementations and the
checkpoint-derived memories were not edited. The absolute standalone feature
test covers no neighbors, 21 neighbors, source-channel endpoints, timestamp
range, quantization boundary, reset during processing, ready/busy, and event
metadata. The absolute graph-to-pool test compares Conv1–Conv4 outputs and
pooled vectors, checks events and metadata, and includes output backpressure.
`tb_tiny_graph_pool_absolute_flow_reset.sv` elaborates directed active-reset
checks during graph/convolution processing and pool division, plus a held
pooled result blocking the next sample until acknowledgment.

Vivado 2025.2 `xvlog` compiled the absolute feature, Conv1, Conv2, Conv3, Conv4,
graph-to-pool, and active-reset testbenches. `xelab -mt off` elaborated each
one, including the complete graph-to-pool and active-reset tops.
The feature compile has no warnings after correcting an out-of-range test
literal. The initial standalone command-line XSim failure is still distinct
from GUI-based project simulation: a minimal CLI smoke test and a Vivado batch
`launch_simulation` fail before testbench output, while the dedicated
`Tiny_Absolute_Verification` project runs successfully through Vivado GUI XSim.
The GUI directed integration result is:

```text
GRAPH_POOL events=32 samples=5 checks=2461 errors=0
pool_latency_min=65 max=65 avg=65.00
sample_latency_min=365 max=31592 avg=6918.40
total_cycles=34623 acceptance_interval_avg=1101.26
$finish called at 346260 ns
```

The same project’s randomized integration result is:

```text
GRAPH_POOL events=4671 samples=20 checks=305136 errors=0
pool_latency_min=65 max=65 avg=65.00
sample_latency_min=1982 max=675417 avg=179153.75
total_cycles=3583196 acceptance_interval_avg=767.01
$finish called at 35831990 ns
```

The first directed and randomized GUI runs used the original absolute
integration testbench and passed with zero errors. The testbench has since
been extended to compare Conv1, Conv2, Conv3, Conv4, and pooled values for
every event. Its directed and randomized reruns report:

```text
Directed: samples=5 events=32 graph_edges=220 checks=4445 errors=0
Random:   samples=20 events=4671 graph_edges=19427 checks=594738 errors=0
```

The standalone feature test passed 49 checks with zero errors. The updated
intermediate-layer integration also passed SHD sample 0:

```text
GRAPH_POOL events=11273 samples=1 checks=1431748 errors=0
pool_latency_min=65 max=65 avg=65.00
sample_latency_min=21248501 max=21248501 avg=21248501.00
total_cycles=21248508 acceptance_interval_avg=1885.04
$finish called at 212485110 ns
```

SHD sample 1 passed through the same integration:

```text
GRAPH_POOL events=9386 samples=1 checks=1192099 errors=0
pool_latency_min=65 max=65 avg=65.00
sample_latency_min=18127250 max=18127250 avg=18127250.00
total_cycles=18127257 acceptance_interval_avg=1931.47
$finish called at 181272600 ns
```

SHD sample 2 passed as well:

```text
GRAPH_POOL events=10424 samples=1 checks=1323925 errors=0
pool_latency_min=65 max=65 avg=65.00
sample_latency_min=18633224 max=18633224 avg=18633224.00
total_cycles=18633231 acceptance_interval_avg=1787.67
$finish called at 186332340 ns
```

The integration fixtures contain 35,786 events and 454,047 graph edges in
total. Across the updated directed, random, and three SHD runs, the graph to
pool testbench passed 4,546,955 checks with zero errors. The standalone feature
test adds 49 checks; flow/reset adds 148; the RTL-output host classifier adds
1,278. Total across these reported runs is 4,548,430 checks, zero errors.

The initial flow/reset attempt used a one-event stimulus with the pooled
reference for a 24-event directed sample and reported 406 reference mismatches.
This was a fixture-selection error in the test setup, not an RTL mismatch. The
wrapper now selects `directed_03`, whose graph, layer, and pool references all
describe one event. The corrected flow/reset run passed:

```text
ABSOLUTE_POOL_FLOW_RESET accepted=4 outputs=2 checks=148 errors=0
$finish called at 10660 ns
```

That test resets during convolution and pool division, then holds a completed
result while a new input is presented and verifies the held vector and
backpressure. No complete-RTL test-set accuracy is claimed. Existing
relative-feature reports and logs remain untouched.

### Runtime diagnosis on 2026-12-25

The failure was reproduced in `/tmp/tiny_xsim_clean` with only a 2-line
`smoke.sv`, after `xvlog` and `xelab -mt off` succeeded. It also reproduces
under a clean `env -i` environment after sourcing the Vivado settings script;
`VIRTUAL_ENV` and Python override variables are unset, and no Vivado/XSim
process was stale. `command -v` resolves all four tools to
`/opt/Xilinx/2025.2/Vivado/bin`. At the time of the reproduction, 10–11 GiB
RAM was available, 7.2 GiB swap was free, and `/tmp` had 7.7 GiB free. The
repository filesystem had 55 GiB free. Kernel journal inspection showed no
OOM or killed-process entry for the reproduction window.

An escalated `strace` (the sandbox initially denied ptrace) records the direct
CLI XSim process taking `SIGSEGV` and then `SIGABRT` while evaluating the
generated Tcl line; stderr reports `malloc(): invalid next size (unsorted)`.
The generated `hs_err_pid137338.log` is empty, so there is no usable
Java/native stack trace. This explains the direct CLI failure, not the working
GUI project path. `--R`, `--onerror quit`, and a clean environment reproduce
the same CLI Tcl exception. No Vivado or system packages were changed.

The integration GUI’s generated elaboration command contains exactly one
thread option, `xelab ... --mt off`. `vivado_absolute_recovery.tcl` now clears
`xsim.elaborate.xelab.more_options` and sets the dedicated
`xsim.elaborate.mt_level` property to `off`, avoiding duplicate elaboration
flags. It also removes the old relative waveform files from the active
simulation fileset (without deleting them) and selects the separate
`VIVADO/Tiny_Absolute_Verification/Tiny_Absolute_Graph_Pool.wcfg` configuration.

The first temporary-project launch exposed a missing `convolution_tiny_int8.sv`
source entry in the setup Tcl. That dependency was added. The final GUI runs
compile and elaborate with one `--mt off` option, run to `$finish`, and load
the new absolute waveform file without the prior relative-top missing-signal
warnings.

`vivado_absolute_recovery.tcl` was sourced against a temporary
`save_project_as` copy of `Tiny_Graph_Verification` at
`/tmp/tiny_absolute_gui_validation`. Vivado accepted the file additions,
compile order, top, four weight generics, and reference plusargs for directed,
random, each of samples 0–2, and flow/reset mode. The original project was not
saved or changed. The behavioral runs used separate temporary project copies.
Single-threaded elaboration is selected with `xsim.elaborate.mt_level = off`;
`xsim.elaborate.xelab.more_options` is cleared.

From the Vivado Tcl console with the existing project open:

```tcl
set root /home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main
set dataset directed
source $root/HW/verification/tiny_absolute_graph/vivado_absolute_recovery.tcl
restart
run all
```

The Tcl launches simulation when sourced. To run another dataset, close the
active snapshot, select the dataset, source the setup again, then run
`restart` and `run all`:

```tcl
close_sim
set test_mode dataset
set dataset random
source $root/HW/verification/tiny_absolute_graph/vivado_absolute_recovery.tcl
restart
run all

close_sim
set dataset sample_0
source $root/HW/verification/tiny_absolute_graph/vivado_absolute_recovery.tcl
restart
run all

close_sim
set dataset sample_1
source $root/HW/verification/tiny_absolute_graph/vivado_absolute_recovery.tcl
restart
run all

close_sim
set dataset sample_2
source $root/HW/verification/tiny_absolute_graph/vivado_absolute_recovery.tcl
restart
run all

close_sim
set test_mode flow_reset
source $root/HW/verification/tiny_absolute_graph/vivado_absolute_recovery.tcl
restart
run all
```

Dataset mode runs directed (32 events / 5 samples), random (4,671 events /
20 samples), or one of the three one-sample SHD fixtures. Flow/reset uses the
one-event `directed_03` references. Both testbenches have watchdogs and call
`$finish` on success. For optional RTL pooled-vector capture, set `rtl_out` to
a writable absolute path before sourcing in dataset mode; the testbench writes
one packed 512-bit vector per completed sample.

The project setup clears `xsim.elaborate.xelab.more_options` and sets
`xsim.elaborate.mt_level off`. GUI logs confirm the generated `xelab` command
contains one `--mt off`. `Tiny_Absolute_Graph_Pool.wcfg` is the dedicated
integration waveform configuration. `Tiny_Absolute_Layer_Debug.wcfg` adds
graph feature accumulator and layer valid/data signals. The legacy relative
waveform files remain on disk and are removed only from the active simulation
fileset by the setup Tcl.

Useful waveform signals:
`clk`, `reset`, `in_event`, `ready`, `busy`, `conv4_event`,
`conv4_features[0:63]`, `pooled_valid`, `pooled_ready`, `pooled_error`,
`pooled_features[0:63]`, plus `dut.graph_conv4.conv1_event`,
`dut.graph_conv4.conv2_event`, `dut.graph_conv4.conv3_event`, and the matching
`conv1_features`, `conv2_features`, `conv3_features`, and `conv4_features`.
For edge slots and absolute feature arithmetic, inspect
`dut.graph_conv4.first3.first2.graph_conv1.graph.u_edges_gen` and
`dut.graph_conv4.first3.first2.graph_conv1.graph.u_feature_gen` (including
`counter`, `num_edges`, `sum_t`, `sum_f`, `mean_t`, `mean_f`, `t_feature`, and
`f_feature`).

## Checkpoint and parameter preservation

The four convolution weight-memory SHA256 values remain:

```text
conv_1_weights.mem  97a4408eef2cd89f61a731dde14533833aca2c997016d8bf96357e3b7d1ffb69
conv_2_weights.mem  792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183
conv_3_weights.mem  85ab9b434580a09d1301d8b347891b4b790cdd5b5dcb4412e1b2918474e33506
conv_4_weights.mem  a9e404d30b0b72fd996befbf4b9c129888ce9050938b8237a27a6a948c7c62e9
FC1/FC2 parameters  7f0f83e4960af95e3d5c9db10b546a33c3d29d590985dcc0c6794ab856200993
```

The trained checkpoints, all four weight memories, FC classifier parameters,
relative-feature RTL, and previous relative-reference directories were not
modified by this recovery. No synthesis, retraining, commit, push, or board
deployment was performed.

## Remaining work

1. The direct edge-slot scoreboard now passes across directed, randomized,
   and all three SHD fixtures; its detailed totals are below.
2. Keep the intentional `HW_GNN_ACCELERATOR` deletions separate from this work.
3. Synthesis, physical timing, and ZCU104 deployment remain unperformed.

## Repository audit and direct edge-slot scoreboard (2026-12-27)

The current checkout is on `fedora_hw_dev` at `bf61de3`; the recovery itself
has not been committed. The model, convolution memories, classifier parameter
hashes, source dependencies, fixture usage, and setup Tcl were audited. The
three source checkpoint hashes are the float
`a394cf54c273a23cdef1c83861090849a99ccd79c549bcfa75aa8372d94ecb5a`, calibrated
`375ece2c766b10879c0bc98c548bbe36c7df57c3d1175cc948f2c6416ab3d2b4`, and
quantized `944c4e7319411d8d687dd57ff41a99f33e90ecdac4ea39928f29a725e88e60e7`.
The four convolution-memory and FC-parameter hashes are listed above and were
rechecked. The checkpoint files, dataset, and Python environment are external
reproduction dependencies and are not proposed for staging.

The earlier graph-to-pool testbench directly checked layer outputs and pooled
vectors but did not compare every output edge word. Added
`tb_generate_graph_tiny_absolute_edges.sv` and an `edges` mode to
`vivado_absolute_recovery.tcl`. The scoreboard reads the same absolute graph
fixtures and compares each event, all 21 packed connectivity/timestamp slots,
both absolute feature words, one-cycle output behavior, ready/busy behavior,
connected-edge totals, and sample counts. Concatenated directed/random
fixtures include `is_last` boundaries, so stale context across samples is
checked against the expected edges. It does not change RTL.

The old stalled GUI/XSim processes were closed. Before launching the run,
available RAM was 8.6 GiB, swap had 4.9 GiB free, and `/tmp` had 5.8 GiB free.
One Vivado 2025.2 GUI process ran the following datasets sequentially, closing
each simulation before configuring the next:

| Fixture | Samples | Events | Connected edges | 21-slot checks | Feature checks | Total checks | Errors | Latency |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Directed | 5 | 32 | 220 | 672 | 64 | 866 | 0 | 70 cycles |
| Random | 20 | 4,671 | 19,427 | 98,091 | 9,342 | 126,119 | 0 | 70 cycles |
| SHD sample 0 | 1 | 11,273 | 159,422 | 236,733 | 22,546 | 304,373 | 0 | 70 cycles |
| SHD sample 1 | 1 | 9,386 | 136,625 | 197,106 | 18,772 | 253,424 | 0 | 70 cycles |
| SHD sample 2 | 1 | 10,424 | 138,353 | 218,904 | 20,848 | 281,450 | 0 | 70 cycles |
| **Total** | **28** | **35,786** | **454,047** | **751,506** | **71,572** | **966,232** | **0** | **70 cycles** |

Combined with the already completed integrated graph-to-pool (4,546,955),
standalone feature (49), active reset/backpressure (148), and RTL-to-host
classifier (1,278) suites, cumulative verification is **5,514,662 checks,
zero errors**.

All runs called `$finish`. Every compared slot is the complete packed
connectivity flag and timestamp difference at its expected slot index; this
also checks the channel-slot mapping. Directed and random fixtures contain
multiple `is_last` boundaries without a global reset, so context clearing was
exercised between samples. Event forwarding/order, feature words, one-cycle
valid recovery, and ready/busy acceptance were checked for each event.

The GUI run log is `/tmp/run_tiny_absolute_edge_scoreboard.log`; it is a
temporary simulator log and is not a commit candidate. Direct standalone
CLI/batch runtime remains unavailable because of the native simulator failure
documented earlier; GUI project simulation is confirmed working.

The setup Tcl resolves the repository root from its own location, and the
absolute extension build path is overrideable with `TINYGNN_ABS_BUILD_DIR`.
Vivado WCFG files retain the current checkout path in their generated top
scope; recreate them after moving the checkout. A fresh software reference
run also requires the checkpoint files, SHD processed dataset, existing
`.gcnn-audio-env`, and a C++ toolchain. A clean Vivado run requires the tracked
existing Tiny graph project and baseline RTL/weight memories.
