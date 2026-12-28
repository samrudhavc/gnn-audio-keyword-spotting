# BRAM-backed Tiny accelerator full functional regression

## Result

The live experimental cascade passed the directed, randomized, and three SHD
fixtures against both the unchanged golden cascade and the independent
absolute-feature integer reference. The separate flow/reset regression also
passed. No RTL arithmetic or trained parameters were changed.

| Fixture | Samples | Events accepted and completed at each stage, per cascade | Connected edges | Pooled outputs, per cascade | Testbench checks | Errors | Completion |
|---|---:|---:|---:|---:|---:|---:|---|
| Directed | 5 | 32 | 220 | 5 | 44,339 | 0 | `$finish` |
| Randomized | 20 | 4,671 | 19,427 | 20 | 4,771,394 | 0 | `$finish` |
| SHD sample 0 | 1 | 11,273 | 159,422 | 1 | 24,100,913 | 0 | `$finish` |
| SHD sample 1 | 1 | 9,386 | 136,625 | 1 | 20,502,251 | 0 | `$finish` |
| SHD sample 2 | 1 | 10,424 | 138,353 | 1 | 21,270,839 | 0 | `$finish` |
| **Total** | **28** | **35,786** | **454,047** | **28** | **70,689,736** | **0** | all normal |

The directed flow/reset regression is separate: 2,758 checks, zero errors.
It accepted five events, completed four through Conv4, accepted two pooled
results, and explicitly recorded one event aborted by active reset and one
pending pooled sample aborted by reset. It held valid while busy for 300
cycles. Across the full fixture matrix plus that regression, the check count
is 70,692,494, with zero errors.

## Numerical and transaction scoreboards

For each implementation independently, the expected integer-reference byte
comparisons were:

| Stage | Expected byte comparisons per cascade |
|---|---:|
| Conv1 | 286,288 |
| Conv2 | 572,576 |
| Conv3 | 1,145,152 |
| Conv4 | 2,290,304 |
| Mean-pool vectors | 1,792 |
| **Total per cascade** | **4,296,112** |

Both the golden and experimental cascades matched those references, giving
8,592,224 stage/output-byte observations against the independent reference.
Every event at Conv1–Conv4 was checked in sequence, including complete
metadata and the layer edge vector exposed by the testbench. The BRAM cascade
forwards and checks its edge vector at each layer; the golden cascade exposes
its final edge vector. Every pooled output byte was checked for both
cascades. Both pool error flags stayed clear. Every fixture reported the
expected accepted count, all four per-stage output counts, and expected pool
count. No output was missing, extra, or reordered. Golden and BRAM top-level
ready matched on every observed cycle (`ready_mismatch_cycles=0`).

The scoreboard compares each cascade to the same independent integer
reference and checks transaction ordering/metadata; it does not depend on
coincident output-valid pulses. No numerical mismatches or output-valid
skew were observed. The equal ready traces are an observed result for these
stimuli, not a general throughput guarantee.

## Latency and acceptance measurements

Latency is measured from the accepted input event to its corresponding stage
output. Values are min/max/average cycles. Golden and experimental values
were identical in all runs.

| Fixture | Conv1 | Conv2 | Conv3 | Conv4 | Final event to pool valid, avg | First sample event to pool valid, avg | Simulated cycles |
|---|---|---|---|---|---:|---:|---:|
| Directed | 115/115/115 | 155/491/265.00 | 211/1219/541.00 | 299/2651/1069.00 | 856.80 | not recorded | 34,623 |
| Randomized | 115/115/115 | 155/427/221.55 | 211/1027/410.64 | 299/2203/764.82 | 683.20 | 1,981–675,416; avg 179,152.75 | 3,583,162 |
| SHD sample 0 | 115/115/115 | 155/491/381.27 | 211/1219/889.81 | 299/2651/1882.90 | 364 | 21,248,500 | 21,248,512 |
| SHD sample 1 | 115/115/115 | 155/491/387.90 | 211/1219/909.70 | 299/2651/1929.30 | 364 | 18,127,249 | 18,127,261 |
| SHD sample 2 | 115/115/115 | 155/491/367.36 | 211/1219/848.08 | 299/2651/1785.52 | 364 | 18,633,223 | 18,633,235 |

