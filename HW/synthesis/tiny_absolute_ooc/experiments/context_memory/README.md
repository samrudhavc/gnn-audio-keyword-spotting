# Tiny INT8 context-memory investigation

This directory contains a separate memory-inference experiment. It does not
modify or replace `HW/src/convolution_tiny_int8.sv`, any golden simulation
project, or any trained parameter. Its prototype models a single source-node
feature vector per address with one synchronous read port, one synchronous
full-word write port, and separate validity bits.

## Conv2 RTL memory audit

The shared engine declares:

```systemverilog
logic [7:0] context_features [0:NUM_CHANNEL-1][0:INPUT_FEATURES-1];
logic [NUM_CHANNEL-1:0] context_valid;
```

For Conv2 this is 700 × 8 bytes = 44,800 payload bits, plus 700 validity
bits. `NUM_CHANNEL` is 700 from `graph_pkg`. The feature payload is neither
initialized nor reset. Reset and an event with `is_last` clear the validity
vector; an ordinary accepted event writes all eight feature bytes at
`event_reg.f` in FINISH and marks that address valid.

The read is in `always_comb`: each neighbor slot dynamically selects
`context_features[address][i]` for the eight statically unrolled feature
indices. The same selected node address feeds all eight bytes; this is
logically one 64-bit word read but is expressed as eight reads from a nested
unpacked array. The write is also expressed as eight indexed byte assignments
inside a loop, all targeting one dynamic node address. These nested array,
dynamic outer indexing, and multiple byte assignment forms are likely to
obstruct inference as one wide RAM. Vivado's failed full-engine elaboration
specifically warned that `context_features_reg` might become 44,800
registers; the RTL component report listed 5,632 8-bit registers. This is
consistent with byte-bank/register expansion, not a final mapped utilization
result.

The FSM serializes event processing. `SELECT_EDGE` checks edge connectivity
and `context_valid[address]`; `CALCULATE` uses the context vector and processes
one output channel. The self-loop at `slot == MAX_EDGES` uses the captured
`current` input vector and does not read context memory. `FINISH` updates the
source context or clears all validity on `is_last`. Ready is only high in
IDLE, so there is no overlap between events. In the existing schedule, a
neighbor read and an event-context write do not occur in the same cycle: the
write is in FINISH, and the next event must be accepted and pass through
SELECT_EDGE before a read. The functional RTL currently relies on
asynchronous/combinational context reads during CALCULATE.

The combination most likely to inhibit BRAM inference is the nested unpacked
memory plus eight separate byte reads/writes with dynamic row index. Resetting
the 44,800 payload bits is not the issue: the payload is not reset. The
separate 700-bit validity array does clear as a vector and will generally be
register/logic state. The prototype below packs the node feature vector into
one 64-bit word and uses a canonical synchronous simple-dual-port template.

## Isolated prototype behavior

`tiny_context_memory_bram.sv` is parameterized by depth, width, and address
width. The Conv2 synthesis instance uses depth 700, width 64, and 10-bit
addresses. It performs one registered read and one full-word write per clock.
Payload is not reset. Validity clears synchronously on reset or
`clear_valid`; a write sets the selected valid bit unless a clear is active.
If read and write target the same address on one edge, nonblocking assignment
semantics return the old payload and old valid bit (read-first). The engine's
normal FSM does not require this collision case, but the prototype test
defines and checks it explicitly.

`tb_tiny_context_memory_bram.sv` passed through the separate Vivado GUI
project with **18 checks, zero errors**. It checks invalid reads, writes and
reads at addresses 0 and 699, multiple data patterns, registered read timing,
validity clear, reset, retained payload after invalidation, and same-address
read/write read-first behavior. The pass transcript is in the GUI project's
`...sim/sim_1/behav/xsim/simulate.log`. `xvlog` and `xelab -mt off` also
completed in the direct CLI attempt, but direct CLI `xsim -runall` produced
the known `unexpected exception when evaluating tcl command`. That failure is
preserved under `sim/`; the test pass came from Vivado GUI-launched XSim, not
the failing CLI run. The temporary GUI project is isolated under `gui_project/`.

