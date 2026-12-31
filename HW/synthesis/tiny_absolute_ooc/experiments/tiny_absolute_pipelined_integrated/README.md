# Pipelined Tiny graph-to-pool integration experiment

This isolated experiment uses the Phase 3A.4 pipelined BRAM INT8 engine in Conv2, Conv3, and Conv4 while retaining the verified graph frontend, Conv1, pooling, and parameters unchanged.

- `INTEGRATION_SUMMARY.md`: complete fixture regression, flow/reset results, latency, pooled captures, host-classifier comparison, and limitations.
- `tiny_graph_pool_absolute_pipelined.sv`: isolated integrated top.
- `tb_tiny_graph_pool_absolute_pipelined.sv`: paired BRAM-baseline/pipelined cascade transaction scoreboard against independent references.
- `tb_tiny_graph_pool_absolute_pipelined_flow_reset.sv`: shared-ready held-valid, reset, and pooled-output backpressure regression.
- `setup_pipelined_gui.tcl`: isolated Vivado GUI setup with no-wave logging and `xelab` single-threading property.
- `run_pipelined_full_regression_gui.tcl`: sequential five-fixture runner.
- `run_pipelined_shd_capture_gui.tcl`: refreshes the actual three SHD pooled captures.
- `verify_pipelined_pool_host.py`: C classifier comparison against integer and PyTorch references.
- `results/full_regression/`: compact fixture logs, actual pooled vectors, host JSON, and ignored local executable.

Vivado project and simulator databases are generated under ignored paths. Results are behavioral only; Phase 3A.5 did not run synthesis or FPGA implementation.

## Phase 3A.6 integrated synthesis

The complete pipelined graph-to-pool top synthesized without RTL changes.
See INTEGRATED_PIPELINED_SYNTHESIS_SUMMARY.md and the preserved reports, DCP,
hashes, and resource telemetry in results/synthesis/run_20261229_164807/.
Measured utilization is 30,852 LUTs, 13,852 FFs, 14 RAMB36E2 plus one
RAMB18E2, 43 DSP48E2, and 2,396 CARRY8. The global worst setup path is
mean-pool sum-to-output arithmetic (WNS −8.928 ns at a 10 ns constraint);
timing closure was not achieved. No placement, routing, bitstream, or device
run was performed.

To rerun the host-classifier comparison from a fresh checkout after capturing
pooled vectors, build the local executable from the tracked PS sources first:

    exp=HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated
    mkdir -p "$exp/results/full_regression"
    cc -O2 -std=c11 -Wall -Wextra -I SW/ps_classifier \
      SW/ps_classifier/tiny_classifier.c SW/ps_classifier/tiny_classifier_host.c \
      -lm -o "$exp/results/full_regression/tiny_classifier_host"
    python3 "$exp/verify_pipelined_pool_host.py"

The integrated OOC synthesis has a guarded shell runner:

    bash "$exp/run_integrated_pipelined_synth.sh" synth run_<unique-id>
    bash "$exp/run_integrated_pipelined_synth.sh" report "$exp/results/synthesis/run_<unique-id>"

It checks processes and resource headroom, uses one Vivado thread, a 6 GiB
virtual-memory ceiling, repository-local TMPDIR, and a 600-second bound. The
report mode reopens the saved DCP; it does not rerun synth_design.
