# Experimental BRAM-backed Conv2 context

This workspace contains an equivalence-verified copy of the shared INT8 engine and a synchronous context memory, plus one completed OOC synthesis of that experimental copy. The golden engine, wrappers, weights and quantization parameters were not modified. The experiment is Conv2-specific: 700 addresses × 64 payload bits, using the golden `HW/mem_tiny/conv_2_weights.mem`.

## Cycle schedule and memory behavior

| Cycle/state | Original engine | Experimental engine |
|---|---|---|
| IDLE accept | Capture event, edges and current 8-byte feature word | Same |
| SELECT_EDGE | Form channel address and check edge/context-valid bits | Same; issue synchronous BRAM read for connected in-range neighbor |
| CALCULATE, channel 0 | Read selected context row and calculate channel 0 | Consume word registered at the preceding SELECT_EDGE edge |
| CALCULATE, channels 1–15 | Read the same row and calculate one output channel each cycle | Reuse the stable registered word and calculate one output channel each cycle |
| FINISH | Emit output and write current row, or clear validity on sample end | Same full-word write / validity clear |

No extra state is required. The `SELECT_EDGE` edge captures the payload before the first `CALCULATE` cycle. The asynchronous validity lookup is control-only and preserves the original skip behavior for invalid connected edges. A stale payload can be read from the physical memory, but it cannot enter a message: invalid validity makes `active_message` false, so the FSM advances the slot without entering CALCULATE. The self-loop uses the captured `current` word and bypasses context memory. Writes occur only in FINISH, so no read/write overlap occurs in this FSM. Sample end and reset clear validity but never reset the payload array.

Bytes preserve the original order: feature `i` occupies `[8*i +: 8]`. The RAM wrapper uses a full-word synchronous write, a one-cycle registered read, and read-first behavior for a same-address read/write collision. The output pulse and ready/busy timing matched the original engine cycle-for-cycle in the tests below.

## Functional verification

Vivado/XSim 2025.2 compiled and elaborated the original and experimental engines with the golden Conv2 memory path. Direct XSim execution initially hit the host `/tmp` tmpfs quota while generated C was assembled. Setting `TMPDIR` to the experiment workspace resolved that issue; the final snapshot ran successfully. A separate attempt to start Vivado GUI with `-source` aborted at `start_gui` in Vivado Tcl collection cleanup before sourcing the script or creating a project. That startup failure did not affect the successful XSim snapshot runs.

| Fixture | Fixture events | Outputs including 5 synthetic cases | Checks | Errors | Original latency min/max/avg (cycles) | BRAM-copy latency min/max/avg (cycles) |
|---|---:|---:|---:|---:|---:|---:|
| Directed | 32 | 37 | 635 | 0 | 40 / 376 / 150.00 | 40 / 376 / 150.00 |
| Randomized (20 samples) | 4,671 | 4,676 | 79,498 | 0 | 40 / 312 / 106.55 | 40 / 312 / 106.55 |
| SHD sample 0 | 11,273 | 11,278 | 191,732 | 0 | 40 / 376 / 266.27 | 40 / 376 / 266.27 |
| SHD sample 1 | 9,386 | 9,391 | 159,653 | 0 | 40 / 376 / 272.90 | 40 / 376 / 272.90 |
| SHD sample 2 | 10,424 | 10,429 | 177,299 | 0 | 40 / 376 / 252.36 | 40 / 376 / 252.36 |
| **Total** | **35,786** | **35,811** | **608,817** | **0** | **40 / 376 / 243.01 weighted avg** | **40 / 376 / 243.01 weighted avg** |

Each fixture output was checked against all 16 independent integer-reference bytes and the original engine. Event metadata and all edge slots were compared between engines. The 25 extra outputs are five synthetic transactions run before each fixture: sample-end stale-payload clearing, active reset with an in-flight neighbor message, and held-valid-while-busy behavior. The active-reset case confirms no aborted output is emitted and that an old BRAM payload is invalid after reset. Directed fixture runs also exercise consecutive sample boundaries. The held-valid test changes input metadata while busy and withdraws valid before ready; neither engine accepts it early.

The directed fixture spans channel addresses 0 through 699, contains a 21-connected-edge event, repeated channel contexts, and five sample boundaries. The random fixture also spans 0 through 699 and has 20 sample boundaries. Each of the three SHD fixtures contains at least one 21-connected-edge event. The per-fixture check total consists of 17 checks per output (event/edge metadata plus 16 feature bytes), five synthetic busy-handshake checks and one active-reset output check. Total paired feature-byte comparisons were 572,976, including synthetic transactions. Reference-byte comparisons covered the 35,786 fixture events (572,576 bytes). No reference files were changed.

## Manual GUI Tcl Console recovery

`setup_conv2_bram_gui.tcl` is the manual alternative to the earlier `run_conv2_bram_gui.tcl`. It was syntax/path checked with a Tcl stub, but not executed inside Vivado because both automated GUI starts aborted at `start_gui` before sourcing Tcl. It refuses to use a different open project; close the current project without saving first, then source it. It creates or reopens only `gui_project/manual_<dataset>/conv2_bram_manual.xpr`, adds the golden and experimental engines plus the equivalence testbench, sets the actual Conv2 weight memory, and leaves the GUI open without launching simulation.

In the Vivado 2025.2 Tcl Console, set repository-local temporary storage first so generated C assembly does not use the nearly full `/tmp` tmpfs:

```tcl
set ::env(TMPDIR) /home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main/HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/tmp
set dataset directed
set event_count 32
source /home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main/HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/setup_conv2_bram_gui.tcl
launch_simulation -mode behavioral
run all
```

