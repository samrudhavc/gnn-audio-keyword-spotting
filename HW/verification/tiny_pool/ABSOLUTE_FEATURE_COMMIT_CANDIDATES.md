# Tiny absolute-feature recovery: proposed commit contents

No files are staged. Branch is `fedora_hw_dev`, HEAD is `bf61de3`.
The prior relative-feature baseline and intentional `HW_GNN_ACCELERATOR`
deletions stay separate. The edge scoreboard passed the full requested GUI
XSim matrix with zero errors. This is a proposed candidate list only; do not
stage or commit before approval.

Suggested commit: `Recover Tiny absolute graph features and verify full GNN RTL pipeline`

Suggested tag after approval: `tiny-absolute-rtl-verified-v1`

## Proposed exact file list

### Project instructions and ignore rules

- `.gitignore`
- `AGENTS.md`

### Software absolute-feature selection, references, and evaluation

- `SW/configs/digits_tiny_aug_absolute.yaml`
- `SW/data/dataset.py`
- `SW/data/edge_generator_absolute.cpp`
- `SW/data/edge_generator_absolute.py`
- `SW/analyze_tiny_absolute_quantization.py`
- `SW/evaluate_tiny_checkpoints_absolute.py`
- `SW/evaluate_tiny_integer_shd.py`
- `SW/generate_tiny_absolute_references.py`
- `SW/generate_tiny_pool_reference.py`
- `SW/tiny_four_layer_reference.py`
- `SW/verify_tiny_absolute_rtl_classifier.py`
- `SW/verify_tiny_classifier_host.py`
- `SW/ps_classifier/tiny_classifier.c`
- `SW/ps_classifier/tiny_classifier.h`
- `SW/ps_classifier/tiny_classifier_host.c`
- `SW/ps_classifier/tiny_classifier_params.h`

`SW/tiny_conv1_integer_reference.py`, the model sources, graph package,
existing relative RTL, and the four weight memories are already tracked in the
baseline and are dependencies, not duplicate candidate files.

### Absolute-feature RTL and self-checking testbenches

- `HW/src/feature_gen_tiny_absolute.sv`
- `HW/src/generate_graph_tiny_absolute.sv`
- `HW/src/tiny_graph_conv1_absolute.sv`
- `HW/src/tiny_graph_conv2_absolute.sv`
- `HW/src/tiny_graph_conv3_absolute.sv`
- `HW/src/tiny_graph_conv4_absolute.sv`
- `HW/src/tiny_graph_pool_absolute.sv`
- `HW/src/tiny_mean_pool.sv`
- `HW/tb/tb_feature_gen_tiny_absolute.sv`
- `HW/tb/tb_generate_graph_tiny_absolute_edges.sv`
- `HW/tb/tb_tiny_graph_conv1_absolute.sv`
- `HW/tb/tb_tiny_graph_conv2_absolute.sv`
- `HW/tb/tb_tiny_graph_conv3_absolute.sv`
- `HW/tb/tb_tiny_graph_conv4_absolute.sv`
- `HW/tb/tb_tiny_graph_pool_absolute.sv`
- `HW/tb/tb_tiny_graph_pool_absolute_flow_reset.sv`

`HW/src/convolution_tiny_int8.sv` is already tracked and required by the
absolute convolution wrappers. Existing `edges_gen_tiny.sv` is reused
unchanged.

### Vivado setup and waveform files

- `HW/verification/tiny_absolute_graph/vivado_absolute_recovery.tcl`
- `VIVADO/Tiny_Absolute_Verification/Tiny_Absolute_Graph_Pool.wcfg`
- `VIVADO/Tiny_Absolute_Verification/Tiny_Absolute_Layer_Debug.wcfg`

The Tcl derives repository paths from its own location. The WCFG files were
saved by Vivado with this checkout's absolute repository path in the generic
top name; recreate the waveform configurations if the checkout moves.
Do not add the generated `.xpr`, `.sim`, `.cache`, WDB, journal, or log files.

### Verification reports and compact reference outputs

