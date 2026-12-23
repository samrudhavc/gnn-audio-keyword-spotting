# Proposed commit groups

The 13 intentionally deleted `HW_GNN_ACCELERATOR/parameters` files are an
unrelated cleanup and must not be staged with these changes. Review all diffs.

1. Conv2 shared engine and reference foundation: `HW/src/convolution_tiny_int8.sv`,
   `HW/src/tiny_graph_conv2.sv`, `HW/tb/tb_tiny_int8.sv`,
   `HW/tb/tb_tiny_int8_reset.sv`, `HW/tb/tb_tiny_int8_context.sv`, `HW/tb/tb_tiny_int8_arithmetic.sv`,
   `HW/tb/tb_tiny_graph_conv2.sv`, `SW/verify_tiny_checkpoint_all.py`,
   `SW/tiny_four_layer_reference.py`, and selected generated Conv2 references.
2. Conv3: `HW/src/tiny_graph_conv3.sv`, `HW/tb/tb_tiny_graph_conv3.sv`,
   and selected generated Conv3 references.
3. Conv4: `HW/src/tiny_graph_conv4.sv`, `HW/tb/tb_tiny_graph_conv4.sv`,
   and selected generated Conv4 references.
4. Complete integration: `HW/tb/tb_tiny_graph_conv4_reset.sv`,
   `HW/tb/tb_tiny_graph_conv4_flow.sv`, `HW/verification/tiny_four_layer/REPORT.md`,
   `HW/verification/tiny_four_layer/COMMIT_CANDIDATES.md`,
   `HW/verification/tiny_four_layer/run_graph_conv4.sh`,
   `HW/verification/tiny_four_layer/vivado_four_layer.tcl`,
   `HW/verification/tiny_four_layer/test_vivado_copy.tcl`, and the targeted
   `.gitignore` additions.

The reference generator emits Conv2--4 files together. For independent
reproducibility without the local SHD dataset, explicitly include the relevant
`conv2.mem`, `conv3.mem` and `conv4.mem` files under `directed`, `random`,
`integrated_directed`, and `sample_0`--`sample_2` as appropriate, after review
of repository size and data provenance. Their corresponding input event/edge
and Conv1 reference files are already tracked in `tiny_conv1_work`.

Do not add `sim*/`, `gui_project/`, XSim-generated files, logs, checkpoints,
datasets or the Python environment. The trained Tiny checkpoint and all four
weight memories are already tracked. Do not use `git add .`.
