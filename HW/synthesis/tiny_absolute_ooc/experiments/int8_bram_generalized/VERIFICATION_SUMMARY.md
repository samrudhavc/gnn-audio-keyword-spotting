# Generalized BRAM-backed Tiny INT8 convolution verification

## Scope and baseline preservation

This is an isolated experiment under `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/`. It generalizes the synchronous packed context store and BRAM-backed INT8 engine for Conv2, Conv3, and Conv4. The golden RTL and the previously verified `conv2_bram` experiment were not edited. No synthesis was run in this phase.

Golden baseline:

- Commit: `46c462ed1dfd25086ad23c46fab61f271ab4cd83`
- Tag: `tiny-absolute-rtl-verified-v1`
- Existing golden functional verification: 5,514,662 checks, zero errors.
- Existing isolated Conv2 BRAM synthesis reports remain under `../conv2_bram/results/synthesis/`.

The generalized engine retains the golden engine's message arithmetic, loop order, max aggregation, ReLU floor, and four-state event FSM. Context bytes are packed low-byte-first by input feature index. The context payload is not reset. A separate validity bitmap is synchronously cleared on reset and sample end. The synchronous registered context read is issued in `SELECT_EDGE`; its data is available during the first `CALCULATE` cycle. Self-loops use the current event feature word and bypass the context memory.

Relative position inputs retain the original integer-mean-independent Conv2–4 encoding: time uses `dt / 20000` and channel uses `(offset + 100) / 200`, quantized with the configured input Q32 scale and input zero point using nearest-even rounding. The self-loop uses the encoded `(0, 100)` position. Output aggregation remains maximum followed by the quantized ReLU floor at the configured output zero point.

## Layer configurations

All values below were taken from the three absolute Tiny wrappers and the shared engine parameters, and were elaborated in XSim with the matching weight file.

| Layer | Feature inputs | Message inputs including position | Outputs | Input/weight/output ZP | Input scale Q32 | Requant multiplier Q32 | Context | Weight stride / words |
|---|---:|---:|---:|---|---:|---:|---:|---:|
| Conv2 | 8 | 10 | 16 | 123 / 131 / 147 | 261778656 | 62865412 | 700 x 64 bits | 2 / 32 |
| Conv3 | 16 | 18 | 32 | 147 / 114 / 135 | 302987200 | 45890364 | 700 x 128 bits | 3 / 96 |
| Conv4 | 32 | 34 | 64 | 135 / 119 / 118 | 263328320 | 48936452 | 700 x 256 bits | 5 / 320 |

The context address is 10 bits for depth 700. The original 5-bit slot counter scans the 21 possible neighbors and then the explicit self-loop. The original signed 40-bit accumulator and signed 72-bit product/requantization intermediates are retained. Weight words remain 64 bits, with the original low-byte-first feature weights and packed bias/position weights. No arithmetic pipeline or quantization parameter was changed.

## Parameterized context memory results

The same self-checking testbench was run in the isolated Vivado GUI project for all three payload widths. Each test covers address 0 and 699, distinct byte patterns, full-word overwrite, one-cycle registered reads, read-first same-address read/write behavior, validity clearing, stale-payload rejection, and reset clearing of validity.

| Width | Depth | Checks | Errors | Result |
|---:|---:|---:|---:|---|
| 64 bits | 700 | 10 | 0 | Pass |
| 128 bits | 700 | 10 | 0 | Pass |
| 256 bits | 700 | 10 | 0 | Pass |

These are functional memory tests only. The 128-bit and 256-bit configurations were not synthesized in this phase.

## Conv2/Conv3/Conv4 fixture regressions

Each row compares all output event metadata and the complete forwarded 21-slot edge word between the original engine and generalized engine. Every output feature byte is compared separately to the original engine and the independent integer reference. The accepted and output transaction counts matched in every row. Ready/busy agreement and output-valid agreement were checked on every sampled clock cycle.

| Fixture | Samples | Events | Connected edges |
|---|---:|---:|---:|
| Directed | 5 | 32 | 220 |
| Randomized | 20 | 4,671 | 19,427 |
| SHD sample 0 | 1 | 11,273 | 159,422 |
| SHD sample 1 | 1 | 9,386 | 136,625 |
| SHD sample 2 | 1 | 10,424 | 138,353 |
| **Total** | **28** | **35,786** | **454,047** |

