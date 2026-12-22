# Tiny graph and Conv1 commit candidates

The selected baseline, reference memories and synthesis reports are staged for review; this is not a staging
command. Several graph RTL files, the MAC, the existing graph testbenches, and
the Tiny checkpoint are already tracked and unchanged. Check `git status`
again before any later commit.

## New implementation and testbenches

- `HW/src/convolution_tiny_conv1.sv`
- `HW/src/tiny_graph_conv1.sv`
- `HW/tb/tb_convolution_tiny_conv1.sv`
- `HW/tb/tb_tiny_conv1_reset.sv`
- `HW/tb/tb_tiny_graph_conv1.sv`
- `HW/tb/tb_tiny_graph_conv1_reset.sv`
- `HW/tb/tb_tiny_mac_boundaries.sv`
- `HW/tb/tb_generate_graph_tiny_shd.sv` (previously verified graph regression)
- `HW/mem_tiny/conv_1_weights.mem`

`HW/tb/tb_tiny_conv1_model_rounding.sv` intentionally fails when compared to
PyTorch's float32 value; include only if its expected-failure status is made
explicit in the project's test runner. It is not an integer-RTL regression.
Conv2-4 weight files are outside the current Conv1 scope.

## Reference generation and numerical analysis

- `SW/export_fpga_weights_tiny.py`
- `SW/tiny_conv1_integer_reference.py`
- `SW/generate_tiny_conv1_directed.py`
- `SW/generate_tiny_integrated_directed.py`
- `SW/generate_tiny_conv1_random_reference.py`
- `SW/diagnose_tiny_conv1_fidelity.py`
- `SW/generate_tiny_shd_tb.py` (original graph reference generator)

The checkpoint is already tracked. The local compiled `edge_generator*.so` is
ignored and platform-specific; reproducing graph references requires the
project's C++ extension to be built from its corresponding source. Real SHD
datasets are ignored and are required to regenerate SHD sample inputs.

## Verification records and small, explicit project scripts

- `HW/verification/tiny_conv1_work/REPORT.md`
- `HW/verification/tiny_conv1_work/COMMIT_CANDIDATES.md`
- `HW/verification/tiny_conv1_work/vivado_add_integration.tcl`
- `HW/verification/tiny_conv1_work/synth_ooc.tcl`
- `HW/verification/tiny_conv1_work/test_vivado_setup.tcl`
- `HW/verification/tiny_conv1_work/test_vivado_existing_copy.tcl`
- `HW/verification/tiny_graph/shd/metadata.txt`

The testbenches require reference `.mem` files. For reproducible tests without
requiring the dataset or rebuilding the extension, consider explicitly adding
the four files (`events.mem`, `edges.mem`, `features.mem`, `integer.mem`) from
each of `HW/verification/tiny_conv1_work/{directed,integrated_directed,random,sample_0,sample_1,sample_2}`.
The sample `pytorch.mem` files are optional separate comparison evidence.
The existing graph SHD test also requires the three `shd_*.mem` files under
`HW/verification/tiny_graph/shd/`. Review size, data provenance, and repository
policy before committing derived SHD vectors.

## Exclude

Do not stage `xsim.dir/`, `.Xil/`, `*.pb`, simulation waveforms, temporary
directories, disposable Vivado projects (`gui_check*`, `project_copy`),
Vivado logs/journals/crash dumps, `synthesis/` generated outputs, backups,
datasets, or the Python environment. Do not stage all of `HW/verification/`
or use `git add .`; select reviewed files explicitly. Existing large untracked
directories and unrelated files require separate review and are not covered by
this list.

The selected reference memories and `synthesis_reports/{utilization,timing_summary,drc}.rpt` are included in the staged baseline. Generated synthesis checkpoints and logs remain excluded.
