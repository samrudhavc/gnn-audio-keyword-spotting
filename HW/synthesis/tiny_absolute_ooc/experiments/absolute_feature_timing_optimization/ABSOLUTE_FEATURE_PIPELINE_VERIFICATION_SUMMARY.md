# Phase 3C.3 — Absolute feature pipeline verification

## Baseline and scope

Verification ran in the `fedora_tiny_timing_dev` worktree at protected HEAD `4f58cae96a13b58c3706720210f105caf39edf39`. The four protected tags still resolve to the Phase 3A and 3B commits recorded in the previous manifests. The index and tracked working tree are clean. All pre-existing untracked paths remain present; this phase adds only files under this experiment's `phase3c3/` directory.

The protected feature generator is `HW/src/feature_gen_tiny_absolute.sv` (SHA-256 `54284dfcc2b6a4a2594a8fec1004c2067c06953f5246ba7e0a328f284182b5f9`). Experimental sources remain the Phase 3C.2 files: reciprocal mean `37c35a03c61339a37ebe3e8d84d6650992bbcdd844907ac7b0b65bce95fee8dc`, Q16 normalization `4cf8302951a4af08e96dceb26d23caaf193a0a5591c0f12c65a87e24f101c7b1`, and pipelined feature generator `0f2f4d72ef8c958ee8b47ee227feba671260f2037edbe580b0e1a8d702d2b2af`. The Phase 3C.2 manifest still verifies. No protected or Phase 3C.2 RTL was changed.

## Phase 3C.1 manifest gap

Phase 3C.2 noted that Phase 3C.1 had not left its requested checksum manifest. `phase3c3/PHASE3C1_RETROSPECTIVE_SHA256SUMS.txt` and its notes document the gap. They were created retrospectively on 2027-01-02, not during Phase 3C.1. Original hashes recorded in the Phase 3C.1 report for the Python validator and arithmetic result JSON were recomputed and matched. The original report and path inventory lacked contemporaneously recorded self-hashes; their retrospective hashes describe the files as found on that date and do not prove earlier identity.

## Arithmetic results

Vivado 2025.2 GUI-launched XSim ran the tests sequentially with one Vivado process, a no-wave Tcl file, the repository-local temporary directory and no synthesis memory cap.

| Test | Coverage and accounting | Result |
|---|---|---|
| Reciprocal mean | 101,029 unique sum/count records; denominator 0 through 21; recreated all 100,514 Phase 3C.1 timestamp records and paired every timestamp with an independently generated legal channel sum; 514 additional channel boundary records; one legal zero-neighbor record | 101,029 accepted and retired; 808,232 output-field/latency checks; 770,120 reciprocal estimate, residual, corrected quotient and corrected remainder checks; 2-cycle latency; issue and retirement II 1; 0 errors |
| Q16 normalization | Every 20-bit timestamp mean input (1,048,576 unique values) and every 10-bit channel mean value (1,024 unique values, repeated across the timestamp stream) | 1,048,576 accepted and retired; 8,388,608 quotient, remainder, result, tag and latency checks; 2-cycle latency; issue and retirement II 1; 0 errors |
| Arithmetic flow/reset stress | Continuous stream, one-cycle pulses, deterministic bubbles, alternating operands, resets with pipeline occupancy, and post-reset traffic | Each arithmetic unit accepted 147 tokens, retired 144 and flushed 3 on reset; no remaining tokens; 0 errors |

The mean fixtures use Python integer division and `divmod`, independently applying the established positive half-up mean rule. Q16 expectations use integer quotient/remainder and nearest-even rounding, retaining the separate two-step rounding behavior. The generated mean fixture records 101,029 unique tuples with no duplicate records. It covers legal minimum/maximum sums and rounding/remainder boundaries for all nonzero denominators. Values outside the legal sum/count contract were not presented to the mean RTL because its simulation assertions intentionally reject them. Q16 normalization did cover the complete representable input words, including values outside the nominal data range.

## Immutable graph fixture regression

The testbench supplied each protected event record, all 21 edge slots, and the immutable integer feature reference directly to both feature generators. It did not instantiate the edge generator. Each engine was driven independently when its own `busy` was low; completion was compared by transaction index.

| Dataset | Events | Samples | Connected edges | Zero-neighbor events | Max neighbors | Protected latency | Experimental latency | Acceptance interval, protected / experimental |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Directed | 32 | 5 | 220 | 6 | 21 | 24 cycles | 29 cycles | 25 / 30 cycles |
| Random | 4,671 | 20 | 19,427 | 1,062 | 17 | 24 cycles | 29 cycles | 25 / 30 cycles |
| SHD sample 0 | 11,273 | 1 | 159,422 | 177 | 21 | 24 cycles | 29 cycles | 25 / 30 cycles |
| SHD sample 1 | 9,386 | 1 | 136,625 | 200 | 21 | 24 cycles | 29 cycles | 25 / 30 cycles |
| SHD sample 2 | 10,424 | 1 | 138,353 | 202 | 21 | 24 cycles | 29 cycles | 25 / 30 cycles |
| **Total** | **35,786** | **28** | **454,047** | **1,647** | **21** | **24 min/avg/max** | **29 min/avg/max** | **25 / 30 cycles** |