| Layer | Fixture | Samples | Events accepted/output | Feature bytes per comparison path | Checks | Errors | Latency min/max/avg (cycles) | Acceptance interval avg (cycles) | Run cycles |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Conv2 | Directed | 5 | 32 / 32 | 512 | 5,376 | 0 | 40 / 376 / 150.00 | 153.03 | 4,804 |
| Conv2 | Randomized | 20 | 4,671 / 4,671 | 74,736 | 581,750 | 0 | 40 / 312 / 106.55 | 106.53 | 497,676 |
| Conv2 | SHD 0 | 1 | 11,273 / 11,273 | 180,368 | 3,204,586 | 0 | 40 / 376 / 266.27 | 266.29 | 3,001,676 |
| Conv2 | SHD 1 | 1 | 9,386 / 9,386 | 150,176 | 2,730,388 | 0 | 40 / 376 / 272.90 | 272.92 | 2,561,444 |
| Conv2 | SHD 2 | 1 | 10,424 / 10,424 | 166,784 | 2,818,240 | 0 | 40 / 376 / 252.36 | 252.38 | 2,630,612 |
| Conv3 | Directed | 5 | 32 / 32 | 1,024 | 9,920 | 0 | 56 / 728 / 276.00 | 282.06 | 8,836 |
| Conv3 | Randomized | 20 | 4,671 / 4,671 | 149,472 | 1,042,054 | 0 | 56 / 600 / 189.09 | 189.06 | 883,244 |
| Conv3 | SHD 0 | 1 | 11,273 / 11,273 | 360,736 | 6,116,074 | 0 | 56 / 728 / 508.54 | 508.58 | 5,732,796 |
| Conv3 | SHD 1 | 1 | 9,386 / 9,386 | 300,352 | 5,216,740 | 0 | 56 / 728 / 521.80 | 521.85 | 4,897,620 |
| Conv3 | SHD 2 | 1 | 10,424 / 10,424 | 333,568 | 5,365,456 | 0 | 56 / 728 / 480.72 | 480.76 | 5,011,044 |
| Conv4 | Directed | 5 | 32 / 32 | 2,048 | 19,008 | 0 | 88 / 1,432 / 528.00 | 540.13 | 16,900 |
| Conv4 | Randomized | 20 | 4,671 / 4,671 | 298,944 | 1,962,662 | 0 | 88 / 1,176 / 354.18 | 354.13 | 1,654,380 |
| Conv4 | SHD 0 | 1 | 11,273 / 11,273 | 721,472 | 11,939,050 | 0 | 88 / 1,432 / 993.08 | 993.16 | 11,195,036 |
| Conv4 | SHD 1 | 1 | 9,386 / 9,386 | 600,704 | 10,189,444 | 0 | 88 / 1,432 / 1,019.60 | 1,019.70 | 9,569,972 |
| Conv4 | SHD 2 | 1 | 10,424 / 10,424 | 667,136 | 10,459,888 | 0 | 88 / 1,432 / 937.44 | 937.52 | 9,771,908 |

Across the 15 layer/fixture runs:

- 28 distinct dataset samples per layer and 35,786 events per layer.
- 107,358 accepted transactions and 107,358 completed outputs across all three layers.
- 4,008,032 output-byte comparisons against the original engine and 4,008,032 against the integer reference; both paths had zero differences.
- 107,358 event/edge metadata comparisons; zero differences.
- 61,660,636 testbench checks and zero errors.
- No output-valid skew was observed.
- The graph fixtures contain 454,047 connected edges in aggregate (same topology as the verified absolute graph fixtures).

The `checks` column includes cycle-level ready/busy and valid checks, event/edge metadata comparisons, and both byte comparison paths. `Feature bytes per comparison path` is the number of output bytes checked once against either comparator.

## Directed handshake, reset, and context regression

The separate Conv2 interface test compared the original and generalized engines cycle by cycle and exercised minimum/maximum channel addresses, idle reset, active reset, a held-valid input through the next ready cycle, sample-boundary validity clear, and a neighbor read directed at stale payload after validity clear. It explicitly counted the transaction aborted by active reset.

| Accepted | Completed | Reset-aborted | Checks | Errors | Original latency min/max/avg | Experimental latency min/max/avg | Acceptance interval avg |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 10 | 9 | 1 | 551 | 0 | 39 / 55 / 40.78 cycles | 39 / 55 / 40.78 cycles | 39.56 cycles |

The output-valid pulse streams matched cycle by cycle. Completed outputs were in acceptance order and the accepted/completed/aborted accounting balanced. Same-channel overwrite and all 21 neighbor slots are also exercised by the directed, randomized, and real SHD fixture streams; the memory-level overwrite is tested directly at both the first and final address.

