# BRAM-backed Conv2 functional-equivalence audit

## Scope and completion evidence

This audit uses the final per-dataset XSim logs in `results/functional_equivalence/` and the source of `tb_tiny_conv2_bram_equiv.sv`. No simulation was rerun for this audit. Each log contains its `CONV2_BRAM_EQUIV` line with the requested fixture count, `errors=0`, the testbench `$finish called` at line 182, and XSim's normal exit. The testbench iterates `i=0..N-1` and calls `$finish` only after the loop and the zero-error check. Thus each intended fixture completed; no final run ended early or hit the watchdog.

The testbench prints one paired output count, not separate per-engine counters. It checks the original and experimental valid signals at the first observed output pulse and compares packed event metadata and all edge slots. With no valid skew or metadata errors, both engines completed the same paired count. The source does not print an accepted-input counter. The accepted count below is derived from the driver calls: `N` fixture events, five completed synthetic manual events, and one additional event accepted then deliberately reset while active (`N+6`). The held-valid poison value is withdrawn while busy and is not accepted.

## Per-dataset results

`Original / experimental latency` values are in cycles. Both printed latency sets are equal because the bench timestamps the paired output observation and performs a same-cycle valid comparison; it does not maintain independent per-engine latency counters. `Elapsed sim cycles` is derived from the logged `$finish` timestamp divided by the testbench's 10 ns clock period. This is whole-run elapsed simulation time, including reset and the synthetic cases; fixture-only total processing cycles and input acceptance interval were not separately reported by the bench.

| Dataset | Samples | Fixture accepted events | Accepted including synthetic/reset | Original output transactions | Experimental output transactions | Original-vs-experimental feature-byte comparisons | Integer-reference byte comparisons | Metadata/edge comparisons | Checks | Errors | Original / experimental latency min, max, avg | Elapsed sim cycles | Completion |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| Directed | 5 | 32 | 38 | 37 | 37 | 592 | 512 | 37 | 635 | 0 | 40 / 376 / 150.00 | 5,027 | `$finish`, normal XSim exit |
| Randomized | 20 | 4,671 | 4,677 | 4,676 | 4,676 | 74,816 | 74,736 | 4,676 | 79,498 | 0 | 40 / 312 / 106.55 | 497,899 | `$finish`, normal XSim exit |
| SHD sample 0 | 1 | 11,273 | 11,279 | 11,278 | 11,278 | 180,448 | 180,368 | 11,278 | 191,732 | 0 | 40 / 376 / 266.27 | 3,001,899 | `$finish`, normal XSim exit |
| SHD sample 1 | 1 | 9,386 | 9,392 | 9,391 | 9,391 | 150,256 | 150,176 | 9,391 | 159,653 | 0 | 40 / 376 / 272.90 | 2,561,667 | `$finish`, normal XSim exit |
| SHD sample 2 | 1 | 10,424 | 10,430 | 10,429 | 10,429 | 166,864 | 166,784 | 10,429 | 177,299 | 0 | 40 / 376 / 252.36 | 2,630,835 | `$finish`, normal XSim exit |
| **Total** | **28** | **35,786** | **35,816** | **35,811** | **35,811** | **572,976** | **572,576** | **35,811** | **608,817** | **0** | **paired, no observed skew** | **8,697,327** | **All five completed** |

The fixture sample counts are the `is_last` marker counts decoded from each `events.mem`. The output count is `N+5`: five synthetic manual transactions complete and emit outputs. A sixth synthetic input is accepted during the active-reset case but is deliberately abandoned and emits no output. Each fixture event contributes 16 independent integer-reference byte checks. The extra 25 outputs contribute only original-versus-experimental checks, not software-reference checks.

## Numerical equivalence

- Original-versus-experimental feature comparison: **572,976 bytes**, zero differences. This includes 572,576 fixture bytes and 400 bytes from the 25 synthetic output transactions.
- Experimental-versus-independent integer reference: **572,576 bytes**, zero differences, exactly `35,786 × 16` fixture bytes.
- Packed event metadata and all 21 edge slots were compared for each of the **35,811 paired output transactions**, zero differences.
- Total testbench checks: **608,817**, zero errors.

The synthetic post-sample and post-reset stale-context cases do not have software-reference vectors; they compare the experimental output against the original engine. The dataset fixture outputs do have independent Conv2 reference bytes.

## Cycle-level behavior

The experimental module issues the registered payload read in `SELECT_EDGE`. On the active edge that changes the FSM to `CALCULATE`, the memory's nonblocking read assignment captures the addressed payload. After that edge, the registered `read_data` is available throughout the first `CALCULATE` cycle and remains stable during the 16 output-channel calculations. The self-loop bypasses the memory and reads the captured current event.

All fixture paired output-valid checks were same-cycle; there were no `VALID_SKEW` messages. Per-event latency min/max/average in the table is therefore equal for both engines, with no extra BRAM read cycle observed. The testbench does not record an input acceptance-interval statistic or a fixture-only total-cycle count. Whole-run elapsed cycles above are based on the explicit finish timestamp and 10 ns clock, not inferred from the summary row.

## Directed and control coverage audit

