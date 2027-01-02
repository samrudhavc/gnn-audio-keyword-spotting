# Phase 3B.7 preservation candidate

## Identity and approval boundary

- Parent / expected HEAD: `29984618b8c27cd5c2331b519bd9aa4de792ab0c`.
- Branch: `fedora_tiny_timing_dev`.
- Existing protected tags: `tiny-absolute-rtl-verified-v1` → `46c462ed1dfd25086ad23c46fab61f271ab4cd83`; `tiny-absolute-bram-integrated-verified-v1` → `1a6ed2b39145cb7a26ec6261d585148b23fc0cb4`; `tiny-absolute-pipelined-integrated-verified-v1` → `29984618b8c27cd5c2331b519bd9aa4de792ab0c`.
- Proposed commit message: `Preserve verified integrated pipelined mean pooling baseline`.
- Proposed annotated tag: `tiny-absolute-pipelined-pool-integrated-verified-v1`.
- The proposed commit and tag have not been created. This inventory is the exact staging allowlist.

## Candidate inventory

The Phase 3B payload consists of 149 files totaling 6,398,659 bytes. The two preservation documents are added to that payload. The explicit candidate paths are:

- `HW/synthesis/tiny_absolute_ooc/COMMIT_CANDIDATES_PHASE3B7.md`
- `HW/synthesis/tiny_absolute_ooc/PHASE3B7_SHA256SUMS.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/.gitignore`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/POOL_CRITICAL_PATH_INVESTIGATION.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/POOL_PIPELINE_IMPLEMENTATION_SUMMARY.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/POOL_PIPELINE_SYNTHESIS_SUMMARY.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/POOL_PIPELINE_VERIFICATION_SUMMARY.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/fixtures/verification_fixture_manifest.json`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/full_profile_overflow/run_overflow_gui.sh`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/full_profile_overflow/run_overflow_gui.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/full_profile_overflow/tb_tiny_mean_pool_full_overflow.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/generate_pool_verification_fixtures.py`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/monitor_vivado_memory.py`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/full_profile_overflow/results/run_full_profile_overflow/vivado.log`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/check_timing.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/clocks.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/drc.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/logic_levels.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/methodology.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/ram_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_accum_to_divider.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_channel_issue.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_channel_retirement.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_count_to_divider.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_denominator_to_rounding.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_0_denominator.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_0_remainder.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_1_denominator.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_1_remainder.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_2_denominator.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_2_remainder.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_3_denominator.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_3_remainder.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_4_denominator.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_4_remainder.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_5_denominator.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_5_remainder.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_6_denominator.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_6_remainder.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_7_denominator.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_stage_7_remainder.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_divider_to_rounding.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_output_control.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_remainder_to_rounding.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/scope_sum_accumulation.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/timing_summary_hold.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/timing_summary_setup.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/utilization_hierarchical.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/worst_hold_paths.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/worst_setup_paths.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/run_status.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/synthesis_session/run_status.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_phase3b4_pool_retry1/synthesis_session/vivado.log`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/report_pipelined_pool_checkpoint.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/memory_telemetry.tsv`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/preflight.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/checkpoint_identity.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/reports/sequential_cell_inventory.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/telemetry_summary.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/results/synthesis/run_20270101_phase3b4_pool_retry1/report_session_20270101_112656/vivado.log`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/results/synthesis/run_20270101_phase3b4_pool_retry1/synthesis_session/memory_telemetry.tsv`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/results/synthesis/run_20270101_phase3b4_pool_retry1/synthesis_session/preflight.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/results/synthesis/run_20270101_phase3b4_pool_retry1/synthesis_session/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/results/synthesis/run_20270101_phase3b4_pool_retry1/synthesis_session/telemetry_summary.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/run_pipelined_pool_ooc.sh`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/run_pool_pipeline_gui.sh`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/run_pool_pipeline_gui.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/synth_pipelined_pool_checkpoint.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/tb_tiny_bounded_divider_full.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/tb_tiny_bounded_divider_pipelined.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/tb_tiny_mean_pool_fixture_regression.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/tb_tiny_mean_pool_pipelined_equiv.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/tb_tiny_mean_pool_pipelined_stress.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/tiny_bounded_divider_pipelined.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/tiny_mean_pool_pipelined.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/validate_bounded_divider.py`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/INTEGRATED_PIPELINED_POOL_SYNTHESIS_SUMMARY.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/PHASE3B5_FULL_REGRESSION_SUMMARY.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/PHASE3B5_HOST_CLASSIFIER_SHA256SUMS.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/PHASE3B5_HOST_CLASSIFIER_SUMMARY.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/README.md`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/integrated_pool_comparison.csv`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/integrated_pool_comparison.json`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/no_wave.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/flow_reset/vivado.log`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/full_regression/directed_retry01/vivado.log`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/full_regression/random/vivado.log`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/full_regression/sample_0/vivado.log`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/full_regression/sample_0_retry600/vivado.log`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/full_regression/sample_1/vivado.log`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/full_regression/sample_2/vivado.log`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/pool_reset_phases_verify_tokens/vivado.log`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/clock_information.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/clock_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/drc.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/hold_timing_summary_preroute.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/methodology.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/ram_utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/report_session_20270101_204717/run_status.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/report_session_20270101_205027/run_status.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/setup_timing_summary.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/synthesis_session/run_status.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/synthesis_session/vivado.log`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/timing_constraint_coverage.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/timing_conv1.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/timing_conv2.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/timing_conv3.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/timing_conv4.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/timing_exceptions.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/timing_graph_feature.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/timing_pool_all.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/timing_pool_divider.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/timing_pool_divider_bit_stages.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/timing_pool_retirement.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/utilization.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/portable_artifacts/phase3b7_normalized/results/synthesis/run_20270101_01/utilization_hierarchical.rpt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/report_integrated_pool_checkpoint.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/fixture_matrix.csv`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/full_regression/directed/vivado.log`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/host_classifier/phase3b5_host_classifier.json`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/pool_captures/directed_pipelined_pool.mem`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/pool_captures/random_pipelined_pool.mem`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/pool_captures/sample_0_pipelined_pool.mem`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/pool_captures/sample_1_pipelined_pool.mem`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/pool_captures/sample_2_pipelined_pool.mem`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/report_session_20270101_204717/memory_telemetry.tsv`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/report_session_20270101_204717/preflight.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/report_session_20270101_204717/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/report_session_20270101_204717/telemetry_summary.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/report_session_20270101_204717/vivado.log`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/report_session_20270101_205027/memory_telemetry.tsv`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/report_session_20270101_205027/preflight.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/report_session_20270101_205027/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/report_session_20270101_205027/telemetry_summary.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/report_session_20270101_205027/vivado.log`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/scoped_timing_status.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/synthesis_session/memory_telemetry.tsv`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/synthesis_session/preflight.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/synthesis_session/resource_usage.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/synthesis_session/telemetry_summary.txt`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/run_integrated_pool_gui.sh`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/run_integrated_pool_ooc.sh`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/setup_integrated_pool_gui.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/synth_integrated_pool_checkpoint.tcl`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/tb_pool_reset_phases.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/tb_tiny_graph_pool_absolute_pipelined_pool.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/tb_tiny_graph_pool_absolute_pipelined_pool_flow_reset.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/tiny_graph_pool_absolute_pipelined_pool.sv`
- `HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/verify_phase3b5_pool_host.py`

