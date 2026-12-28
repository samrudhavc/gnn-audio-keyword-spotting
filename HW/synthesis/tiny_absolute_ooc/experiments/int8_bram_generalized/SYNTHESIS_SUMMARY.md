# Generalized BRAM-backed INT8 OOC synthesis

## Scope and method

The parameterized experimental engine was synthesized as three separate
out-of-context tops, one at a time. The golden RTL and the earlier specialized
Conv2 experiment were not changed. The implementation uses Vivado 2025.2,
part `xczu7ev-ffvc1156-2-e`, one synthesis thread, `clock_10ns.xdc`, a 6 GiB
virtual-address limit, a 300-second process timeout, and repository-local
`TMPDIR`. Each run retained its own environment record, complete Vivado log,
resource-use output, utilization, hierarchy, RAM, timing, critical-path,
logic-level, and DRC reports under `results/synthesis/<profile>/run_20261228_01/`.

The run command for each profile was:

```sh
bash HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/run_generalized_synth.sh conv2 run_20261228_01
bash HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/run_generalized_synth.sh conv3 run_20261228_01
bash HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/run_generalized_synth.sh conv4 run_20261228_01
```

Each command was started only after the preceding Vivado process exited and
the memory, swap, disk, inode, and active-process preflight was clear. All
three synthesis commands exited successfully. No run used swap, reached the
timeout, or reported synthesis errors or critical warnings. These are
synthesis estimates, not placed-and-routed results or timing-closure claims.

## Exact profiles and results

| Profile | Input → output channels | Context payload | Weight words (64 bits) | ZI / ZW / ZO | Input scale Q32 | Requant multiplier Q32 | Weight file SHA-256 | LUT / logic LUT | LUTRAM | FF | RAMB36 / RAMB18 | URAM | DSP48E2 | WNS / TNS (ns) | Setup failures |
|---|---:|---:|---:|---:|---:|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Conv2 | 8 → 16 | 700 × 64 = 44,800 bits | 32 | 123 / 131 / 147 | 261778656 | 62865412 | `792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183` | 4,129 / 4,129 | 0 | 1,839 | 3 / 0 | 0 | 3 | -8.281 / -1,939.530 | 256 |
| Conv3 | 16 → 32 | 700 × 128 = 89,600 bits | 96 | 147 / 114 / 135 | 302987200 | 45890364 | `85ab9b434580a09d1301d8b347891b4b790cdd5b5dcb4412e1b2918474e33506` | 5,987 / 5,987 | 0 | 2,163 | 4 / 0 | 0 | 3 | -12.371 / -5,889.650 | 512 |
| Conv4 | 32 → 64 | 700 × 256 = 179,200 bits | 320 | 135 / 119 / 118 | 263328320 | 48936452 | `a9e404d30b0b72fd996befbf4b9c129888ce9050938b8237a27a6a948c7c62e9` | 9,743 / 9,743 | 0 | 2,814 | 7 / 1 | 0 | 3 | -16.536 / -16,149.866 | 1,024 |

All profiles use accumulator width 40 bits, product/requantization width 72
bits, context depth 700, and the actual trained memory file. The complete
profile and generic command emitted at elaboration are in each run's
`vivado.log`; `run_environment.txt` captures source and weight hashes.

### Context and weight memory inference

The final RAM reports identify `context_mem/payload_mem` as a 700-word
synchronous simple dual-port memory. The payload is not reset, and none of
its bits expanded into LUTRAM or payload registers.

| Profile | Final context payload mapping | Other BRAM total | LUTRAM |
|---|---|---:|---:|
| Conv2 | 2 RAMB36E2 (one 1024×36 and one 1024×28 mapping) | 1 RAMB36E2 | 0 |
| Conv3 | 4 RAMB36E2 | 0 | 0 |
| Conv4 | 7 RAMB36E2 + 1 RAMB18E2 (the eighth payload slice is 4 bits wide) | 0 | 0 |

For Conv4, the resource and RAM reports agree on eight payload primitives,
but the narrower final slice is a RAMB18E2 rather than a full RAMB36E2. The
practical eight-RAMB36 projection was therefore conservative. Conv2 also has
one additional RAMB36E2 in total utilization that is not attributed to the
context payload. The final reports do not provide a reliable semantic name
for that additional primitive; it is not assigned to a specific RTL object
here. The weight-memory initialization and file path are confirmed in the
run logs. No separate weight-ROM entry appears in the final RAM-utilization
reports, so no block-memory attribution is claimed for the weight ROM.

Vivado hierarchy reports assign a large share of logic LUTs to the
`context_mem` hierarchy (3,950, 5,741, and 9,384 LUTs for Conv2, Conv3, and
Conv4). Those are hierarchy-attributed logic totals, not payload bits: the
payload itself is reported in BRAM. This scaling is consistent with
address/validity/read-selection logic, but these reports do not isolate those
functions enough to assign all of the LUTs to one cause.

## Timing and run resource details

| Profile | Critical path start → end | Data path (logic + estimated route) | Logic levels | Unconstrained internal endpoints | Missing input / output delays | synth_design / full elapsed | Peak RSS | Vivado synth PSS / VSS | Swap ops |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Conv2 | `edges_reg_reg[3][dt][0]/C` → `maxima_reg[0][0]/CE` | 18.176 ns (7.129 + 11.047) | 87 | 0 | 454 / 519 | 95.525 s / 2:17.86 | 3,883,868 KiB | 3,161.697 / 5,794.586 MB | 0 |
| Conv3 | `slot_reg[4]/C` → `maxima_reg[0][0]/CE` | 22.266 ns (8.934 + 13.332) | 106 | 0 | 518 / 647 | 95.529 s / 2:18.29 | 3,754,960 KiB | 3,193.975 / 5,827.184 MB | 0 |
| Conv4 | `slot_reg[2]/C` → `maxima_reg[24][0]/CE` | 26.431 ns (10.512 + 15.919) | 126 | 0 | 646 / 903 | 141.148 s / 3:05.55 | 3,882,452 KiB | 3,369.128 / 5,996.602 MB | 0 |