| Case | Evidence | Status / qualification |
|---|---|---|
| Explicit self-loop | Both engines process slot `MAX_EDGES` for every completed output | Covered |
| Invalid context | Synthetic connected edge points at channel 50 after sample clear and after reset | Covered by paired output comparison |
| Context overwrite | Fixture streams revisit channels; a fixture decode found same-channel writes before later uses (directed 2, random 3,242, SHD 10,726 / 8,776 / 9,831) | Covered through reference output checks; write counts are offline fixture analysis, not testbench counters |
| First / last channel addresses | Fixture events span 0–699. Fixture decode found valid neighbor-context reads at address 0 (directed 1, random 18) and address 699 (random 16, sample 0 30, sample 1 11, sample 2 8) | Covered across the combined fixture suite; the dedicated synthetic case itself uses channels 50 and 60 |
| Maximum connected-edge count | Directed and each SHD sample contain 21 connected candidates; fixture decode found a 21-entry active valid-context case | Covered against reference outputs |
| Sample-boundary validity clear | Synthetic sequence seeds channel 50, processes a final event, then presents the same connected edge against the stale address | Covered against original engine; no separate expected vector for synthetic transaction |
| Stale BRAM payload rejection | After sample clear and after reset, channel 50 payload remains physically present but validity is clear; corresponding connected messages are skipped by the experimental FSM | Covered by paired output comparison; testbench does not separately assert internal `read_valid` low |
| Back-to-back samples | Directed five-sample and randomized 20-sample streams run without global reset between fixture samples | Covered |
| Reset while idle | Reset is asserted for the initial three negative edges while the engines enter/reset to IDLE | Startup reset covered; no separate mid-run idle reset pulse |
| Reset during active transaction | After a valid context seed, a neighbor transaction is accepted and reset is asserted three negative edges later; no aborted output is allowed | Covered |
| Held-valid while busy | Synthetic `in_event.valid` is asserted with changed metadata for two negative edges while both engines are busy, then withdrawn before ready | Covered for this duration; not held through the next ready cycle |
| Ready/busy behavior | Fixture drivers wait for both ready signals; synthetic check requires ready low and busy high while held-valid is presented | Covered at those observation points; no separate all-cycle handshake scoreboard |

The memory prototype's separate same-address read-first and registered-read checks are preserved in the context-memory experiment (18 checks, zero errors). The engine FSM does not overlap its `SELECT_EDGE` read and `FINISH` write, so an engine-level same-address collision is not expected.

## Runtime evidence and environment

The successful final compile/elaboration and each final XSim log are preserved under `results/functional_equivalence/`. XSim 2025.2 ran from `cli_check` with the actual Conv2 weight memory generic. The child-tool temporary directory was set to:

```text
TMPDIR=/home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main/HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/tmp
```

`xelab --mt off` and all five direct XSim runs succeeded with this `TMPDIR`; there were no extra library or system environment changes. The earlier standalone direct-runtime Tcl exception was not reproduced on these final runs, so its current reproducibility without `TMPDIR` was not established. The confirmed earlier failure was generated-C assembly into `/tmp` failing with `Disk quota exceeded`; a transcript is preserved in `results/runtime_diagnostics/tmp_quota_failure.md`.

Vivado GUI startup through `vivado -mode gui -source ...` separately aborted at `start_gui` before sourcing Tcl or creating the isolated project. Both crash reports and journals are in `results/runtime_diagnostics/`. This GUI startup failure is not an XSim functional result. A console-sourced setup script is available as `setup_conv2_bram_gui.tcl`; its Tcl control flow and path setup were stub-checked, but it has not been run in a live GUI.

## Hashes and baseline preservation

| File | SHA256 |
|---|---|
| Experimental context memory | `71b00bd7e88f498941fe9a692bbb90ffb46f73fe649356f2ad45d54f44638d09` |
| Experimental Conv2 engine | `fb7619f1afc5eee550d55c0e721ed04a50098684e7e0c69d8fdc8115588f3467` |
| Equivalence testbench | `f026b786ccc5fabca23383c4da7528e87061d0931ee44d20e7463764ef5415cc` |
| Golden `convolution_tiny_int8.sv` | `b919abff07c94daacac85eddacbd8a984435ec58c6139cf2a294991ad3c16f81` |
| Golden Conv2 wrapper | `a9cbc186dd8b13c56a7a976a5787e955624c3c808ee68bb010edaba6e33205a5` |
| Golden `conv_2_weights.mem` | `792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183` |

Golden commit and tag target remain `46c462ed1dfd25086ad23c46fab61f271ab4cd83`. No golden RTL, trained parameter, or reference file was changed.

## Remaining verification gaps and synthesis readiness

Functional equivalence is established for the fixture matrix and listed synthetic controls. Input acceptance interval and fixture-only total processing cycles are not separately measured. The synthetic stale-context cases have no independent software vectors. Mid-run reset while idle, holding input valid through ready, and a cycle-by-cycle ready/busy scoreboard are not included. The manual Vivado GUI setup script is not live-GUI validated.

The experimental engine is **functionally ready for an isolated OOC synthesis experiment**, subject to review of these explicit limits. This does not establish integrated BRAM inference, resource use, or timing. No synthesis was run in this phase.
