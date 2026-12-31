# Tiny absolute OOC synthesis comparison

All results use Vivado 2025.2, part `xczu7ev-ffvc1156-2-e`, one synthesis
thread, and the 10 ns `clock_10ns.xdc` constraint. They are standalone
synthesis estimates, not placed-and-routed results.

| Module | LUTs | Logic LUTs | LUTRAM LUTs | FFs | BRAM36/18 | URAM | DSP | WNS (ns) | TNS (ns) | synth time | peak RSS (KiB) | status |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| `edges_gen_tiny` | 1602 | 1338 | 264 | 1513 | 0/0 | 0 | 0 | +7.500 | 0.000 | 67 s | 3617584 | completed, 0 errors |
| `feature_gen_tiny_absolute` | 1568 | 1568 | 0 | 861 | 0/0 | 0 | 2 | -8.131 | -53.357 | 82 s | 3814360 | completed, 0 synthesis errors |
| `generate_graph_tiny_absolute` | 2992 | 2728 | 264 | 2381 | 0/0 | 0 | 2 | -8.131 | -53.357 | 93 s | 3698408 | completed, 0 synthesis errors |
| `vector_multiplication_tiny` | 407 | 407 | 0 | 9 | 0/0 | 0 | 4 | +inf* | 0.000* | 50 s | 3726916 | completed, setup path unconstrained |
| `vector_multiplication_tiny` (I/O constrained) | 411 | 411 | 0 | 9 | 0/0 | 0 | 4 | +1.552 | 0.000 | 52 s | 3744924 | completed, 0 unconstrained endpoints |
| `convolution_tiny_conv1` | 6650 | 6210 | 440 | 1726 | 0/0 | 0 | 32 | -5.157 | -615.197 | 126 s | 3865948 | completed, 128 failing endpoints |
| `convolution_tiny_int8` (Conv2 profile) | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | incomplete | 5493808 | TCMalloc allocation failure during timing optimization; no final reports |
| `tiny_context_memory_bram` (isolated Conv2-sized prototype) | 937 | 937 | 0 | 701 | 2/0 | 0 | 0 | +8.621 | 0.000 | 56 s | 3768964 | completed prototype only; 700×64 RAM_SDP |
| `convolution_tiny_int8_bram` (experimental Conv2) | 4100 | 4100 | 0 | 1860 | 3/0 | 0 | 3 | -8.140 | -1908.137 | 93 s | 3777568 | completed, 256 failing endpoints, 0 synthesis errors |

All report sets and run metadata are in their named subdirectories. Both the
feature and integrated graph module fail the 10 ns synthesis estimate with
the same 13 failing endpoints and critical path.

For `vector_multiplication_tiny`, WNS is infinite because no constrained
register-to-register setup path exists; the input-to-register datapath has no
input-delay constraint. See its timing report and run metadata.
The constrained row uses explicit 2 ns input and 1 ns output maximum delays;
it is a separate experiment and does not replace the original clock-only row.

The `convolution_tiny_conv1` row uses the unchanged golden Conv1 weight
memory (SHA256 `97a4408eef2cd89f61a731dde14533833aca2c997016d8bf96357e3b7d1ffb69`)
and the clock-only 10 ns XDC. It has 0 unconstrained internal endpoints, but
422 inputs lack input delays and 455 outputs lack output delays. The worst
clocked path is 15.138 ns / 69 logic levels from `slot_reg[4]/C` to
`macs[0].mac/output_matrix_reg[0]/D`; the synthesis timing estimate fails.
The 440 LUTRAM LUTs implement the two context arrays; no BRAM/URAM is
inferred. The preliminary mapping lists 33 RAM64M8 per array, while final
cell usage lists 55 total after optimization. Eight MACs account for the
measured 32 DSP48E2s.
Vivado's hierarchy split is recorded in the module README because one leaf
row receives a large LUT attribution after flatten/rebuild. Total top-level
utilization is the comparable result; physical placement and timing remain
unmeasured.