The 10 ns clock is constrained, but interface inputs and outputs have no
delays in these OOC profiles. The timing summaries report zero unconstrained
internal endpoints while listing the un-delayed interface ports above. The
critical paths terminate at the max-aggregation register enable and include
DSP arithmetic plus long carry/mux logic. Estimated route delay is more than
half the reported path delay in each profile. The path and delay values are
synthesis timing estimates without placement or routing.

Each synthesis completed with 0 errors and 0 critical warnings. Vivado
reported 24 warnings for Conv2 and 25 for Conv3/Conv4; recurring items include
package parameters treated as localparams, an unset OOC `HD.CLK_SRC` timing
advisory, and incomplete connectivity DRC coverage in OOC mode. Conv4 also
has a floorplanning advisory for the context-memory hierarchy's primitive
count. Full warning text is retained in the corresponding logs and DRC
reports.

## Comparison with specialized Conv2

The previously verified specialized BRAM-backed Conv2 measured 4,100 LUTs,
1,860 FFs, 3 RAMB36E2, and 3 DSP48E2, with WNS -8.140 ns, TNS -1,908.137 ns,
256 failing endpoints, 18.035 ns worst path, 85 logic levels, 93 seconds
synthesis time, and 3,777,568 KiB peak RSS. Its context payload used two
RAMB36E2. Generalized Conv2 has nearly the same total resources (4,129 LUTs,
1,839 FFs, 3 RAMB36E2, 3 DSP48E2) and confirms the same two-BRAM context
payload. Its WNS/TNS and critical path are close, though not identical.
Different source structure and synthesis mapping explain why exact
resource/timing values need not match. Both are OOC estimates.

Across generalized Conv2–Conv4, payload width doubles each layer and the
context mapping scales from two RAMB36E2 to four RAMB36E2 to seven RAMB36E2
plus one RAMB18E2. LUT and FF totals rise with feature and output dimensions;
the shared sequential arithmetic datapath remains at three DSP48E2 in all
three profiles. Synthesis time rises from about 96 seconds to 141 seconds,
while measured RSS remains about 3.75–3.88 GiB. The same broad timing shape
appears in each run: slot/edge-derived data reaches max-aggregation state
through a long arithmetic path, with increasing path depth and estimated
routing delay as the layer dimensions grow. No arithmetic or memory
optimization was performed.

The specialized Conv2 resource/timing row is directly comparable only as an
isolated Conv2 engine result. The original shared Conv2 synthesis that
crashed during timing optimization remains without final reports; no exact
resource savings against that failed run can be calculated.

## Integrity and limitations

The golden commit and tag were verified at the start of this phase, and the
golden shared INT8 engine, layer wrappers, specialized Conv2 experiment,
generalized engine, parameterized context memory, and trained Conv2–Conv4
memory hashes were rechecked after synthesis. Hash values match
`VERIFICATION_SUMMARY.md` and are recorded in the per-run environment files.
No functional RTL, trained parameters, checkpoints, or verified fixtures
were modified by synthesis.

| Artifact | SHA-256 |
|---|---|
| Golden shared INT8 engine | `b919abff07c94daacac85eddacbd8a984435ec58c6139cf2a294991ad3c16f81` |
| Golden Conv2 wrapper | `a9cbc186dd8b13c56a7a976a5787e955624c3c808ee68bb010edaba6e33205a5` |
| Golden Conv3 wrapper | `633370960bd64a50328d8a8104e37e6af7bcb7e3ab031c7352badaa06751ab15` |
| Golden Conv4 wrapper | `b597d033d8fe4349b7bb5b7d92b39bdbfe530b2a044fd228575999c7b86c29d6` |
| Specialized Conv2 BRAM engine | `fb7619f1afc5eee550d55c0e721ed04a50098684e7e0c69d8fdc8115588f3467` |
| Specialized Conv2 context memory | `71b00bd7e88f498941fe9a692bbb90ffb46f73fe649356f2ad45d54f44638d09` |
| Generalized INT8 engine | `a587d8d15a22a685842d6b523396153bf8536bee1084ea40484c4cb9b83b8c7a` |
| Parameterized BRAM context | `b7a271f82b0bfc1eea5d2c566f897332a9cbb65cb3f76bca37a0760eae13368c` |
| Conv1 weight memory | `97a4408eef2cd89f61a731dde14533833aca2c997016d8bf96357e3b7d1ffb69` |
| Conv2 weight memory | `792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183` |
| Conv3 weight memory | `85ab9b434580a09d1301d8b347891b4b790cdd5b5dcb4412e1b2918474e33506` |
| Conv4 weight memory | `a9e404d30b0b72fd996befbf4b9c129888ce9050938b8237a27a6a948c7c62e9` |
| Quantized Tiny checkpoint | `944c4e7319411d8d687dd57ff41a99f33e90ecdac4ea39928f29a725e88e60e7` |
| FC classifier parameter header | `7f0f83e4960af95e3d5c9db10b546a33c3d29d590985dcc0c6794ab856200993` |

Synthesis feasibility and BRAM inference are established for these three
isolated configurations. The negative setup slack means none meets the
initial 10 ns synthesis estimate. This does not establish placed-and-routed
timing, 200 MHz operation, whole-accelerator resources, or ZCU104 deployment.
The live cascaded accelerator has not been synthesized. No arithmetic
optimization was attempted in this phase.