## Preserved evidence

Phase 3B.1 mathematical validation recorded 689,775 checks, zero errors. Phase 3B.2 established an eight-cycle divider, one-cycle divider initiation interval, and 73-cycle pool finalization versus 64 cycles in the original. Phase 3B.3 recorded 4,669,129 checks with zero errors across the divider and five immutable pooling fixtures; it covered all 16,384 denominators and a maximum valid sum of 4,177,920. Phase 3B.5 verified full-profile overflow and the complete live accelerator: 35,786 events, 28 samples, 454,047 edges, 76,568,236 checks, and 8,592,224 combined independent-reference byte comparisons, with zero errors. The actual five pooled captures are included. The host classifier report records 1,470 checks, zero numerical errors, maximum logit difference 7.6571e-6, and predictions 10, 18, and 7 matching protected Phase 3A output; sample 1 is a baseline model miss, not an implementation mismatch.

Standalone optimized pooling synthesis (Vivado 2025.2, `xczu7ev-ffvc1156-2-e`, 10 ns OOC) measured 2,605 LUTs, 2,389 FFs, 422 CARRY8, WNS +7.884 ns, TNS 0, zero failing setup endpoints, 2.011 ns worst data delay, and 9 logic levels. Integrated Phase 3B.6 measured 30,381 LUTs, 14,248 FFs, 2,303 CARRY8, 14 RAMB36E2, 1 RAMB18E2, 43 DSP48E2, WNS -8.131 ns, TNS -658.297 ns, and 141 failing setup endpoints of 33,611. The original pool critical path was eliminated; the new dominant path is in absolute graph feature generation (`num_edges_reg` to a quotient DSP input). No timing closure or routed timing is claimed.