- `HW/verification/tiny_pool/ABSOLUTE_FEATURE_RECOVERY_REPORT.md`
- `HW/verification/tiny_pool/ABSOLUTE_FEATURE_COMMIT_CANDIDATES.md`
- `HW/verification/tiny_pool/absolute_checkpoint_evaluation.json`
- `HW/verification/tiny_pool/absolute_integer_shd_progress.json`
- `HW/verification/tiny_pool/absolute_quantization_exhaustive.json`
- `HW/verification/tiny_pool/absolute_rational_integer_progress.json`
- `HW/verification/tiny_pool/absolute_rtl_integer_mean_progress.json`
- `HW/verification/tiny_pool/absolute_rtl_host_classifier.json`
- `HW/verification/tiny_pool/rtl_output_reference/sample_0.mem`
- `HW/verification/tiny_pool/rtl_output_reference/sample_1.mem`
- `HW/verification/tiny_pool/rtl_output_reference/sample_2.mem`
- `HW/verification/tiny_absolute_graph/metadata.json`
- `HW/verification/tiny_absolute_pool/classifier_reference.json`

### Required directed, random, SHD, and reset fixtures

Exact fixture paths proposed for staging:

- `HW/verification/tiny_absolute_graph/directed/edges.mem`
- `HW/verification/tiny_absolute_graph/directed/events.mem`
- `HW/verification/tiny_absolute_graph/directed/features.mem`
- `HW/verification/tiny_absolute_graph/directed/features_historical.mem`
- `HW/verification/tiny_absolute_graph/directed/features_pytorch.mem`
- `HW/verification/tiny_absolute_graph/directed/integer.mem`
- `HW/verification/tiny_absolute_layers/directed/conv2.mem`
- `HW/verification/tiny_absolute_layers/directed/conv3.mem`
- `HW/verification/tiny_absolute_layers/directed/conv4.mem`
- `HW/verification/tiny_absolute_pool/directed/pooled.mem`
- `HW/verification/tiny_absolute_graph/random/edges.mem`
- `HW/verification/tiny_absolute_graph/random/events.mem`
- `HW/verification/tiny_absolute_graph/random/features.mem`
- `HW/verification/tiny_absolute_graph/random/features_historical.mem`
- `HW/verification/tiny_absolute_graph/random/features_pytorch.mem`
- `HW/verification/tiny_absolute_graph/random/integer.mem`
- `HW/verification/tiny_absolute_layers/random/conv2.mem`
- `HW/verification/tiny_absolute_layers/random/conv3.mem`
- `HW/verification/tiny_absolute_layers/random/conv4.mem`
- `HW/verification/tiny_absolute_pool/random/pooled.mem`
- `HW/verification/tiny_absolute_graph/sample_0/edges.mem`
- `HW/verification/tiny_absolute_graph/sample_0/events.mem`
- `HW/verification/tiny_absolute_graph/sample_0/features.mem`
- `HW/verification/tiny_absolute_graph/sample_0/features_historical.mem`
- `HW/verification/tiny_absolute_graph/sample_0/features_pytorch.mem`
- `HW/verification/tiny_absolute_graph/sample_0/integer.mem`
- `HW/verification/tiny_absolute_layers/sample_0/conv2.mem`
- `HW/verification/tiny_absolute_layers/sample_0/conv3.mem`
- `HW/verification/tiny_absolute_layers/sample_0/conv4.mem`
- `HW/verification/tiny_absolute_pool/sample_0/pooled.mem`
- `HW/verification/tiny_absolute_graph/sample_1/edges.mem`
- `HW/verification/tiny_absolute_graph/sample_1/events.mem`
- `HW/verification/tiny_absolute_graph/sample_1/features.mem`
- `HW/verification/tiny_absolute_graph/sample_1/features_historical.mem`
- `HW/verification/tiny_absolute_graph/sample_1/features_pytorch.mem`
- `HW/verification/tiny_absolute_graph/sample_1/integer.mem`
- `HW/verification/tiny_absolute_layers/sample_1/conv2.mem`
- `HW/verification/tiny_absolute_layers/sample_1/conv3.mem`
- `HW/verification/tiny_absolute_layers/sample_1/conv4.mem`
- `HW/verification/tiny_absolute_pool/sample_1/pooled.mem`
- `HW/verification/tiny_absolute_graph/sample_2/edges.mem`
- `HW/verification/tiny_absolute_graph/sample_2/events.mem`
- `HW/verification/tiny_absolute_graph/sample_2/features.mem`
- `HW/verification/tiny_absolute_graph/sample_2/features_historical.mem`
- `HW/verification/tiny_absolute_graph/sample_2/features_pytorch.mem`
- `HW/verification/tiny_absolute_graph/sample_2/integer.mem`
- `HW/verification/tiny_absolute_layers/sample_2/conv2.mem`
- `HW/verification/tiny_absolute_layers/sample_2/conv3.mem`
- `HW/verification/tiny_absolute_layers/sample_2/conv4.mem`
- `HW/verification/tiny_absolute_pool/sample_2/pooled.mem`
- `HW/verification/tiny_absolute_graph/directed_03/edges.mem`
- `HW/verification/tiny_absolute_graph/directed_03/events.mem`
- `HW/verification/tiny_absolute_graph/directed_03/features.mem`
- `HW/verification/tiny_absolute_graph/directed_03/features_historical.mem`
- `HW/verification/tiny_absolute_graph/directed_03/features_pytorch.mem`
- `HW/verification/tiny_absolute_graph/directed_03/integer.mem`
- `HW/verification/tiny_absolute_layers/directed_03/conv2.mem`
- `HW/verification/tiny_absolute_layers/directed_03/conv3.mem`
- `HW/verification/tiny_absolute_layers/directed_03/conv4.mem`
- `HW/verification/tiny_absolute_pool/directed_03/pooled.mem`

