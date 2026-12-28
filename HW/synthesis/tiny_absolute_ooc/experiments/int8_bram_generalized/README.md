# Generalized BRAM-backed Tiny INT8 engine experiment

This directory contains an isolated, parameterized packed context-memory module and INT8 convolution engine for Tiny Conv2/3/4. It does not replace `HW/src/convolution_tiny_int8.sv`, the absolute layer wrappers, or the already verified/synthesized Conv2 experiment in `../conv2_bram/`.

## Functional implementation

- `tiny_context_memory_bram_param.sv`: depth/width-parameterized payload memory, synchronous registered read, full-word write, read-first collision semantics, separate validity vector, no payload reset.
- `convolution_tiny_int8_bram_generalized.sv`: experimental shared layer engine. `INPUT_FEATURES` determines the context width (8, 16, or 32 bytes) while the golden arithmetic and FSM schedule remain unchanged.
- `tb_context_memory_bram_param.sv`: context-store test at DATA_WIDTH 64, 128, and 256.
- `tb_int8_bram_generalized_equiv.sv`: compares the original engine and generalized engine against the integer reference for a selected layer/fixture.
- `tb_int8_bram_generalized_handshake.sv`: cycle-level ready/busy and valid comparison, acceptance/output accounting, active and idle reset, held-valid, context clear, and stale-payload tests.
- `setup_gui_project.tcl`, `run_gui_matrix.tcl`, and `launch_gui_matrix.tcl`: isolated Vivado GUI setup and serial regression launch.
- `VERIFICATION_SUMMARY.md`: per-fixture checks, resource-independent functional results, parameter values, hashes, limitations, and future Conv3/Conv4 synthesis profile proposals.
- `synth_generalized_int8.tcl` and `run_generalized_synth.sh`: serial, profile-driven OOC synthesis for Conv2, Conv3, and Conv4 with the configured part, thread, timeout, virtual-memory limit, repository-local `TMPDIR`, and per-run reports.
- `SYNTHESIS_SUMMARY.md`: final resource, context-memory mapping, timing, runtime, hash, and comparison results for all three profiles.

## Run the complete matrix

Vivado 2025.2 GUI-launched XSim is the verified runtime for this workspace. Run one Vivado process only. From the repository root:

```bash
source /opt/Xilinx/2025.2/Vivado/settings64.sh
vivado -mode gui -source HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/launch_gui_matrix.tcl
```

The startup script creates an isolated project at `gui_project/`, sets `xsim.elaborate.mt_level off` (with no duplicate `xelab -mt` option), and serially runs the three memory-width tests, then Conv2, Conv3, and Conv4 against directed, 20-sample randomized, and SHD samples 0–2, followed by the handshake/reset test. All paths point to repository fixtures and the actual golden weight memories. Successful tests call `$finish`; watchdogs remain enabled.

Direct CLI `xvlog` and `xelab --mt off` compile/elaboration work. Direct `xsim -runall` currently fails in the XSim Tcl runtime before executing the testbench (`unexpected exception when evaluating tcl command`); preserve that distinction and use the GUI path until the CLI runtime issue is resolved. The failed direct runs are in `logs/`; the complete passing GUI transcript is `results/functional_gui/vivado_gui_matrix.log` and its extracted pass lines are in `results/functional_gui/summary_lines.txt`.

## Verified result

The three memory configurations passed 10 checks each. The 15 layer/fixture runs processed 35,786 events per layer, with every event accepted and returned. Each byte matched both the golden shared engine and the independent software reference: 4,008,032 comparisons per path, zero differences. The separate handshake/reset test passed 551 checks with 10 accepted, 9 completed, and one active-reset-aborted transaction. Combined: 61,661,217 checks, zero errors. See the detailed result table and explicit verification limits in `VERIFICATION_SUMMARY.md`.

## Generated files and synthesis status

`cli/`, `tmp/`, `logs/`, and `gui_project/` contain generated compile/elaboration files, XSim run logs, and Vivado project/simulation caches. Keep them out of source-control staging. The generalized Conv2, Conv3, and Conv4 OOC runs completed sequentially. Their context payloads mapped to 2 RAMB36E2, 4 RAMB36E2, and 7 RAMB36E2 plus 1 RAMB18E2. All three have negative setup slack at the initial 10 ns constraint; no timing closure is claimed. Per-profile reports are preserved under `results/synthesis/` and summarized in `SYNTHESIS_SUMMARY.md`.
