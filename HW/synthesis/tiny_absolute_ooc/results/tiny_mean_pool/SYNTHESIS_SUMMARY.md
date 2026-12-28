# Tiny global mean pool OOC synthesis

## RTL and verified behavior

`tiny_mean_pool` is synthesized standalone with the same parameters used by
`tiny_graph_pool_absolute`: 64 channels, 8-bit unsigned inputs, maximum 16,384
events, 15-bit count, and 22-bit unsigned sums. The wrapper overrides only
`MAX_EVENTS=16384`; the derived widths are `clog2(16384+1)=15` and
`clog2(16384*255+1)=22`. The 22-bit sum maximum is 4,177,920, below 2^22.
Overflow checks guard both event count and the extended sum before adding an
accepted event.

The input sample is accumulated through the event marked `in_last`, then one
channel result is written per cycle in `DIVIDE`. The quotient and remainder
are used for round-to-nearest-even, followed by saturation to 255. The pool
has no representation for an empty sample; without an input event with
`in_last`, it produces no output. A completed vector and `out_error` stay
held in `HOLD` until `out_ready`. `in_ready` remains low until that transfer
is accepted, preventing a new sample from overwriting pending state. Reset
clears sums, count, outputs, and state. In the graph wrapper, `ready` also
gates graph input acceptance while pooling divides or holds output, and a
simulation assertion checks that the non-stallable Conv4 output never meets
a busy pool.

Existing functional verification was not rerun. The recorded standalone
pool regression processed 32,780 events over seven samples and passed 761
checks, including 16,384-event maximum and 16,385-event overflow behavior.
The intentionally narrow-sum overflow test passed 69 checks. Integrated
graph-to-pool directed, randomized, and three SHD fixture tests passed
2,328,223 checks; the flow/reset test passed 148 checks. Results are recorded
in `HW/verification/tiny_pool/REPORT.md` and
`HW/verification/tiny_pool/ABSOLUTE_FEATURE_RECOVERY_REPORT.md`.

The source hash is `f3af633911597a015274ac82b23ea325ad591bbc8417cfcdbf827d88cddad37c`,
matching the source at the golden tag `tiny-absolute-rtl-verified-v1`.

## Synthesis setup and result

Vivado 2025.2 synthesized only `HW/src/tiny_mean_pool.sv` as top with the
10 ns clock XDC. The dedicated Tcl and shell runner use one thread, a 6 GiB
virtual-address limit, a 300-second timeout, and repository-local `TMPDIR`.
The exact command, run resources, and hashes are in `run_20261228_01/`.

| Resource / timing item | Result |
|---|---:|
| Total LUTs / logic LUTs | 3,092 / 3,092 |
| LUTRAM | 0 |
| Flip-flops | 1,990 |
| RAMB36E2 / RAMB18E2 / URAM | 0 / 0 / 0 |
| DSP48E2 | 0 |
| CARRY8 | 515 |
| WNS / TNS at 10 ns | -8.878 ns / -4,545.717 ns |
| Failing setup endpoints | 512 |
| Unconstrained internal endpoints | 0 |
| Inputs / outputs with no interface delay | 516 / 515 |
| Worst path | `sums_reg[51][21]/C` → `out_features_reg[0][0]/D` |
| Worst data path (logic + estimated route) | 18.859 ns (6.598 + 12.261 ns) |
| Worst path logic levels | 97 (62 CARRY8 cells) |
| Synthesis / full elapsed | 139.049 s / 3:03.31 |
| Peak RSS / Vivado PSS / VSS | 3,856,824 KiB / 3,425.891 MB / 5,687.098 MB |
| Swap operations | 0 |
| Errors / critical warnings | 0 / 0 |

No BRAM, LUTRAM, URAM, or DSP was inferred. The 64 sum words (1,408 payload
bits), output registers, and control state are implemented in FFs. The
arithmetic uses LUTs and carry chains. The critical path begins at a
channel-sum register and terminates at an output-feature register; the
variable divide/remainder and rounding logic are the dominant candidate
based on the RTL path and carry-heavy timing report. No `/` or `%` divider
primitive is reported by Vivado; it is mapped to general logic.

The RTL has a single channel-selected arithmetic datapath across 64 sequential
`DIVIDE` cycles, not 64 per-channel divider instances. It expresses `/` and
`%` as two separate combinational operators over the selected sum and count.
Vivado's utilization/timing reports do not expose whether the internal
quotient and remainder reduction logic is shared between those operators, so
the report does not claim one shared physical divider versus two separately
mapped operator cones. It does establish that the datapath is not replicated
64 times and that no dedicated divider/DSP block was inferred.

The run completed within the configured limits. Vivado emitted one synthesis
warning about floorplanning a design with many primitives; timing analysis
also warns that OOC `HD.CLK_SRC` is unset, and DRC notes incomplete OOC
connectivity checks. The setup estimate fails at 10 ns. This is not timing
closure and has no placement/routing result.

## Non-overlapping OOC resource subtotal

Using the supplied pre-pooling subtotal of 29,501 LUTs, 10,923 FFs, 14.5
BRAM36 equivalents, and 43 DSPs, adding the standalone pool gives:

| OOC subtotal | LUTs | FFs | BRAM36 equivalents | DSPs |
|---|---:|---:|---:|---:|
| Before pooling | 29,501 | 10,923 | 14.5 | 43 |
| Standalone pool | 3,092 | 1,990 | 0 | 0 |
| **After adding pool** | **32,593** | **12,913** | **14.5** | **43** |

This is a sum of independent OOC reports, not utilization for the complete
integrated accelerator. Top-level synthesis may share, remove, or remap
logic and memories. The integrated design has not been synthesized.

## Preserved reports

The run folder contains `vivado.log`, `resource_usage.txt`,
`run_environment.txt`, `utilization.rpt`, `utilization_hierarchical.rpt`,
`ram_utilization.rpt`, `timing_summary.rpt`, `critical_paths.rpt`,
`logic_levels.rpt`, and `drc.rpt`. No functional RTL or trained parameters
were modified.