The Conv2 profile uses the verified 8→16 INT8 configuration plus two
positional dimensions and the golden 32×64-bit Conv2 memory (SHA256
`792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183`).
Elaboration confirmed its parameters and read the memory. The run stopped in
timing optimization after `tcmalloc: allocation failed 8192` and a signal-11
crash at 5,493,808 KiB peak RSS; no kernel OOM-kill was found. The partial log
noted 44,800 context registers and LUT-based preliminary weight ROM mapping.
These are not final utilization results. See
`results/convolution_tiny_int8_conv2/run_metadata.md`; no retry was made.

The separate, functionally verified `convolution_tiny_int8_bram` experiment
completed OOC synthesis without modifying that failed original run. Final
utilization is 4,100 LUTs, 1,860 FFs, 3 RAMB36E2, 0 RAMB18, 0 URAM, and 3
DSP48E2. The 700×64 context payload is explicitly reported as two RAMB36E2;
no payload register expansion or LUTRAM is reported. A third generated
RAMB36E2 remains in the total design; final reports do not semantically label
that generated instance. The preliminary ROM report labels `weight_words`
as LUT and also lists `p_0_out` as both LUT and Block RAM, so the final weight
ROM mapping is not unambiguously attributable from the reports.

At the 10 ns clock-only OOC constraint, WNS is -8.140 ns and TNS is
-1908.137 ns, with 256 failing setup endpoints of 3,369. There are zero
unconstrained internal endpoints, but 454 inputs have no input delay and 595
outputs have no output delay. The worst estimated path is 18.035 ns with 85
logic levels, from `edges_reg_reg[3][dt][0]/C` to `maxima_reg[0][0]/CE`;
reported delay splits into 7.317 ns logic and 10.718 ns estimated route. This
is a synthesis estimate only, not timing closure. Synthesis took 93 s; full
elapsed command time was 2:15.88, peak RSS 3,777,568 KiB, and tool-reported
`synth_design` peak VSS 5,799.973 MB. The run used one thread, a 6 GiB virtual
address limit, 300 s timeout, and repository-local TMPDIR. It completed with
zero synthesis errors and zero critical warnings. Full reports and metadata
are under
`experiments/conv2_bram/results/synthesis/run_20261228_01/`.

Do not infer exact LUT/FF savings against the original Conv2 attempt: it
failed before final utilization. The experimental context hierarchy uses
3,918 LUTs and 701 FFs, of which the payload is two BRAMs; this points to
validity/address-selection logic as a potential later area target. The
standalone prototype's 937 LUT / 701 FF / two-BRAM figures are not directly
subtractable from the complete engine. No optimization or further synthesis
was performed.

The generalized parameterized BRAM context engine for Conv2–Conv4 passed
61,661,217 functional checks with zero errors in Vivado GUI XSim. Its
subsequent OOC synthesis results are summarized below; details are in
`../experiments/int8_bram_generalized/SYNTHESIS_SUMMARY.md`.

| Module/profile | LUTs | Logic LUTs | LUTRAM | FFs | RAMB36/18 | URAM | DSP | WNS (ns) | TNS (ns) | Failing endpoints | Synth time | Peak RSS (KiB) | Result |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| `convolution_tiny_int8_bram_generalized` Conv2 | 4129 | 4129 | 0 | 1839 | 3/0 | 0 | 3 | -8.281 | -1939.530 | 256 | 95.525 s | 3883868 | complete; 2 context RAMB36; 0 errors |
| `convolution_tiny_int8_bram_generalized` Conv3 | 5987 | 5987 | 0 | 2163 | 4/0 | 0 | 3 | -12.371 | -5889.650 | 512 | 95.529 s | 3754960 | complete; 4 context RAMB36; 0 errors |
| `convolution_tiny_int8_bram_generalized` Conv4 | 9743 | 9743 | 0 | 2814 | 7/1 | 0 | 3 | -16.536 | -16149.866 | 1024 | 141.148 s | 3882452 | complete; context 7 RAMB36 + 1 RAMB18; 0 errors |