## Aggregate result

| Suite | Checks | Errors |
|---|---:|---:|
| Parameterized memory tests, 3 widths | 30 | 0 |
| Conv2/Conv3/Conv4 fixture matrix | 61,660,636 | 0 |
| Directed handshake/reset regression | 551 | 0 |
| **Total in this experiment** | **61,661,217** | **0** |

This total is additional to, and does not replace, the existing 5,514,662-check golden functional baseline.

## Simulator execution and logs

Vivado 2025.2 GUI-launched XSim was the runtime that completed the tests. The direct CLI compile and elaboration succeeded, but direct CLI simulation reproduced `ERROR: unexpected exception when evaluating tcl command` before the testbench ran, including for a minimal context-memory test and a directed fixture. Those failures are saved under `logs/xsim_*.log`; they are runtime environment failures and are not counted as test results.

The isolated GUI startup and sequential matrix scripts are `setup_gui_project.tcl`, `run_gui_matrix.tcl`, and `launch_gui_matrix.tcl`. The complete Vivado console transcript and extracted result rows are preserved in `results/functional_gui/`. Vivado's automatic waveform setup warned that large testbench reference arrays exceed the waveform display limit; those arrays were not required for the checks. There were no functional RTL or reference changes during the run.

The GUI simulator process was closed after the matrix. There was one Vivado process at a time. No synthesis was run.

## Source and trained-parameter hashes

| Artifact | SHA-256 |
|---|---|
| Golden shared INT8 engine | `b919abff07c94daacac85eddacbd8a984435ec58c6139cf2a294991ad3c16f81` |
| Golden Conv2 wrapper | `a9cbc186dd8b13c56a7a976a5787e955624c3c808ee68bb010edaba6e33205a5` |
| Golden Conv3 wrapper | `633370960bd64a50328d8a8104e37e6af7bcb7e3ab031c7352badaa06751ab15` |
| Golden Conv4 wrapper | `b597d033d8fe4349b7bb5b7d92b39bdbfe530b2a044fd228575999c7b86c29d6` |
| Previously verified Conv2 BRAM engine | `fb7619f1afc5eee550d55c0e721ed04a50098684e7e0c69d8fdc8115588f3467` |
| Previously verified Conv2 context memory | `71b00bd7e88f498941fe9a692bbb90ffb46f73fe649356f2ad45d54f44638d09` |
| New generalized engine | `a587d8d15a22a685842d6b523396153bf8536bee1084ea40484c4cb9b83b8c7a` |
| New parameterized context memory | `b7a271f82b0bfc1eea5d2c566f897332a9cbb65cb3f76bca37a0760eae13368c` |
| Context memory testbench | `e0deb666d1fbcaf6838038b0ac07ad79233e06c21f614665de013f70b2a7affb` |
| Layer equivalence testbench | `f17cdc1a199996f4b4373354c93e768d0927cb28067259ba6fda972eed5078e6` |
| Handshake/reset testbench | `cbf04f9e3048536d9d7b88479ebbc1ecdd8ad45950fb42825a0e556afff20c69` |
| Conv1 weight memory | `97a4408eef2cd89f61a731dde14533833aca2c997016d8bf96357e3b7d1ffb69` |
| Conv2 weight memory | `792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183` |
| Conv3 weight memory | `85ab9b434580a09d1301d8b347891b4b790cdd5b5dcb4412e1b2918474e33506` |
| Conv4 weight memory | `a9e404d30b0b72fd996befbf4b9c129888ce9050938b8237a27a6a948c7c62e9` |
| Quantized checkpoint | `944c4e7319411d8d687dd57ff41a99f33e90ecdac4ea39928f29a725e88e60e7` |
| Host classifier parameter header | `7f0f83e4960af95e3d5c9db10b546a33c3d29d590985dcc0c6794ab856200993` |

## Functional limits and subsequent synthesis

This establishes functional equivalence for the listed fixtures and directed interface cases. Each layer was tested as a separate engine, using the verified software output from the preceding layer as its input; a cascaded, live Conv2-to-Conv3-to-Conv4 RTL stream was not built in this experiment. The subsequent isolated generalized OOC synthesis of Conv2, Conv3, and Conv4 is recorded in `SYNTHESIS_SUMMARY.md`. Their context payloads inferred BRAM, while all three failed the initial 10 ns setup estimate. This does not establish timing closure, full-test RTL execution, whole-accelerator resource use, or ZCU104 deployment. No optimization has been applied to the generalized RTL.