The driver waits for ready and for stage completion between submitted events.
Its measured acceptance intervals (random: 301–2,205, avg 767 cycles;
SHD0: 301–2,653, avg 1,885.04; SHD1: avg 1,931.47; SHD2: avg 1,787.67)
are therefore stimulus-dependent and are **not** saturated hardware
throughput measurements. A saturation-style sustained-throughput experiment
has not been run. The flow/reset test covered the specified reset and held
valid behavior but is not a substitute for a separate throughput test.

## Actual BRAM pooled captures and host classifier

The experimental top wrote its actual pooled output transactions to
`actual_pooled/sample_{0,1,2}_bram_rtl.mem`. Each file contains the 64 output
bytes plus the fixture's terminating formatting newline. The host comparison
script checked the 64 pooled bytes per sample against both integer and
PyTorch absolute-feature references: zero byte differences in all three.
The host C FP32 classifier then checked dequantization, FC1, ReLU and FC2
logits against the references at tolerance `1e-4`: 1,470 scalar checks,
zero errors. Maximum absolute differences were:

| Quantity | Maximum absolute difference |
|---|---:|
| Dequantized features | 4.7668456e-9 |
| FC1 / ReLU | 2.8602905e-6 |
| FC2 logits | 7.6570312e-6 |

| SHD fixture | Label | C prediction | Prediction agrees with integer/PyTorch | Correct label |
|---|---:|---:|---|---|
| Sample 0 | 10 | 10 | yes | yes |
| Sample 1 | 11 | 18 | yes | no |
| Sample 2 | 7 | 7 | yes | yes |

These three predictions demonstrate agreement of the actual RTL pooled
vectors and host classifier. They are not a full-dataset hardware accuracy
measurement. The separate software evaluation remains 88.2951% for both the
saved quantized model and hardware-aligned integer reference over all 2,264
SHD test samples.

## Reproducibility and environment

The testbench and GUI scripts are in this directory. In an already-open
Vivado 2025.2 GUI, from the repository root Tcl console:

```tcl
set root [file normalize .]
set launch 0
source $root/HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/setup_integrated_gui.tcl
tiny_bram_configure_fixture random 4671 20 $root/HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/actual_pooled/random_bram_rtl.mem
launch_simulation -mode behavioral
run all
close_sim
```

For the three SHD fixtures, after random passes, source
`run_shd_resume_gui.tcl` in the Tcl console. It executes sample 0, 1, and 2
sequentially, captures separate logs, checks zero errors plus `$finish`, and
closes each simulation before continuing. The scripts configure
`xsim.elaborate.mt_level off`; they do not add a duplicate `--mt` option.
Simulation used the isolated experimental Vivado project and repository-local
temporary storage. The known standalone CLI/batch XSim native Tcl runtime
failure remains; this result used the working GUI-launched XSim path.

The first SHD0 attempt reached the old 20-million-cycle watchdog without
reporting a numerical mismatch. The watchdog was increased to 50 million
cycles for the long single-sample fixture; the successful run then completed
normally. The failed attempt is retained in `logs/vivado_full_regression.log`.
An initial host-check invocation referenced the older relative-feature
classifier fixture; the checker path was corrected to the absolute-feature
reference and the final 1,470-check run passed. Neither issue required RTL
changes.

XSim kernel peak memory was about 565 MiB. The Vivado GUI process peaked near
10.8 GiB in the largest SHD run; simulations were sequential. No synthesis,
implementation, timing closure, or FPGA deployment was performed or inferred.

## Source and parameter integrity

SHA-256 values checked against the golden baseline/current files:

