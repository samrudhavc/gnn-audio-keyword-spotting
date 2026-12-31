# Phase 3A.7 — Commit candidates for the verified pipelined Tiny baseline

## Baseline identity

- Branch: fedora_tiny_timing_dev.
- Current parent commit: 1a6ed2b39145cb7a26ec6261d585148b23fc0cb4.
- tiny-absolute-bram-integrated-verified-v1 points to that parent commit.
- tiny-absolute-rtl-verified-v1 points to 46c462ed1dfd25086ad23c46fab61f271ab4cd83.
- Proposed commit message: Preserve verified pipelined Tiny accelerator baseline.
- Proposed annotated tag: tiny-absolute-pipelined-integrated-verified-v1.
- The tag describes a functionally verified and synthesized baseline; timing closure and physical deployment are not claimed.

## Explicit staged candidate set

The reviewed payload below has 171 files totaling 3,034,735 bytes (2963.6 KiB). The candidate index and portable checksum manifest are two additional control files. The checksum manifest hashes every payload file and this index; it does not hash itself.

The payload contains the two updated synthesis workspace summaries, the pipelined INT8 engine, parameterized arithmetic-boundary fixtures and testbenches, GUI/synthesis/report scripts, compact verification logs, compact synthesis reports, the integrated pipelined top and scoreboards, captured pooled vectors, host-classifier output, and integrity manifests.

Unchanged golden RTL, generalized BRAM RTL, weight memories, checkpoints, classifier sources and base fixture files are already present in the parent commit and remain covered by inherited checksum manifests. No unrelated working-tree path is a candidate.

### Candidate paths

