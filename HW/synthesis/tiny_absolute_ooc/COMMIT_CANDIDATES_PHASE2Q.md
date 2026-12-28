# Phase 2Q commit candidate manifest

This manifest scopes the complete verified BRAM-backed Tiny accelerator and the compact evidence needed to reproduce or review it. It intentionally excludes the integrated DCP (preserved locally by its SHA-256 in the timing recovery report), generated Vivado projects/caches, simulator databases, temporary directories, broad logs/path dumps, duplicate checkpoint files, and the unrelated `HW_GNN_ACCELERATOR` deletions.

Explicit payload files: **252**, plus this manifest (**253 total**). Estimated
total staged size is about **21.61 MiB**.

## Explicit candidate paths

- `.gitignore`
- `HW/src/tiny_graph_pool_absolute.sv`
- `HW/src/tiny_mean_pool.sv`
- `HW/synthesis/tiny_absolute_ooc/COMMIT_CANDIDATES_PHASE2Q.md`
- `HW/synthesis/tiny_absolute_ooc/README.md`
- `HW/synthesis/tiny_absolute_ooc/clock_10ns.xdc`
- `HW/synthesis/tiny_absolute_ooc/clock_10ns_mac_io_delays.xdc`
- `HW/synthesis/tiny_absolute_ooc/experiments/context_memory/README.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/context_memory/results/conv2_700x64_bram/drc.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/context_memory/results/conv2_700x64_bram/ram_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/context_memory/results/conv2_700x64_bram/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/context_memory/results/conv2_700x64_bram/run_metadata.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/context_memory/results/conv2_700x64_bram/timing_summary.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/context_memory/results/conv2_700x64_bram/utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/context_memory/run_context_memory_gui.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/context_memory/run_context_memory_ooc.sh`
- `HW/synthesis/tiny_absolute_ooc/experiments/context_memory/synth_context_memory.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/context_memory/tb_tiny_context_memory_bram.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/context_memory/tiny_context_memory_bram.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/README.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/VERIFICATION_SUMMARY.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/conv2_context_memory_bram.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/convolution_tiny_int8_bram.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/results/synthesis/run_20261228_01/drc.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/results/synthesis/run_20261228_01/ram_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/results/synthesis/run_20261228_01/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/results/synthesis/run_20261228_01/run_metadata.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/results/synthesis/run_20261228_01/timing_summary.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/results/synthesis/run_20261228_01/utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/results/synthesis/run_20261228_01/utilization_hierarchical.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/run_conv2_bram_gui.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/run_conv2_bram_synth.sh`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/setup_conv2_bram_gui.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/synth_conv2_bram.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/conv2_bram/tb_tiny_conv2_bram_equiv.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/README.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/SYNTHESIS_SUMMARY.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/VERIFICATION_SUMMARY.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/convolution_tiny_int8_bram_generalized.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/launch_gui_matrix.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv2/run_20261228_01/drc.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv2/run_20261228_01/ram_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv2/run_20261228_01/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv2/run_20261228_01/timing_summary.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv2/run_20261228_01/utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv2/run_20261228_01/utilization_hierarchical.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv3/run_20261228_01/drc.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv3/run_20261228_01/ram_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv3/run_20261228_01/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv3/run_20261228_01/timing_summary.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv3/run_20261228_01/utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv3/run_20261228_01/utilization_hierarchical.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv4/run_20261228_01/drc.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv4/run_20261228_01/ram_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv4/run_20261228_01/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv4/run_20261228_01/timing_summary.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv4/run_20261228_01/utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/results/synthesis/conv4/run_20261228_01/utilization_hierarchical.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/run_generalized_synth.sh`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/run_gui_matrix.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/setup_gui_project.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/synth_generalized_int8.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/tb_context_memory_bram_param.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/tb_int8_bram_generalized_equiv.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/tb_int8_bram_generalized_handshake.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/tiny_context_memory_bram_param.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/BASELINE_SHA256SUMS.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/FULL_REGRESSION_SUMMARY.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/INTEGRATED_SYNTHESIS_SUMMARY.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/INTEGRATED_TIMING_RECOVERY_SUMMARY.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/INTEGRATION_SUMMARY.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/README.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/actual_pooled/sample_0_bram_rtl.mem`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/actual_pooled/sample_1_bram_rtl.mem`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/actual_pooled/sample_2_bram_rtl.mem`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/actual_pooled_host_classifier.json`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/report_conv1_core_timing.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/report_integrated_checkpoint.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/clock_information.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/clock_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/conv1_preflight.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/conv1_resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/conv1_run_status.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/drc.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/hierarchy_timing_status.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/hold_timing_summary_preroute.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/methodology.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/ram_utilization_from_checkpoint.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/report_preflight.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/report_resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/report_run_status.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/setup_timing_summary.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/synth_preflight.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/synth_resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/synth_run_status.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/timing_constraint_coverage.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/timing_conv1_core.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/timing_conv2.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/timing_conv3.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/timing_conv4.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/timing_exceptions.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/timing_graph_edge.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/timing_graph_feature.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/timing_mean_pool.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/timing_top_control.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/utilization_from_checkpoint.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/utilization_hierarchical_from_checkpoint.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/run_directed_gui.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/run_full_regression_gui.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/run_integrated_ooc.sh`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/run_integrated_recovery.sh`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/run_shd_resume_gui.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/setup_integrated_gui.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/synth_integrated_checkpoint.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/synth_integrated_ooc.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/tb_tiny_graph_pool_absolute_bram.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/tb_tiny_graph_pool_absolute_bram_flow_reset.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/tiny_graph_pool_absolute_bram.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/verify_bram_pool_host.py`
- `HW/synthesis/tiny_absolute_ooc/results/MODULE_SUMMARY.md`
- `HW/synthesis/tiny_absolute_ooc/results/convolution_tiny_conv1/drc.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/convolution_tiny_conv1/ram_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/convolution_tiny_conv1/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/results/convolution_tiny_conv1/run_metadata.md`
- `HW/synthesis/tiny_absolute_ooc/results/convolution_tiny_conv1/timing_summary.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/convolution_tiny_conv1/utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/convolution_tiny_int8_conv2/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/results/convolution_tiny_int8_conv2/run_metadata.md`
- `HW/synthesis/tiny_absolute_ooc/results/edges_gen_tiny/drc.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/edges_gen_tiny/ram_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/edges_gen_tiny/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/results/edges_gen_tiny/run_metadata.md`
- `HW/synthesis/tiny_absolute_ooc/results/edges_gen_tiny/timing_summary.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/edges_gen_tiny/utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/feature_gen_tiny_absolute/drc.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/feature_gen_tiny_absolute/ram_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/feature_gen_tiny_absolute/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/results/feature_gen_tiny_absolute/run_metadata.md`
- `HW/synthesis/tiny_absolute_ooc/results/feature_gen_tiny_absolute/timing_summary.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/feature_gen_tiny_absolute/utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/generate_graph_tiny_absolute/drc.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/generate_graph_tiny_absolute/ram_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/generate_graph_tiny_absolute/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/results/generate_graph_tiny_absolute/run_metadata.md`
- `HW/synthesis/tiny_absolute_ooc/results/generate_graph_tiny_absolute/timing_summary.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/generate_graph_tiny_absolute/utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/tiny_mean_pool/SYNTHESIS_SUMMARY.md`
- `HW/synthesis/tiny_absolute_ooc/results/tiny_mean_pool/run_20261228_01/drc.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/tiny_mean_pool/run_20261228_01/ram_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/tiny_mean_pool/run_20261228_01/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/results/tiny_mean_pool/run_20261228_01/run_metadata.md`
- `HW/synthesis/tiny_absolute_ooc/results/tiny_mean_pool/run_20261228_01/timing_summary.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/tiny_mean_pool/run_20261228_01/utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/tiny_mean_pool/run_20261228_01/utilization_hierarchical.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/vector_multiplication_tiny/drc.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/vector_multiplication_tiny/ram_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/vector_multiplication_tiny/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/results/vector_multiplication_tiny/run_metadata.md`
- `HW/synthesis/tiny_absolute_ooc/results/vector_multiplication_tiny/timing_characterization/constrained_io/drc.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/vector_multiplication_tiny/timing_characterization/constrained_io/ram_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/vector_multiplication_tiny/timing_characterization/constrained_io/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/results/vector_multiplication_tiny/timing_characterization/constrained_io/run_metadata.md`
- `HW/synthesis/tiny_absolute_ooc/results/vector_multiplication_tiny/timing_characterization/constrained_io/timing_summary.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/vector_multiplication_tiny/timing_characterization/constrained_io/utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/vector_multiplication_tiny/timing_summary.rpt`
- `HW/synthesis/tiny_absolute_ooc/results/vector_multiplication_tiny/utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/run_mean_pool_ooc.sh`
- `HW/synthesis/tiny_absolute_ooc/run_ooc.sh`
- `HW/synthesis/tiny_absolute_ooc/synth_mean_pool_ooc.tcl`
- `HW/synthesis/tiny_absolute_ooc/synth_ooc.tcl`
- `HW/tb/tb_tiny_mean_pool.sv`
- `HW/tb/tb_tiny_mean_pool_sum_overflow.sv`
- `HW/verification/tiny_absolute_graph/directed/edges.mem`
- `HW/verification/tiny_absolute_graph/directed/events.mem`
- `HW/verification/tiny_absolute_graph/directed/features.mem`
- `HW/verification/tiny_absolute_graph/directed/features_historical.mem`
- `HW/verification/tiny_absolute_graph/directed/features_pytorch.mem`
- `HW/verification/tiny_absolute_graph/directed/integer.mem`
- `HW/verification/tiny_absolute_graph/directed_03/edges.mem`
- `HW/verification/tiny_absolute_graph/directed_03/events.mem`
- `HW/verification/tiny_absolute_graph/directed_03/features.mem`
- `HW/verification/tiny_absolute_graph/directed_03/features_historical.mem`
- `HW/verification/tiny_absolute_graph/directed_03/features_pytorch.mem`
- `HW/verification/tiny_absolute_graph/directed_03/integer.mem`
- `HW/verification/tiny_absolute_graph/directed_03/metadata.json`
- `HW/verification/tiny_absolute_graph/random/edges.mem`
- `HW/verification/tiny_absolute_graph/random/events.mem`
- `HW/verification/tiny_absolute_graph/random/features.mem`
- `HW/verification/tiny_absolute_graph/random/features_historical.mem`
- `HW/verification/tiny_absolute_graph/random/features_pytorch.mem`
- `HW/verification/tiny_absolute_graph/random/integer.mem`
- `HW/verification/tiny_absolute_graph/sample_0/edges.mem`
- `HW/verification/tiny_absolute_graph/sample_0/events.mem`
- `HW/verification/tiny_absolute_graph/sample_0/features.mem`
- `HW/verification/tiny_absolute_graph/sample_0/features_historical.mem`
- `HW/verification/tiny_absolute_graph/sample_0/features_pytorch.mem`
- `HW/verification/tiny_absolute_graph/sample_0/integer.mem`
- `HW/verification/tiny_absolute_graph/sample_0/metadata.json`
- `HW/verification/tiny_absolute_graph/sample_1/edges.mem`
- `HW/verification/tiny_absolute_graph/sample_1/events.mem`
- `HW/verification/tiny_absolute_graph/sample_1/features.mem`
- `HW/verification/tiny_absolute_graph/sample_1/features_historical.mem`
- `HW/verification/tiny_absolute_graph/sample_1/features_pytorch.mem`
- `HW/verification/tiny_absolute_graph/sample_1/integer.mem`
- `HW/verification/tiny_absolute_graph/sample_1/metadata.json`
- `HW/verification/tiny_absolute_graph/sample_2/edges.mem`
- `HW/verification/tiny_absolute_graph/sample_2/events.mem`
- `HW/verification/tiny_absolute_graph/sample_2/features.mem`
- `HW/verification/tiny_absolute_graph/sample_2/features_historical.mem`
- `HW/verification/tiny_absolute_graph/sample_2/features_pytorch.mem`
- `HW/verification/tiny_absolute_graph/sample_2/integer.mem`
- `HW/verification/tiny_absolute_graph/sample_2/metadata.json`
- `HW/verification/tiny_absolute_graph/vivado_absolute_recovery.tcl`
- `HW/verification/tiny_absolute_layers/directed/conv2.mem`
- `HW/verification/tiny_absolute_layers/directed/conv3.mem`
- `HW/verification/tiny_absolute_layers/directed/conv4.mem`
- `HW/verification/tiny_absolute_layers/directed_03/conv2.mem`
- `HW/verification/tiny_absolute_layers/directed_03/conv3.mem`
- `HW/verification/tiny_absolute_layers/directed_03/conv4.mem`
- `HW/verification/tiny_absolute_layers/random/conv2.mem`
- `HW/verification/tiny_absolute_layers/random/conv3.mem`
- `HW/verification/tiny_absolute_layers/random/conv4.mem`
- `HW/verification/tiny_absolute_layers/sample_0/conv2.mem`
- `HW/verification/tiny_absolute_layers/sample_0/conv3.mem`
- `HW/verification/tiny_absolute_layers/sample_0/conv4.mem`
- `HW/verification/tiny_absolute_layers/sample_1/conv2.mem`
- `HW/verification/tiny_absolute_layers/sample_1/conv3.mem`
- `HW/verification/tiny_absolute_layers/sample_1/conv4.mem`
- `HW/verification/tiny_absolute_layers/sample_2/conv2.mem`
- `HW/verification/tiny_absolute_layers/sample_2/conv3.mem`
- `HW/verification/tiny_absolute_layers/sample_2/conv4.mem`
- `HW/verification/tiny_absolute_pool/classifier_reference.json`
- `HW/verification/tiny_absolute_pool/directed/pooled.mem`
- `HW/verification/tiny_absolute_pool/directed_03/pooled.mem`
- `HW/verification/tiny_absolute_pool/random/pooled.mem`
- `HW/verification/tiny_absolute_pool/sample_0/pooled.mem`
- `HW/verification/tiny_absolute_pool/sample_1/pooled.mem`
- `HW/verification/tiny_absolute_pool/sample_2/pooled.mem`
- `HW/verification/tiny_pool/classifier_params.h`
- `HW/verification/tiny_pool/directed/events.mem`
- `HW/verification/tiny_pool/directed/pooled.mem`
- `SW/configs/digits_tiny_aug_absolute.yaml`
- `SW/data/edge_generator_absolute.cpp`
- `SW/data/edge_generator_absolute.py`
- `SW/evaluate_tiny_integer_shd.py`
- `SW/export_fpga_weights_tiny.py`
- `SW/generate_tiny_absolute_references.py`
- `SW/generate_tiny_pool_directed.py`
- `SW/generate_tiny_pool_reference.py`
- `SW/tiny_four_layer_reference.py`
- `SW/verify_tiny_absolute_rtl_classifier.py`
- `VIVADO/Tiny_Absolute_Verification/Tiny_Absolute_Graph_Pool.wcfg`
- `VIVADO/Tiny_Absolute_Verification/Tiny_Absolute_Layer_Debug.wcfg`