| Artifact | SHA-256 |
|---|---|
| `HW/src/mnist_pkg.sv` | `f451147135a144259013796e53790e5e4b10585dc6ba4efbc5586c15fcc6a903` |
| `HW/src/edges_gen_tiny.sv` | `d60f3f2fc8419f5cfc4567f998496931e2efdc31b15513a585ae4aae0dcb54eb` |
| `HW/src/feature_gen_tiny_absolute.sv` | `54284dfcc2b6a4a2594a8fec1004c2067c06953f5246ba7e0a328f284182b5f9` |
| `HW/src/generate_graph_tiny_absolute.sv` | `d0a27bcca087976e66bdc8a47b594f8f686f2e5ff041546e06dbc007a92bae59` |
| `HW/src/convolution_tiny_conv1.sv` | `414d431114ff9655b4151fb31162c1b44567cef2b72f3ba244ed8200c8159e27` |
| `HW/src/convolution_tiny_int8.sv` | `b919abff07c94daacac85eddacbd8a984435ec58c6139cf2a294991ad3c16f81` |
| Golden Conv1 absolute wrapper | `3666c533ce6c6d43444f492af098fd32d89e4e29a2dbe25fb068a55c88e08955` |
| Golden Conv2 absolute wrapper | `a9cbc186dd8b13c56a7a976a5787e955624c3c808ee68bb010edaba6e33205a5` |
| Golden Conv3 absolute wrapper | `633370960bd64a50328d8a8104e37e6af7bcb7e3ab031c7352badaa06751ab15` |
| Golden Conv4 absolute wrapper | `b597d033d8fe4349b7bb5b7d92b39bdbfe530b2a044fd228575999c7b86c29d6` |
| `HW/src/tiny_mean_pool.sv` | `f3af633911597a015274ac82b23ea325ad591bbc8417cfcdbf827d88cddad37c` |
| `HW/src/tiny_graph_pool_absolute.sv` | `81bdd71bb2b370cbab483d6f42ecb09e8599aaba457ab382d1c63b4eae0f5387` |
| `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/tb_tiny_graph_pool_absolute_bram.sv` | `ee15968f88dae62e105d54d20ee0ac0ae0b75988e30ab5cfe848d885456939e8` |
| Experimental reset/flow testbench | `540a0bc7072c62f144debb3d486e6c7a1209203e56555a5bfacd953d74b6d90f` |
| Generalized BRAM context RTL | `b7a271f82b0bfc1eea5d2c566f897332a9cbb65cb3f76bca37a0760eae13368c` |
| Generalized BRAM INT8 RTL | `a587d8d15a22a685842d6b523396153bf8536bee1084ea40484c4cb9b83b8c7a` |
| Experimental integrated top | `61ed8b3112df8a6df7b87b4aa6d6cbbfc77ff020cc5e9d576fd59f2921f11cae` |
| Conv1 weights | `97a4408eef2cd89f61a731dde14533833aca2c997016d8bf96357e3b7d1ffb69` |
| Conv2 weights | `792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183` |
| Conv3 weights | `85ab9b434580a09d1301d8b347891b4b790cdd5b5dcb4412e1b2918474e33506` |
| Conv4 weights | `a9e404d30b0b72fd996befbf4b9c129888ce9050938b8237a27a6a948c7c62e9` |
| Float checkpoint | `a394cf54c273a23cdef1c83861090849a99ccd79c549bcfa75aa8372d94ecb5a` |
| Calibrated checkpoint | `375ece2c766b10879c0bc98c548bbe36c7df57c3d1175cc948f2c6416ab3d2b4` |
| Quantized checkpoint | `944c4e7319411d8d687dd57ff41a99f33e90ecdac4ea39928f29a725e88e60e7` |
| Host classifier parameters | `7f0f83e4960af95e3d5c9db10b546a33c3d29d590985dcc0c6794ab856200993` |

Actual experimental pooled capture hashes:

| Capture | SHA-256 |
|---|---|
| Sample 0 | `c6fd5a8ee3f7fa5b802dead4bfcd2f499a2aacc4d43a2718c2f347b72780f729` |
| Sample 1 | `c44d4a35727c9f0e374980d7592112427edeaa88839ad2b1c716d5d04d3c1078` |
| Sample 2 | `238c144d06dcfb3306fe7ed0bbcf96480621fc8b0652011eccdf56858183af0d` |

The working tree contains unrelated pre-existing changes, including the 13
intentional obsolete `HW_GNN_ACCELERATOR` deletions. No files were staged or
committed as part of this regression.