- HW/synthesis/tiny_absolute_ooc/README.md
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/.gitignore
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/BASELINE_PROTECTED_SHA256SUMS.txt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/CRITICAL_PATH_INVESTIGATION.md
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/PIPELINED_INT8_SYNTHESIS_SUMMARY.md
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/PIPELINE_IMPLEMENTATION_SUMMARY.md
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/PIPELINE_VERIFICATION_SUMMARY.md
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/REFERENCE_FIXTURE_SHA256SUMS.txt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/convolution_tiny_int8_bram_pipelined.sv
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv2/arithmetic.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv2/coverage.json
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv2/edges.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv2/events.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv2/expected.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv2/features.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv2/weights.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv3/arithmetic.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv3/coverage.json
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv3/edges.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv3/events.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv3/expected.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv3/features.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv3/weights.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv4/arithmetic.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv4/coverage.json
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv4/edges.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv4/events.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv4/expected.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv4/features.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/fixtures/arithmetic_boundary/conv4/weights.mem
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/generate_int8_pipeline_boundary_fixtures.py
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/no_wave.tcl
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/pipelined_int8_comparison.csv
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/report_pipelined_int8_checkpoint.tcl
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/directed_smoke/vivado_gui_matrix.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv2/run_20261229_01/check_timing.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv2/run_20261229_01/clocks.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv2/run_20261229_01/drc.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv2/run_20261229_01/logic_levels.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv2/run_20261229_01/ram_utilization.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv2/run_20261229_01/resource_usage.txt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv2/run_20261229_01/run_environment.txt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv2/run_20261229_01/timing_summary_hold.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv2/run_20261229_01/timing_summary_setup.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv2/run_20261229_01/utilization.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv2/run_20261229_01/utilization_hierarchical.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv2/run_20261229_01/vivado.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv3/run_20261229_01/check_timing.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv3/run_20261229_01/clocks.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv3/run_20261229_01/drc.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv3/run_20261229_01/logic_levels.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv3/run_20261229_01/ram_utilization.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv3/run_20261229_01/resource_usage.txt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv3/run_20261229_01/run_environment.txt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv3/run_20261229_01/timing_summary_hold.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv3/run_20261229_01/timing_summary_setup.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv3/run_20261229_01/utilization.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv3/run_20261229_01/utilization_hierarchical.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv3/run_20261229_01/vivado.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv4/run_20261229_01/check_timing.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv4/run_20261229_01/clocks.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv4/run_20261229_01/drc.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv4/run_20261229_01/logic_levels.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv4/run_20261229_01/ram_utilization.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv4/run_20261229_01/resource_usage.txt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv4/run_20261229_01/run_environment.txt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv4/run_20261229_01/timing_summary_hold.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv4/run_20261229_01/timing_summary_setup.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv4/run_20261229_01/utilization.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv4/run_20261229_01/utilization_hierarchical.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/pipelined_synthesis/conv4/run_20261229_01/vivado.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/arithmetic_boundary/boundary_layer2.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/arithmetic_boundary/boundary_layer3.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/arithmetic_boundary/boundary_layer4.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/arithmetic_boundary/generator.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/full_matrix/2_directed.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/full_matrix/2_random.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/full_matrix/2_sample_0.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/full_matrix/2_sample_1.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/full_matrix/2_sample_2.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/full_matrix/3_directed.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/full_matrix/3_random.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/full_matrix/3_sample_0.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/full_matrix/3_sample_1.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/full_matrix/3_sample_2.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/full_matrix/4_directed.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/full_matrix/4_random.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/full_matrix/4_sample_0.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/full_matrix/4_sample_1.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/full_matrix/4_sample_2.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/reset/reset_layer2.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/reset/reset_layer3.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/reset/reset_layer4.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/saturation/saturation_layer2.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/saturation/saturation_layer3.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/results/verification/saturation/saturation_layer4.log
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/run_pipeline_boundary_gui.tcl
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/run_pipeline_fixture_gui.tcl
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/run_pipeline_reset_gui.tcl
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/run_pipeline_saturation_gui.tcl
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/run_pipelined_int8_synth.sh
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/synth_pipelined_int8.tcl
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/tb_int8_bram_pipelined_boundary.sv
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/tb_int8_bram_pipelined_equiv.sv
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/tb_int8_bram_pipelined_full_equiv.sv
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/tb_int8_bram_pipelined_reset.sv
- HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/tb_int8_bram_pipelined_saturation.sv
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/.gitignore
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/INTEGRATED_PIPELINED_SYNTHESIS_SUMMARY.md
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/INTEGRATION_SHA256SUMS.txt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/INTEGRATION_SUMMARY.md
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/README.md
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/no_wave.tcl
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/report_integrated_pipelined_checkpoint.tcl
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/compile_directed/xvlog.log
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/compile_pair/xelab.log
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/compile_pair/xelab_flow.log
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/compile_pair/xvlog.log
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/flow_reset_fixed.log
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/full_regression/directed.simulate.log
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/full_regression/directed_pipelined_rtl.mem
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/full_regression/pipelined_host_classifier.json
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/full_regression/random.simulate.log
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/full_regression/sample_0.simulate.log
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/full_regression/sample_0_capture.simulate.log
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/full_regression/sample_0_pipelined_rtl.mem
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/full_regression/sample_1.simulate.log
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/full_regression/sample_1_capture.simulate.log
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/full_regression/sample_1_pipelined_rtl.mem
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/full_regression/sample_2.simulate.log
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/full_regression/sample_2_capture.simulate.log
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/full_regression/sample_2_pipelined_rtl.mem
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/clock_information.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/clock_utilization.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/drc.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/hierarchy_timing_status.txt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/hold_timing_summary_preroute.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/ram_utilization.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/ram_utilization_from_checkpoint.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/report_preflight.txt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/report_resource_usage.txt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/report_vivado.log
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/resource_usage.txt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/run_metadata.txt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/setup_timing_summary.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/synth_vivado.log
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/synthesis_inputs.sha256
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/timing_constraint_coverage.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/timing_conv1.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/timing_conv2.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/timing_conv3.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/timing_conv4.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/timing_exceptions.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/timing_feature.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/timing_pool.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/utilization.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/utilization_from_checkpoint.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/utilization_hierarchical.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/utilization_hierarchical_from_checkpoint.rpt
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/run_integrated_pipelined_synth.sh
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/run_pipelined_fixture_gui.tcl
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/run_pipelined_flow_reset_gui.tcl
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/run_pipelined_full_regression_gui.tcl
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/run_pipelined_shd_capture_gui.tcl
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/setup_pipelined_gui.tcl
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/synth_integrated_pipelined_checkpoint.tcl
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/tb_tiny_graph_pool_absolute_pipelined.sv
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/tb_tiny_graph_pool_absolute_pipelined_flow_reset.sv
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/tiny_graph_pool_absolute_pipelined.sv
- HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/verify_pipelined_pool_host.py
- HW/synthesis/tiny_absolute_ooc/results/MODULE_SUMMARY.md