These are OOC synthesis estimates using the 10 ns clock-only constraint.
Each run has zero unconstrained internal endpoints, but its external inputs
and outputs do not have interface delay constraints. All three have negative
setup slack; this is not timing closure. The context payload is inferred as
block memory, without LUTRAM. For Conv4 the final 4-bit payload slice uses a
RAMB18E2, so the overall total is seven RAMB36E2 and one RAMB18E2 rather than
eight RAMB36E2. Full elapsed time, tool PSS/VSS, critical paths, warnings,
source and weight hashes, and persistent report paths are recorded in the
generalized experiment's synthesis summary and run folders.

## Standalone global mean pool

The verified `tiny_mean_pool` OOC run used `CHANNELS=64`, `MAX_EVENTS=16384`,
`COUNT_WIDTH=15`, and `SUM_WIDTH=22`:

| Module | LUTs | Logic LUTs | LUTRAM | FFs | RAMB36/18 | URAM | DSP | CARRY8 | WNS (ns) | TNS (ns) | Failing endpoints | Synth time | Peak RSS (KiB) | Result |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| `tiny_mean_pool` | 3092 | 3092 | 0 | 1990 | 0/0 | 0 | 0 | 515 | -8.878 | -4545.717 | 512 | 139.049 s | 3856824 | complete, 0 synthesis errors |

The worst path was `sums_reg[51][21]/C` to `out_features_reg[0][0]/D`,
18.859 ns total (6.598 ns logic, 12.261 ns estimated route), 97 logic
levels. There are zero unconstrained internal endpoints; 516 inputs and 515
outputs lack interface delays. The pool's variable division/remainder and
nearest-even rounding map to LUT/carry logic; the report does not establish
whether the quotient and remainder internal cones share logic. No BRAM or DSP
was inferred. This 10 ns OOC timing estimate fails setup and is not timing
closure. Full resource, timing, memory, DRC, hash, and runtime data are in
`../results/tiny_mean_pool/SYNTHESIS_SUMMARY.md` and
`../results/tiny_mean_pool/run_20261228_01/`.

Adding this standalone result to the supplied non-overlapping pre-pool OOC
subtotal gives 32,593 LUTs, 12,913 FFs, 14.5 BRAM36 equivalents, and 43 DSPs.
This is an OOC subtotal only, not complete integrated accelerator utilization.

## Complete pipelined BRAM graph-to-pool integration

The Phase 3A.6 integrated top, tiny_graph_pool_absolute_pipelined, completed
OOC synthesis at the same 10 ns clock-only constraint:

| Module | LUTs | Logic LUTs | LUTRAM | FFs | RAMB36/18 | URAM | DSP | CARRY8 | WNS (ns) | TNS (ns) | Failing endpoints | Synth time | Peak RSS (KiB) | Result |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| tiny_graph_pool_absolute_pipelined | 30852 | 30148 | 704 | 13852 | 14/1 | 0 | 43 | 2396 | -8.928 | -5229.615 | 653/32828 | 283 s | 3602244 | complete; 0 synthesis errors |

The total BRAM usage is 14.5 RAMB36 equivalents. The three context payloads
remain in BRAM: Conv2 uses two RAMB36E2, Conv3 uses four RAMB36E2, Conv4 uses
seven RAMB36E2 plus one RAMB18E2. One additional RAMB36E2 appears under a
generated partial_sum register name and is not semantically attributed.
The global worst path is now the mean-pool sum-to-output arithmetic, 18.909 ns
with 98 logic levels. Setup fails; this is not timing closure. The complete
comparison, all reports, source hashes, DCP hash and telemetry are in
../experiments/tiny_absolute_pipelined_integrated/INTEGRATED_PIPELINED_SYNTHESIS_SUMMARY.md
and its results/synthesis/run_20261229_164807/ folder.