The full-profile overflow result is represented by Phase 3B.5: 16,384 accepted events and an accepted 16,385th event produced matching stable zero-vector/error outputs in golden and optimized pools; reset recovery then passed. The standalone Phase 3B.3 overflow test used a reduced profile; the integrated Phase 3B.5 test closes the full-profile gap.

## Checksum manifest

`HW/synthesis/tiny_absolute_ooc/PHASE3B7_SHA256SUMS.txt` is the portable repository-root-relative manifest for this candidate and intentionally does not hash itself. It excludes DCPs, generated project databases, simulator binaries, waveforms, scratch files, and external paths. The generated divider fixture `fixtures/divider_cases.mem` (19,419,366 bytes, SHA-256 `bea457916f29b6536f084725cb279977ea794ffeb27781c7566f312695a50814`) is excluded; regenerate it with `generate_pool_verification_fixtures.py` before the full divider-fixture test. Existing Phase 3A7, B3, B4, B5, host, and B6 manifests remain unchanged and were verified before assembly. B4 and B6 manifests include local DCP/generated outputs and remain historical provenance, not fresh-checkout manifests.

## Checkpoint backup

The local Git-external backup is `/home/sam/MAINPROJECT/FPGA_BASELINE_BACKUPS/tiny_pipelined_pool_v1/`. It contains the standalone pool DCP (988,003 bytes, SHA-256 `81316862e01dcc324eec49f1ee81e059915bc244304b1c2fa2d1d45025c66cd5`) and integrated DCP (10,095,796 bytes, SHA-256 `839ae8e7cafe2f54f09d3adce9f30737f1a9bfafbaf9e00382511891244402f6`), plus runners, checkpoint Tcl, compact summaries, and comparison data. `BACKUP_SHA256SUMS.txt` verifies all 12 backup payload files. Originals remain in the experiment directories and are excluded from Git.

## Exclusions and local workspace artifacts

The twelve pre-existing excluded paths remain untouched: six Conv2/Conv3/Conv4 setup/hold reports under the Phase 3A timing experiment, `int8_timing_optimization/run_directed_gui.tcl`, four Phase 3A integrated reports (`methodology.rpt`, `preflight.txt`, `worst_hold_paths_preroute.rpt`, `worst_setup_paths.rpt`), and the empty root file `N,`. They are not candidate paths. The integrated all-path setup report (3,140,419 bytes), generated Vivado/XSim project trees, simulator objects/executables, WDBs, journals, DCPs, and local lock files are excluded. The old host classifier executable is a generated binary; rebuild it from the tracked host C sources and parameter header using the compile command in the Phase 3A pipelined integration README before rerunning the host script. The preserved host JSON and report are included.

The B3 experiment `.gitignore` ignores its `results/` directory. Selected report and log files are force-staged explicitly. Vivado text reports/logs that contain trailing spaces or extra blank lines are preserved byte-for-byte at their original local paths and represented in Git by separate `portable_artifacts/phase3b7_normalized/` copies with trailing whitespace and redundant terminal blank lines removed. These edits are formatting-only; numeric and report content is unchanged. No protected source report or ignore rule is modified.

## External dependencies and reproducibility notes

A fresh checkout requires Vivado 2025.2, XSim, a C compiler for host classifier reproduction, and standard shell/Python utilities. The existing tracked Tiny fixtures, weights, checkpoints, and classifier sources remain available. Runners resolve the repository root relative to their location; historical logs and metadata retain machine-specific paths. Rebuild the generated host executable from `SW/ps_classifier/tiny_classifier.c`, `SW/ps_classifier/tiny_classifier_host.c`, and `HW/verification/tiny_pool/classifier_params.h`; the compile command is in the Phase 3A pipelined integration README. Regenerate `divider_cases.mem` as stated above. OOC synthesis reports are pre-placement and do not establish physical timing closure, board deployment, throughput, or power.

The recommended Phase 3C investigation is to study the new absolute feature-generation bottleneck with saved timing evidence while preserving this verified Phase 3B candidate as the comparison baseline.

## File handling summary

- DCPs were copied externally and hash-verified; they are not in Git.
- Prior manifests were preserved unchanged and verified at 172 (Phase 3A7), 101 (B3), 217 (B4), 103 (B5), 12 (host), and 688 (B6) entries. The new manifest is candidate-specific.
- Source RTL, weights, checkpoints, classifier parameters, and immutable reference fixtures remain protected and unchanged.
- No functional RTL was edited in Phase 3B.7.