## Exclusions

- All four DCP binaries; retained separately in the local backup below.
- Generated Vivado projects, XSim compiled objects, WDBs, .Xil directories, temporary folders, lock files, host executable, .jou/.pb files, and core dumps.
- Large redundant worst-path dumps and exploratory/failed diagnostic logs. Curated timing summaries, scoped path reports, DRC, utilization, RAM, and compact run logs are included.
- Legacy run_directed_gui.tcl, which embeds /home/sam and /tmp/phase3a2 paths; repository-relative boundary, fixture, reset, saturation, and integrated GUI runners are included instead.

## Integrity and verification

- BASELINE_PROTECTED_SHA256SUMS.txt, REFERENCE_FIXTURE_SHA256SUMS.txt, the BRAM integrated baseline manifest, and INTEGRATION_SHA256SUMS.txt passed.
- The three standalone pipelined DCPs match the Phase 3A.4 hashes recorded below.
- The integrated DCP is 10,120,045 bytes with SHA-256 82e20f9f9f1fee8eeae6ab709f9644117708bcc0e0836928f611f7599eb44262.
- Standalone pipelined INT8: 15 layer/dataset combinations, 107,358 events, 54,861,296 tokens, 8,016,064 feature-byte comparisons, 291,230,683 checks, zero errors.
- Integrated pipeline: 35,786 events, 28 samples, 454,047 edges, 76,569,016 checks, zero errors; flow/reset 3,480 checks, zero errors; host classifier 1,470 checks, zero errors; 192 SHD pooled bytes match.

## Integrated OOC synthesis

Vivado 2025.2, xczu7ev-ffvc1156-2-e, 10 ns clock-only OOC constraint. Measured resources: 30,852 LUTs (30,148 logic and 704 LUTRAM), 13,852 FFs, 14 RAMB36E2 plus one RAMB18E2, 43 DSP48E2, and 2,396 CARRY8. WNS is -8.928 ns, TNS -5,229.615 ns, with 653 failing setup endpoints of 32,828. The worst path is pool_stage/sums_reg[51][21]/C to pool_stage/out_features_reg[0][0]/D (18.909 ns, 98 logic levels). Timing closure has not been achieved.

## Portable checksums and preserved DCP backup

PHASE3A7_SHA256SUMS.txt is relative-path portable from repository root and covers this candidate payload plus this candidate index. The four DCPs are excluded from Git and copied separately to:

/home/sam/MAINPROJECT/FPGA_BASELINE_BACKUPS/tiny_pipelined_v1/

The backup contains each DCP, associated source/hash manifests, compact synthesis summaries, and a BACKUP_MANIFEST.txt with source/backup paths, sizes, and SHA-256 values. The original DCP artifacts remain unchanged under their synthesis run directories.

## Reproduction environment and commands

Required external tool environment: Vivado 2025.2 with XSim, ZCU104 part database, Bash, Python 3 standard library, Tcl, and a C compiler for the host-classifier check. Base weights and regression fixtures are inherited from the parent commit. The host check uses tracked SW/ps_classifier sources; no checkpoint regeneration or training is involved.

From repository root, after sourcing Vivado 2025.2:

    exp=HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization
    vivado -mode gui -source $exp/run_pipeline_boundary_gui.tcl
    vivado -mode gui -source $exp/run_pipeline_fixture_gui.tcl
    vivado -mode gui -source $exp/run_pipeline_reset_gui.tcl
    vivado -mode gui -source $exp/run_pipeline_saturation_gui.tcl

Integrated GUI fixture, flow/reset, capture, and host checks are documented in the integrated experiment README. The integration synthesis runner is run_integrated_pipelined_synth.sh; it uses one thread, 6 GiB virtual-address limit, a 600-second timeout, repository-local TMPDIR, and a separate DCP-reporting session.

## Review state

Candidates are intended for explicit staging only. No commit, annotated tag, or push has been created. Stage review must confirm that only these paths are staged and that all unrelated changes remain unstaged.