For each fixture, both engines accepted and completed every event. Each generated timestamp and channel feature matched the independent integer fixture. That is 71,572 scalar comparisons per engine/reference path, plus 71,572 experimental-versus-protected scalar comparisons. Both engines also preserved event metadata and edge vectors, for 71,572 engine/reference vector-record comparisons total. All five captured optimized outputs match their immutable `features.mem` files byte for byte. Results and per-dataset measurements are in `phase3c3/results/phase3c3_results.json` and `phase3c3/results/phase3c3_fixture_matrix.csv`.

The 24-cycle protected and 29-cycle experimental event latency, and 25-cycle / 30-cycle acceptance interval, were invariant across all five fixtures. The final complete GUI/XSim session took about 112 seconds. At preflight, available RAM was about 10 GiB and free swap about 7.4 GiB; repository storage had over 50 GiB available. The feature module has no output-ready interface, and its simulation assertion rejects valid input while busy; neither downstream output backpressure nor held-valid-while-busy behavior is part of this interface contract.

## Reset and recovery

The arithmetic stress campaign accounted for all tokens: 147 accepted = 144 retired + 3 reset-flushed per arithmetic unit. The existing directed feature reset regression covered reset during accumulation, with a mean token in flight, with normalization in flight, and before feature retirement. Each engine accepted four reset probes; the protected engine completed two before the probes were aborted, and the experimental engine completed none before its four probes were reset-aborted. Four subsequent recovery events completed on each engine. No stale output or numerical mismatch was reported.

A separate recovery-latency bench reset both engines after the optimized normalization result was valid but before its event output retired. It checks the protected engine's probe as completed if it retires before reset, accounts the experimental probe as reset-aborted, verifies no stale output before recovery acceptance, then measures the first post-reset event by the same active-edge convention. Recovery event latency was 24 cycles protected and 29 cycles experimental; each engine completed the recovery event with the expected zero-neighbor features and preserved metadata.

## Initial testbench correction

The first full-fixture attempt reported 35,132 A/B mismatches because the bench compared the protected and experimental live output buses on the same cycle, although their measured latencies differ. The protected and experimental outputs each matched the immutable integer reference; the failures were solely from that cycle-aligned A/B assertion. The bench now stores protected outputs by transaction index before comparing the experimental output. The runner also checks each XSim `PASS` marker and stops on a missing marker. The corrected complete rerun passed. The initial log and its compact failure extract remain preserved; the failure was a testbench comparison defect, not an RTL mismatch.

## Verification accounting and limitations

Explicit arithmetic checks were 808,232 mean output-field/latency checks, 770,120 mean reciprocal/correction checks, and 8,388,608 normalization checks. Fixture feature comparisons total 214,716 scalars across the three numerical paths. Metadata/edge comparisons cover two engines for all 35,786 events. The reset regression separately reported 72 checks. These categories overlap in transaction coverage and are not presented as a count of unique inputs. The arithmetic occupancy stress reports exact accepted/retired/flushed accounting but does not publish a cycle-monitor assertion total.

The mathematical proof and Phase 3C.1's 100,514 variable-division reference cases remain the basis for the full legal variable-divider domain; this phase reran those timestamp cases and added channel cases, but did not enumerate every possible numerator/count pair. Q16 input coverage is exhaustive over each representable lane domain. No synthesis, graph-wrapper integration, full accelerator simulation, placement or routing was performed. No FPGA frequency or timing improvement is claimed.

## Reproducibility and integrity

Run `phase3c3/run_phase3c3.sh` from any directory in this checkout. It performs RAM, storage and process preflight; regenerates the deterministic arithmetic fixture; then runs the GUI XSim suite. `PHASE3C3_SOURCE_ALLOWLIST.txt` records the source order. Generated Vivado projects, full run logs, journals, temporary symlinks and Python caches are locally ignored by the experiment-scoped `.gitignore`. Compact XSim logs, the compact Vivado result, CSV/JSON results and five captures are retained. `PHASE3C3_FIXTURE_SHA256SUMS.txt` covers the generated arithmetic fixture and coverage JSON; `PHASE3C3_SHA256SUMS.txt` covers the new portable source and compact evidence set.

All 12 previously present checksum manifests found under the OOC workspace passed, along with the Phase 3C.1 retrospective manifest and the external checkpoint backup manifest. At task start, the recorded untracked status count was 85. The final inventory enumerates 86 currently preserved paths outside the new Phase 3C.3 subtree; the one-path status/inventory discrepancy is retained in `PHASE3C3_INITIAL_UNTRACKED_PATHS.txt` rather than silently reconciled. The original `fedora_hw_dev` worktree remains at its prior commit and status. The protected integrated DCP backup remains 10,095,796 bytes with SHA-256 `839ae8e7cafe2f54f09d3adce9f30737f1a9bfafbaf9e00382511891244402f6`. The standalone optimized pool DCP backup remains 988,003 bytes with SHA-256 `81316862e01dcc324eec49f1ee81e059915bc244304b1c2fa2d1d45025c66cd5`.

The next phase can perform standalone OOC synthesis of the optimized feature generator after review. Integration into the graph wrapper and full accelerator remains outside this phase.