## Isolated Conv2-sized synthesis result

The prototype synthesized successfully with Vivado 2025.2 build 6299465,
part `xczu7ev-ffvc1156-2-e`, one thread, and the 10 ns clock-only XDC. The
runner applied a 6 GiB virtual-address ceiling and 300 s timeout. Synthesis
took 56 s; whole-run wall time was 1:36.47. Peak RSS was 3,768,964 KiB, with
zero swap operations. Synthesis reported zero errors, zero critical warnings,
and zero warnings; report generation emitted the usual OOC clock-source and
incomplete-connectivity warnings, plus a floorplanning advisory.

| Resource / timing | Result |
|---|---:|
| LUTs / logic LUTs / LUTRAM LUTs | 937 / 937 / 0 |
| FFs | 701 |
| RAMB36 / RAMB18 / URAM | 2 / 0 / 0 |
| DSP48E2 | 0 |
| WNS / TNS at 10 ns | +8.621 ns / 0 ns |
| Failing setup endpoints | 0 / 701 |
| Unconstrained internal endpoints | 0 |
| Inputs / outputs with no interface delay | 88 / 65 |
| Worst path | `valid_bits_reg[699]/C` → `read_valid_reg/D`, 1.360 ns, 5 levels |

Vivado reports one `RAM_SDP` logical 700×64 memory mapped into two RAMB36E2
primitives, with no LUTRAM. The prototype's final mapping therefore confirms
that a synchronous full-word context memory of Conv2 size can infer BRAM.
The 701 FFs correspond to the 700 validity bits and registered read-valid
state. The 937 LUTs are mostly validity address selection/decode and
control, not payload storage. The BRAM report indicates no optional BRAM
output register was merged, so an output register may improve timing in a
later experiment. The positive WNS is only a small OOC memory-module estimate
under a clock-only constraint; it does not establish timing closure for a
convolution or system.

## Context capacity scaling

The input feature vector width grows with the preceding convolution output.
The storage bit totals and minimum capacity counts use 36,864 bits per
RAMB36E2 (18,432 per RAMB18):

| Layer | Feature word | Logical bits | Capacity lower bound | Practical BRAM36 packing estimate |
|---|---:|---:|---:|---:|
| Conv2 | 64 bits | 44,800 | 2 | 2 (measured prototype) |
| Conv3 | 128 bits | 89,600 | 3 | 4 |
| Conv4 | 256 bits | 179,200 | 5 | 8 |

The lower bound is `ceil(logical bits / 36,864)`, not an implementation
result. The practical estimates account for BRAM width and depth modes: a
700-entry context needs a 1024-deep configuration; 64, 128, and 256-bit
words require respectively 2, 4, and 8 36-bit-wide BRAM slices. Conv3 and
Conv4 have not been synthesized. A real implementation can vary with
inference structure, registered outputs, primitive mode, and optimization.

## Integration implications, not implemented

To use this organization in the engine, the packed source feature vector
would be written in FINISH. In `SELECT_EDGE`, an active neighbor would launch
the synchronous RAM read while the FSM advances to CALCULATE. The returned
word is available for the existing CALCULATE cycle, so this schedule may
avoid an extra state/cycle, but that must be confirmed in integrated RTL and
simulation. The self-loop continues to select `current` and bypasses RAM.
Validity still gates neighbor messages and clears at reset/sample boundary.
Address and data must be held valid at the read edge. The engine's single
outstanding-event schedule avoids read/write collisions; read-first behavior
is documented as a defensive contract.

Before any integration, an approved experimental RTL copy should pass all
standalone INT8 vectors, directed and randomized layer tests, sample boundary
and context replacement tests, active/idle reset, handshake tests, graph-to-
Conv2 integration, and real SHD reference comparisons. Full Conv2 OOC
synthesis should be attempted only after a reviewed memory integration and
resource preflight; this report does not substitute for that result. No
changes to functional RTL were made in this investigation.