## Deliberately excluded

- `HW/synthesis/**/gui_project/`, XSim `.wdb`, `xsim.dir`, `.Xil`, `tmp_*`, CLI scratch, `*.jou`, and `*.log` artifacts.
- The 9.5 MiB post-synthesis DCP; keep as a separate binary artifact and verify it using the recorded SHA-256.
- 5 MiB integrated worst-path dump and other multi-megabyte critical-path reports; compact timing summaries plus scoped critical hierarchy reports are included.
- Duplicate checkpoint/export copies, full historical accuracy diagnosis outputs, old relative-feature pool top/testbench, `GNN_HARDWARE_ZCU104/`, and `xsc.pb`.
- All 13 intentional tracked deletions under the obsolete `HW_GNN_ACCELERATOR` directory.

The two selected waveform files contain the producing checkout's absolute
Vivado object paths. The Tcl setup scripts derive RTL and fixture paths from
the repository location; recreate the waveforms if the checkout moves.
Vivado-generated text reports in the payload have only trailing spaces and
extra blank lines at EOF trimmed for a clean Git whitespace check; report
values, ordering, and content are unchanged.

## Proposed Git identifiers

- Commit message: `Preserve verified BRAM-backed Tiny accelerator baseline`
- Annotated tag: `tiny-absolute-bram-integrated-verified-v1`
- The existing `tiny-absolute-rtl-verified-v1` tag remains on original golden
  commit `46c462ed1dfd25086ad23c46fab61f271ab4cd83`.

## DCP preserved separately

- Local path:
  `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512/tiny_graph_pool_absolute_bram_synth.dcp`
- Size: 9,939,913 bytes (9.48 MiB).
- SHA-256: `9ee78128a023a080312c86a68f4b704fc8ceed6a302a7cfb53eb0a22ae9a1b26`.
- Source baseline: golden commit `46c462ed1dfd25086ad23c46fab61f271ab4cd83` plus the listed experimental BRAM context/engine and integrated top.
- Vivado 2025.2 build 6299465; `xczu7ev-ffvc1156-2-e`; 10 ns `clk` constraint.
- Reopen and regenerate reports without synthesis:

  ```bash
  HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/run_integrated_recovery.sh report \
    HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/recovery_20261228_210512
  ```

The DCP is deliberately not in the staged paths. With no repository LFS
policy, preserve this generated 9.48 MiB file in the current run directory
and a separate dated backup with the checksum above rather than adding a
tool-generated checkpoint to normal Git history.