Confirm the console prints `CONV2_BRAM_EQUIV n=32 ... errors=0` and `$finish called`. Then close each simulation and configure the next fixture with these commands, one at a time:

```tcl
close_sim
tiny_conv2_bram_set_dataset random 4671
launch_simulation -mode behavioral
run all
close_sim
tiny_conv2_bram_set_dataset sample_0 11273
launch_simulation -mode behavioral
run all
close_sim
tiny_conv2_bram_set_dataset sample_1 9386
launch_simulation -mode behavioral
run all
close_sim
tiny_conv2_bram_set_dataset sample_2 10424
launch_simulation -mode behavioral
run all
```

Each successful fixture ends with `$finish` and reports its `CONV2_BRAM_EQUIV` line. Do not source the setup into the golden project; it intentionally refuses to modify another active project.

Commands used from the repository root (one XSim process at a time):

```sh
cd HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/cli_check
/opt/Xilinx/2025.2/Vivado/bin/xvlog -sv ../../../../../../HW/src/mnist_pkg.sv ../../../../../../HW/src/convolution_tiny_int8.sv ../conv2_context_memory_bram.sv ../convolution_tiny_int8_bram.sv ../tb_tiny_conv2_bram_equiv.sv
TMPDIR=/home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main/HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/tmp /opt/Xilinx/2025.2/Vivado/bin/xelab --mt off -debug typical -generic_top 'WEIGHTS_PATH=\"/home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main/HW/mem_tiny/conv_2_weights.mem\"' work.tb_tiny_conv2_bram_equiv -s conv2_bram_equiv
TMPDIR=/home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main/HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/tmp /opt/Xilinx/2025.2/Vivado/bin/xsim conv2_bram_equiv -runall -testplusarg BASE=/home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main/HW/verification/tiny_absolute_graph/directed -testplusarg REFS=/home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main/HW/verification/tiny_absolute_layers/directed -testplusarg N=32
```

Use the same final XSim command for `random` (4671), `sample_0` (11273), `sample_1` (9386) and `sample_2` (10424), changing both fixture directories and `N`. Final compile/elaboration and per-dataset logs are preserved in `results/functional_equivalence/`.

## Existing prototype synthesis evidence

The separate verified prototype in `../context_memory/` passed 18 checks and inferred 2 RAMB36E2 for 700×64 payload bits (937 LUT, 701 FF, zero LUTRAM, WNS +8.621 ns, runtime 56 s, peak RSS 3,768,964 KiB). Its figures are not directly subtractable from the complete engine.

## Remaining integration risk

The equivalence simulations establish the behavior of the copied engine against the original for the tested fixtures and synthetic reset/sample cases. OOC synthesis confirms two BRAM36 blocks for the context payload and gives resource and timing estimates. It does not establish placed-and-routed timing, board performance, or final integrated implementation behavior. Before integrating the memory architecture, subject it to the full Conv2 regression and then the relevant downstream-layer regressions. No golden module or wrapper has been changed.

## Experimental Conv2 OOC synthesis result

One OOC synthesis completed on 2026-12-28 in `results/synthesis/run_20261228_01/` using Vivado 2025.2, `xczu7ev-ffvc1156-2-e`, one thread, and `clock_10ns.xdc` (10 ns). The wrapper retained the original 6 GiB virtual-address limit and 300 s timeout, and set TMPDIR to the run's repository-local `tmp/` directory. The full command took 2:15.88; Vivado reports 93 s for `synth_design`. Peak RSS was 3,777,568 KiB, swap operations 0; tool-reported `synth_design` peak PSS was 3,547.843 MB and peak VSS 5,799.973 MB. No full-process peak VSS was recorded.

| Resource / timing | Final result |
|---|---:|
| LUTs / logic LUTs / LUTRAM | 4,100 / 4,100 / 0 |
| FFs | 1,860 |
| RAMB36E2 / RAMB18E2 / URAM | 3 / 0 / 0 |
| DSP48E2 | 3 |
| WNS / TNS at 10 ns | -8.140 ns / -1908.137 ns |
| Failing setup endpoints | 256 / 3,369 |
| Internal unconstrained endpoints | 0 |
| Inputs without input delays / outputs without output delays | 454 / 595 |
| Worst estimated data path | 18.035 ns (7.317 ns logic + 10.718 ns estimated route), 85 levels |
| Synthesis errors / critical warnings | 0 / 0 |

The final RAM report identifies `context_mem/payload_mem` as 700×64 bits and maps it into two RAMB36E2 blocks (1024×36 and 1024×28). The 44,800 payload bits were not expanded into FFs. The validity/address logic remains large: hierarchy assigns 3,918 LUTs and 701 FFs to `context_mem`, with no LUTRAM. The rest of the top is 182 LUTs, 1,159 FFs, one additional RAMB36E2 and three DSP48E2. The extra generated BRAM is not semantically named in the final RAM report. The preliminary ROM report labels `weight_words` as LUT and also lists `p_0_out` as LUT and Block RAM, so final weight-ROM attribution is ambiguous.

The critical path starts at `edges_reg_reg[3][dt][0]/C` and ends at `maxima_reg[0][0]/CE`. The listed path includes 36 CARRY8 cells and DSP arithmetic; 278 CARRY8 cells are used overall. The synthesis estimate fails the 10 ns constraint; this is not timing closure. `synth_design` completed with zero errors and zero critical warnings; its summary reports 24 warnings, mostly package-parameter notices. Timing and DRC reports add OOC clock-source and incomplete-connectivity warnings. The original Conv2 synthesis has no final reports, so exact area savings cannot be claimed. Full run metadata and reports are preserved beside this README.
