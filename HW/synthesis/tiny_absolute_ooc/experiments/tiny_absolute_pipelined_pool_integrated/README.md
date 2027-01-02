# Phase 3B.5 integrated pipelined pooling experiment

This isolated experiment copies the protected Phase 3A pipelined INT8 graph-to-pool top and changes only the copied top's module name and pooling instance: `tiny_mean_pool` becomes `tiny_mean_pool_pipelined`. The protected top and both original pooling modules remain unchanged.

Run from the timing worktree root with the Vivado 2025.2 environment and desktop display available:

```bash
bash HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/run_integrated_pool_gui.sh fixture directed rerun01
bash HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/run_integrated_pool_gui.sh pool_reset_phases unused rerun01
bash HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/run_integrated_pool_gui.sh flow_reset unused rerun01
bash HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/run_integrated_pool_gui.sh fixture random rerun01
TINY_POOL_TIMEOUT=600 bash HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/run_integrated_pool_gui.sh fixture sample_0 rerun01
TINY_POOL_TIMEOUT=600 bash HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/run_integrated_pool_gui.sh fixture sample_1 rerun01
TINY_POOL_TIMEOUT=600 bash HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/run_integrated_pool_gui.sh fixture sample_2 rerun01
```

The runner refuses to overwrite a run directory, uses repository-local `TMPDIR`, turns off elaboration threading, uses an empty waveform Tcl, and launches one GUI/XSim job per command. Long SHD runs need a 600-second bound on this host. Generated Vivado projects and temporary files live beneath `results/`.

See [PHASE3B5_FULL_REGRESSION_SUMMARY.md](PHASE3B5_FULL_REGRESSION_SUMMARY.md) for the actual results and limitations.