Exclude all other generated contents: `sim_*`, `xsim.dir`, waveform databases, logs, journals, temporary project copies, crash logs, unrelated provenance experiments, extra checkpoint copies, datasets, and Python environments.

## Reproduction dependencies and portability notes

- The existing `VIVADO/Tiny_Graph_Verification/Tiny_Graph_Verification.xpr`,
  `HW/src/mnist_pkg.sv`, `HW/src/edges_gen_tiny.sv`,
  `HW/src/convolution_tiny_int8.sv`, and `HW/mem_tiny/conv_{1,2,3,4}_weights.mem`
  are tracked baseline dependencies. The setup Tcl adds the absolute modules,
  selects the top/generics, supplies fixture plusargs, and sets
  `xsim.elaborate.mt_level off` without duplicate `-mt` options.
- Python reference regeneration needs the existing `.gcnn-audio-env` with
  PyTorch, PyTorch Geometric, NumPy, and a C++ toolchain. Full model evaluation
  also needs the SHD processed dataset and the three source checkpoints; these
  are intentionally not staged as duplicate binaries. Their SHA256 values are
  in the recovery report.
The `edge_generator_absolute.py` module defaults its build cache to
`/tmp/tiny_edge_generator_absolute_53279b9`; it supports overriding the
location through `TINYGNN_ABS_BUILD_DIR`. The absolute path in generated
metadata records the machine that produced those references and is not a
runtime dependency.
- RTL GUI regressions use the existing GUI project. Direct CLI/batch XSim has
  the native runtime failure documented in the report.

## Verification status for this candidate

Confirmed software accuracies: float 87.8975%, calibrated 88.3834%, saved
quantized 88.2951%, hardware-aligned integer 88.2951%, with 2,264/2,264
prediction agreement. GUI graph-to-pool simulation passed 4,546,955 checks;
standalone feature passed 49; active reset/backpressure passed 148; actual
RTL pooled output through the host C classifier passed 1,278. All recorded
results had zero errors. These RTL runs cover directed, 20 randomized, and
three SHD samples, not the whole SHD test set.

The new edge scoreboard checks every one of 21 packed edge slots per event,
absolute feature words, event order, sample-boundary behavior, and readiness
against the existing fixtures. Sequential GUI runs passed directed (32 events,
220 edges, 866 checks), random (4,671 events, 19,427 edges, 126,119 checks),
SHD sample 0 (11,273 events, 159,422 edges, 304,373 checks), sample 1 (9,386
events, 136,625 edges, 253,424 checks), and sample 2 (10,424 events, 138,353
edges, 281,450 checks). Total: 35,786 events, 454,047 edges, 966,232 checks,
zero errors. Each run reached `$finish`; latency was 70 cycles for every
event. With the prior graph-to-pool, standalone feature, reset/backpressure,
and RTL-to-host classifier suites, cumulative verification is 5,514,662 checks
with zero errors. The full test-set accuracy remains a software result, not an
RTL simulation result.
