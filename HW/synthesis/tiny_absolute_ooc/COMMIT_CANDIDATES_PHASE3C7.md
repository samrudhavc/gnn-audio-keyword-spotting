# Phase 3C.7 preservation candidate

Branch `fedora_tiny_timing_dev` at parent `4f58cae96a13b58c3706720210f105caf39edf39`.

Proposed commit **Preserve verified integrated pipelined absolute feature baseline**

Proposed annotated tag `tiny-absolute-pipelined-feature-integrated-verified-v1`. Both operations await review.

## Protected tags

Tag | Tag object | Commit
---|---|---
tiny-absolute-bram-integrated-verified-v1 | d40f9c05004a638ed85e556ff0988e4575a5f960 | 1a6ed2b39145cb7a26ec6261d585148b23fc0cb4
tiny-absolute-pipelined-integrated-verified-v1 | ec99109ab50a57e774179adf8f123e4094b47dd5 | 29984618b8c27cd5c2331b519bd9aa4de792ab0c
tiny-absolute-pipelined-pool-integrated-verified-v1 | c5c24e82d52c7abade8bc9857e67879a8321a6ba | 4f58cae96a13b58c3706720210f105caf39edf39
tiny-absolute-rtl-verified-v1 | 02a40376151e9f84ba65e9d7323c31a4e96f6510 | 46c462ed1dfd25086ad23c46fab61f271ab4cd83

## Evidence and limits

1. The arithmetic investigation established reciprocal correction and Q16 bounds. Only the validator and result JSON have contemporaneous hashes. The retrospective 2027-01-02 hashes of the report and initial inventory establish their state on that date.
2. The pipeline implementation passed 11,847 reciprocal cases, 1,594 normalization cases and 32 feature events. The source lists identify the verified compilation inputs.
3. Standalone verification covered 101,029 reciprocal records (808,232 outputs and 770,120 correction checks), all 1,048,576 timestamp and 1,024 channel inputs (8,388,608 checks) and five fixtures. Both arithmetic units accept one token per cycle. Transaction indexing corrected the earlier same-cycle comparison. The historical 85 versus 86 path discrepancy remains recorded.
4. Standalone OOC synthesis used 380 LUTs, 1,102 FFs and nine DSPs. WNS was +6.025 ns, TNS zero and worst data delay 3.657 ns over 12 levels. Retain the 16 DSP pipelining recommendations and the original preflight attempts. Missing external input/output delays affected 390/422 ports.
5. Three wrappers substitute the optimized feature pipeline. All 11 GUI regressions passed after resolving display access and explicitly running the simulation to completion. Across 35,786 events, 28 samples and 454,047 connected edges each of three comparisons checked 71,572 feature scalars and 4,296,112 convolution and pooling bytes with zero mismatches. Both designs passed 13 reset targets. Five extra cycles per event explain the increase from 67,504,918 to 67,683,848 cycles (+178,930 or 0.2651%). The optimized SHD captures agree with independent and protected vectors.
6. Host C checked 192 unique bytes and 2,052 comparisons with zero unexpected mismatches and maximum logit difference 7.65703e-6. Predictions 10, 18, 7 versus labels 10, 11, 7 retain the sample 1 model error. This covers three host inputs only.

Integrated OOC synthesis for xczu7ev-ffvc1156-2-e at 10 ns used 29,549 LUTs (28,845 logic, 704 LUTRAM), 14,429 FFs, 2,201 CARRY8, 14 RAMB36E2, one RAMB18E2 and 50 DSP48E2. No synthesis errors, critical warnings or internally unconstrained endpoints were reported. External OOC input/output delays were absent on 34/3,032 ports. Pre-route hold estimates were +0.058 ns standalone and +0.051 ns integrated with integrated THS zero and no hold failures. Physical frequency, hold closure, FPGA accuracy, latency and power remain unverified.

**The integrated 100 MHz setup target failed.** WNS was −4.903 ns and TNS −569.805 ns. The former 77-level feature path is gone. All 128 failing endpoints among 34,502 launch from `conv1_stage/conv1/slot_reg[3]/C`. The worst endpoint is `conv1_stage/conv1/macs[3].mac/output_matrix_reg[0]/D` at 14.884 ns over 69 levels. Phase 3D.1 should trace slot selection through the mapped weights and MAC data and reset pins, then examine the −3.140 ns timestamp-position path separately. See scopes.csv, the 76 path reports, violations.tsv and conv1_mapping.csv. No optimization was performed here.

## Preservation and replay

Run `sha256sum -c HW/synthesis/tiny_absolute_ooc/PHASE3C7_SHA256SUMS.txt` from the repository root. The manifest covers every candidate except itself. Earlier manifests and audit scripts describe their original local runs, including excluded files and historical Git state. They require those originals for full replay.

Under `portable_artifacts/phase3c7/`, inventory.tsv enumerates the preflight union of 206 nonignored untracked files (including all 182 before Phase 3C.6) and both experiment trees including ignored files. Link hashes cover the literal link target string. A covers 61 exact sources, scripts, lists and configuration files. B covers 287 evidence originals plus four preservation indexes and this document. Compact marker logs and five feature captures support numerical review and downstream scripts. C retains 39 generated inputs, raw captures and bulk reports locally. D retains 1,090 generated or diagnostic items including links, projects, kernels, temporary files and logs locally. E keeps both DCPs locally and externally. F leaves 63 unrelated untracked files outside the candidate. The original fedora_hw_dev worktree and its historical deletions are outside this inventory.

The 210 copy rows in provenance.tsv link both hashes. Copies use LF, trim trailing whitespace and terminal blank lines, expand mixed space-tab indentation and abbreviate the local checkout and home prefixes to `<repo>` and `~/` where present. Checkpoint digest copies use .digest.txt. Refer to original hashes for byte identity. Original evidence remains unchanged.

For a fresh checkout, use the two generate_phase3c*_fixtures.py scripts for generated arithmetic inputs. For historical classifier paths, capture_paths.tsv maps preserved actual captures to eight original paths. Check the source digest, create missing parent directories and copy only to absent destinations, verifying any existing destination first. The GUI scripts regenerate full raw simulation evidence. Preserve the historical run names when reviewing original inventories.

The SW randomized edge manifest still lacks edge_generator.cpython-311-x86_64-linux-gnu.so and random_edge_precision_diagnostic.log and carries a stale data/dataset.py digest. The current file matches the golden RTL tag at SHA256 7258b25cd565c65e529d5346bf2209347a44218b1c75a8691c21ac74b2d9d8ad.

## External backup

`~/MAINPROJECT/FPGA_BASELINE_BACKUPS/tiny_pipelined_feature_v1/` mirrors repository paths. Its BACKUP_SHA256SUMS.txt matches backup_inventory.txt for 82 files including source identities, reports and provenance. Verify from that directory with `sha256sum -c BACKUP_SHA256SUMS.txt`.

Checkpoint | Bytes | SHA256
---|---:|---
HW/synthesis/tiny_absolute_ooc/experiments/absolute_feature_timing_optimization/phase3c4/runs/synth_20270102_174003/feature.dcp | 461752 | 71287c10ba72248fbd90ae0f65523577ca742fb38ba5eaa8d4353c6f51532893
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/synth_20270102_204323/accelerator_c5.dcp | 10019564 | 42fe24e043f8fa9fcf872ed329a7180caa3dd15e77ed9b5a9511028f6edbff7d

## Earlier hardware manifest identities

Path | Digest rows | SHA256
---|---:|---
HW/synthesis/tiny_absolute_ooc/PHASE3A7_SHA256SUMS.txt | 172 | 26fa9cdb8a0a2db6c462101226f5e63ae3ef71a76cb3ed7826e2343074770d38
HW/synthesis/tiny_absolute_ooc/PHASE3B7_SHA256SUMS.txt | 150 | 45195e426eb6a5b838794d4886696f2f2b96a31765eff1789d48ac65115101c8
HW/synthesis/tiny_absolute_ooc/experiments/absolute_feature_timing_optimization/PHASE3C2_SHA256SUMS.txt | 27 | 90cd2ef29f382630809162dbbb15087ab51ddc52a084187a4704c44603b3a8e9
HW/synthesis/tiny_absolute_ooc/experiments/absolute_feature_timing_optimization/phase3c3/PHASE3C1_RETROSPECTIVE_SHA256SUMS.txt | 4 | b02cdb72010620dd4d33f7be240b9b03d36e4d733db15fa2e908e3f985ceb045
HW/synthesis/tiny_absolute_ooc/experiments/absolute_feature_timing_optimization/phase3c3/PHASE3C3_FIXTURE_SHA256SUMS.txt | 2 | 44990723a801c6603dce155ae55c946c4d8804b62598eed33518285b09870b75
HW/synthesis/tiny_absolute_ooc/experiments/absolute_feature_timing_optimization/phase3c3/PHASE3C3_SHA256SUMS.txt | 44 | 549308e5f1dd1a5f8734fa151edb89fddc6f66274d15d3364b2e301fafc26cfd
HW/synthesis/tiny_absolute_ooc/experiments/absolute_feature_timing_optimization/phase3c4/PHASE3C4_SHA256SUMS.txt | 123 | 8e2a2970b78cca1c3ba2655ac0a53af9d0a626de1469aa93e2a21d6a7bc94569
HW/synthesis/tiny_absolute_ooc/experiments/absolute_feature_timing_optimization/phase3c4/initial.sha256 | 113 | 0d805f3470f2ecad56eff57d92bab418959c42b61a07dd1b57d9a2323b9572ad
HW/synthesis/tiny_absolute_ooc/experiments/absolute_feature_timing_optimization/phase3c4/protected.sha256 | 151 | 3f13581df3612350b86046818516fc4f0b477c22fb7379dfcf2216ba1c2ddd3e
HW/synthesis/tiny_absolute_ooc/experiments/absolute_feature_timing_optimization/phase3c4/runs/synth_20270102_174003/checkpoint.sha256 | 1 | 80a8015118ad9167dec24b431b551ce389520d47b0823a1f5dfd044e73005827
HW/synthesis/tiny_absolute_ooc/experiments/absolute_feature_timing_optimization/phase3c4/sources.sha256 | 5 | 9b59c392ec5c6ea1d6844d7f6eadc1737d5099eb569f58bfd04908786a59d7a4
HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/BASELINE_PROTECTED_SHA256SUMS.txt | 23 | f8469e3e83a1f31cd3d9982eca2a22d3b84aaf32619d5cbd4162e731dfec6c16
HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/REFERENCE_FIXTURE_SHA256SUMS.txt | 60 | 61a6efa0313c4620e0d859b564000f651996c4a8f653bbd39c0e0b63d26c6038
HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/PHASE3B3_SHA256SUMS.txt | 101 | c93bd841d0dbda4d9ace2a4d97b7a125c38ec0f096de794339f5eb0f870f83ca
HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/PHASE3B4_SHA256SUMS.txt | 217 | da5bf91086527d729930067e08af422443d6bfaae26277271bf9f24e46fb0db1
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/BASELINE_SHA256SUMS.txt | 32 | 96b3669961947a24d07b0d181b1d83b106329f975fdcaed58cba861e88d8a003
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_feature_integrated/PHASE3C5_SHA256SUMS.txt | 47 | 61bbcab9375e24ae4110ae0b2724530d73a47816d7a4cac2b52c1f8614125742
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_feature_integrated/evidence/raw_captures.sha256 | 41 | fd415d156e988904abf118ba052322bea71b1f213a3eda1a916d15b97ec404f8
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_feature_integrated/initial.sha256 | 134 | 0750c05fac7e229be32a8b3fd16317a8933372ebf8fe1878ac7c3210b536fe19
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_feature_integrated/inputs.sha256 | 22 | 3e6b31467bf95231feb3239bdc428a8b83cf5c1be929685448abd5a0e2fa27f1
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/HOST_SHA256SUMS.txt | 22 | 6f47e1046a8b2751bed73e8eb021d75b765678682a1e7eb9b917b88426034c56
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/PHASE3C6_SHA256SUMS.txt | 138 | 33b04550b81e9bec0545f1c7a3ec6806627780249bb6ee465fe8d82f836abcfd
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/initial.sha256 | 182 | f42c0fad032dac844f3e5f85e660ce29a34987c8cd8f46b3c7a4416dda8e44cd
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/synth_20270102_204323/checkpoint.sha256 | 1 | 166a49bfd3d44b6641d5312345a9dd0abb217a85824f1877f6adb3fa3a9cd8ef
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/sources.sha256 | 22 | ecec17e4ebc9a789f5c9aeae16ebf23b2334c9837ac286deea9074b4016e6553
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/INTEGRATION_SHA256SUMS.txt | 27 | ed0a66ff74243748148966e972fd99458f5223cf9458f1e75cf2788b1478fb25
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_integrated/results/synthesis/run_20261229_164807/synthesis_inputs.sha256 | 18 | db935a3a671194b70c091ae7d4a8c5c8bd626d7815ec41aa94cb00ce674566ad
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/PHASE3B5_HOST_CLASSIFIER_SHA256SUMS.txt | 12 | 1088494c9e2c6c1a9fea6824c91bb25c4d89d476e7fde5090134f5874c59f9d3
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/PHASE3B5_SHA256SUMS.txt | 103 | 126cba62fe8b93f854edb16ba65dd3c90fadba6bfacb48a2557863806311c261
HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/PHASE3B6_SHA256SUMS.txt | 688 | abc96fa51939ddd18d774e6df8a96a9565c6c670c5e49073e681174626b8f0f4

## Exact candidate paths relative to this directory

### Source and configuration

- `experiments/absolute_feature_timing_optimization/.gitignore`
- `experiments/absolute_feature_timing_optimization/PHASE3C2_SOURCE_ALLOWLIST.txt`
- `experiments/absolute_feature_timing_optimization/feature_gen_tiny_absolute_pipelined.sv`
- `experiments/absolute_feature_timing_optimization/generate_phase3c2_fixtures.py`
- `experiments/absolute_feature_timing_optimization/phase3c3/.gitignore`
- `experiments/absolute_feature_timing_optimization/phase3c3/PHASE3C3_SOURCE_ALLOWLIST.txt`
- `experiments/absolute_feature_timing_optimization/phase3c3/generate_phase3c3_fixtures.py`
- `experiments/absolute_feature_timing_optimization/phase3c3/no_wave.tcl`
- `experiments/absolute_feature_timing_optimization/phase3c3/run_phase3c3.sh`
- `experiments/absolute_feature_timing_optimization/phase3c3/run_phase3c3_gui.tcl`
- `experiments/absolute_feature_timing_optimization/phase3c3/setup_phase3c3_gui.tcl`
- `experiments/absolute_feature_timing_optimization/phase3c3/summarize_phase3c3.py`
- `experiments/absolute_feature_timing_optimization/phase3c3/tb_phase3c3_arithmetic_stress.sv`
- `experiments/absolute_feature_timing_optimization/phase3c3/tb_phase3c3_feature_fixture.sv`
- `experiments/absolute_feature_timing_optimization/phase3c3/tb_phase3c3_mean_full.sv`
- `experiments/absolute_feature_timing_optimization/phase3c3/tb_phase3c3_norm_exhaustive.sv`
- `experiments/absolute_feature_timing_optimization/phase3c3/tb_phase3c3_recovery_latency.sv`
- `experiments/absolute_feature_timing_optimization/phase3c4/.gitignore`
- `experiments/absolute_feature_timing_optimization/phase3c4/audit.sh`
- `experiments/absolute_feature_timing_optimization/phase3c4/compact.py`
- `experiments/absolute_feature_timing_optimization/phase3c4/monitor.py`
- `experiments/absolute_feature_timing_optimization/phase3c4/pins_absolute_feature_checkpoint.tcl`
- `experiments/absolute_feature_timing_optimization/phase3c4/report_absolute_feature_checkpoint.tcl`
- `experiments/absolute_feature_timing_optimization/phase3c4/run_absolute_feature_ooc.sh`
- `experiments/absolute_feature_timing_optimization/phase3c4/sources.txt`
- `experiments/absolute_feature_timing_optimization/phase3c4/synth_absolute_feature_checkpoint.tcl`
- `experiments/absolute_feature_timing_optimization/run_phase3c2_gui.sh`
- `experiments/absolute_feature_timing_optimization/run_phase3c2_gui.tcl`
- `experiments/absolute_feature_timing_optimization/setup_phase3c2_gui.tcl`
- `experiments/absolute_feature_timing_optimization/tb_feature_gen_tiny_absolute_pipelined_equiv.sv`
- `experiments/absolute_feature_timing_optimization/tb_tiny_absolute_mean_reciprocal.sv`
- `experiments/absolute_feature_timing_optimization/tb_tiny_absolute_q16_normalization.sv`
- `experiments/absolute_feature_timing_optimization/tiny_absolute_mean_reciprocal.sv`
- `experiments/absolute_feature_timing_optimization/tiny_absolute_q16_normalization.sv`
- `experiments/absolute_feature_timing_optimization/validate_absolute_feature_arithmetic.py`
- `experiments/tiny_absolute_pipelined_feature_integrated/.gitignore`
- `experiments/tiny_absolute_pipelined_feature_integrated/accelerator_c5.sv`
- `experiments/tiny_absolute_pipelined_feature_integrated/audit.sh`
- `experiments/tiny_absolute_pipelined_feature_integrated/check_results.py`
- `experiments/tiny_absolute_pipelined_feature_integrated/frontend_c5.sv`
- `experiments/tiny_absolute_pipelined_feature_integrated/full.list`
- `experiments/tiny_absolute_pipelined_feature_integrated/graph.list`
- `experiments/tiny_absolute_pipelined_feature_integrated/graph_c5.sv`
- `experiments/tiny_absolute_pipelined_feature_integrated/gui.tcl`
- `experiments/tiny_absolute_pipelined_feature_integrated/no_wave.tcl`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/.gitignore`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/audit.sh`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/extract.py`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/host.py`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/report_integrated_feature_checkpoint.tcl`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/rtl.list`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/run_integrated_feature_ooc.sh`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/scope_integrated_feature_checkpoint.tcl`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/synth_integrated_feature_checkpoint.tcl`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/weights.list`
- `experiments/tiny_absolute_pipelined_feature_integrated/run.sh`
- `experiments/tiny_absolute_pipelined_feature_integrated/summarize.py`
- `experiments/tiny_absolute_pipelined_feature_integrated/tb_full.sv`
- `experiments/tiny_absolute_pipelined_feature_integrated/tb_graph.sv`
- `experiments/tiny_absolute_pipelined_feature_integrated/tb_stress.sv`
- `experiments/tiny_absolute_pipelined_feature_integrated/verify.py`

### Evidence and documentation

- `COMMIT_CANDIDATES_PHASE3C7.md`
- `experiments/absolute_feature_timing_optimization/ABSOLUTE_FEATURE_PIPELINE_IMPLEMENTATION_SUMMARY.md`
- `experiments/absolute_feature_timing_optimization/ABSOLUTE_FEATURE_PIPELINE_VERIFICATION_SUMMARY.md`
- `experiments/absolute_feature_timing_optimization/CRITICAL_PATH_INVESTIGATION.md`
- `experiments/absolute_feature_timing_optimization/INITIAL_UNTRACKED_PATHS.txt`
- `experiments/absolute_feature_timing_optimization/PHASE3C2_SHA256SUMS.txt`
- `experiments/absolute_feature_timing_optimization/arithmetic_validation_results.json`
- `experiments/absolute_feature_timing_optimization/fixtures/fixture_coverage.json`
- `experiments/absolute_feature_timing_optimization/phase3c2_results.json`
- `experiments/absolute_feature_timing_optimization/phase3c3/PHASE3C1_RETROSPECTIVE_NOTES.md`
- `experiments/absolute_feature_timing_optimization/phase3c3/PHASE3C1_RETROSPECTIVE_SHA256SUMS.txt`
- `experiments/absolute_feature_timing_optimization/phase3c3/PHASE3C3_FIXTURE_SHA256SUMS.txt`
- `experiments/absolute_feature_timing_optimization/phase3c3/PHASE3C3_INITIAL_UNTRACKED_PATHS.txt`
- `experiments/absolute_feature_timing_optimization/phase3c3/PHASE3C3_SHA256SUMS.txt`
- `experiments/absolute_feature_timing_optimization/phase3c3/fixtures/phase3c3_fixture_coverage.json`
- `experiments/absolute_feature_timing_optimization/phase3c3/results/compact_20270102_152803.log`
- `experiments/absolute_feature_timing_optimization/phase3c3/results/feature_captures/directed_optimized.mem`
- `experiments/absolute_feature_timing_optimization/phase3c3/results/feature_captures/random_optimized.mem`
- `experiments/absolute_feature_timing_optimization/phase3c3/results/feature_captures/sample_0_optimized.mem`
- `experiments/absolute_feature_timing_optimization/phase3c3/results/feature_captures/sample_1_optimized.mem`
- `experiments/absolute_feature_timing_optimization/phase3c3/results/feature_captures/sample_2_optimized.mem`
- `experiments/absolute_feature_timing_optimization/phase3c3/results/phase3c3_results.json`
- `experiments/absolute_feature_timing_optimization/phase3c4/ABSOLUTE_FEATURE_PIPELINE_SYNTHESIS_SUMMARY.md`
- `experiments/absolute_feature_timing_optimization/phase3c4/PHASE3C4_SHA256SUMS.txt`
- `experiments/absolute_feature_timing_optimization/phase3c4/comparison.csv`
- `experiments/absolute_feature_timing_optimization/phase3c4/comparison.json`
- `experiments/absolute_feature_timing_optimization/phase3c4/initial.sha256`
- `experiments/absolute_feature_timing_optimization/phase3c4/initial_paths.txt`
- `experiments/absolute_feature_timing_optimization/phase3c4/paths.csv`
- `experiments/absolute_feature_timing_optimization/phase3c4/protected.sha256`
- `experiments/absolute_feature_timing_optimization/phase3c4/sources.sha256`
- `experiments/absolute_feature_timing_optimization/phase3c4/tags.txt`
- `experiments/absolute_feature_timing_optimization/phase3c4/telemetry.csv`
- `experiments/absolute_feature_timing_optimization/results/compact_20270102_123735.log`
- `experiments/tiny_absolute_pipelined_feature_integrated/PHASE3C5_INTEGRATED_FEATURE_VERIFICATION_SUMMARY.md`
- `experiments/tiny_absolute_pipelined_feature_integrated/PHASE3C5_SHA256SUMS.txt`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/comparisons.csv`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/directed_pool0.mem`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/directed_pool1.mem`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/full_directed_VXgzldum.log`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/full_random_3TY2ODpy.log`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/full_sample_0_mdpbi3Vf.log`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/full_sample_1_pXjYqQB4.log`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/full_sample_2_aujWuicD.log`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/graph_directed_Ggf5OAJH.log`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/graph_random_NLePNev2.log`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/graph_sample_0_RPEko6ux.log`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/graph_sample_1_qbHwwTaZ.log`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/graph_sample_2_YRrqYkAm.log`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/random_pool0.mem`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/random_pool1.mem`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/raw_captures.sha256`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/results.json`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/sample_0_pool0.mem`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/sample_0_pool1.mem`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/sample_1_pool0.mem`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/sample_1_pool1.mem`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/sample_2_pool0.mem`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/sample_2_pool1.mem`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/samples.csv`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/stress_directed_bxhWwotw.log`
- `experiments/tiny_absolute_pipelined_feature_integrated/evidence/timing.csv`
- `experiments/tiny_absolute_pipelined_feature_integrated/initial.sha256`
- `experiments/tiny_absolute_pipelined_feature_integrated/initial_paths.txt`
- `experiments/tiny_absolute_pipelined_feature_integrated/inputs.sha256`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/HOST_SHA256SUMS.txt`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/INTEGRATED_PIPELINED_FEATURE_SYNTHESIS_SUMMARY.md`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/PHASE3C5_HOST_CLASSIFIER_SUMMARY.md`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/PHASE3C6_SHA256SUMS.txt`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/conv1_mapping.csv`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/evidence/comparison.csv`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/evidence/comparison.json`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/evidence/scopes.csv`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/evidence/telemetry.csv`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/host.json`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/initial.sha256`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/initial_paths.txt`
- `experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/sources.sha256`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c3/results/phase3c3_fixture_matrix.csv`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c3/results/xsim_FEATURE_PIPELINE_EQUIV_PASS.log`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c3/results/xsim_PHASE3C3_FEATURE_PASS.log`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c3/results/xsim_PHASE3C3_MEAN_PASS.log`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c3/results/xsim_PHASE3C3_NORM_EXHAUSTIVE_PASS.log`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c3/results/xsim_PHASE3C3_RECOVERY_LATENCY_PASS.log`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c3/results/xsim_PHASE3C3_STRESS_PASS.log`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c3/results/xsim_feature_directed.log`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c3/results/xsim_feature_random.log`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c3/results/xsim_feature_sample_0.log`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c3/results/xsim_feature_sample_1.log`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c3/results/xsim_feature_sample_2.log`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/audit.log`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/pins_20270102_174236/data_f_feature_reg.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/pins_20270102_174236/data_out_edges_reg.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/pins_20270102_174236/data_out_event_reg.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/pins_20270102_174236/data_t_feature_reg.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/pins_20270102_174236/lookup_channel.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/pins_20270102_174236/lookup_high.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/pins_20270102_174236/lookup_time.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/pins_20270102_174236/preflight.txt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/pins_20270102_174236/rom.tsv`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/pins_20270102_174236/status.txt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/pins_20270102_174236/usage.txt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/clock_interaction.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/clocks.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/coverage.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/drc.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/exceptions.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/hierarchy.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/mapping.tsv`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/methodology.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/preflight.txt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/ram_utilization.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/1.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/10.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/11.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/12.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/13.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/14.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/15.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/16.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/17.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/18.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/19.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/2.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/20.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/21.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/22.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/23.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/24.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/25.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/26.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/27.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/28.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/29.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/3.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/30.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/31.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/32.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/33.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/34.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/35.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/36.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/37.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/38.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/39.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/4.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/40.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/41.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/42.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/43.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/44.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/45.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/46.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/47.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/48.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/49.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/5.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/50.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/51.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/52.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/53.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/54.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/55.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/56.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/57.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/58.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/6.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/7.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/8.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes/9.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/scopes.tsv`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/status.txt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/summary_max.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/summary_min.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/usage.txt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/report_20270102_174105/utilization.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/synth_20270102_173940/preflight.txt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/synth_20270102_173949/preflight.txt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/synth_20270102_174003/checkpoint.digest.txt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/synth_20270102_174003/initial.rpt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/synth_20270102_174003/preflight.txt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/synth_20270102_174003/status.txt`
- `portable_artifacts/phase3c7/absolute_feature_timing_optimization/phase3c4/runs/synth_20270102_174003/usage.txt`
- `portable_artifacts/phase3c7/backup_inventory.txt`
- `portable_artifacts/phase3c7/capture_paths.tsv`
- `portable_artifacts/phase3c7/inventory.tsv`
- `portable_artifacts/phase3c7/provenance.tsv`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/evidence/audit.txt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/evidence/audit.txt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/clock_interaction.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/clock_utilization.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/clocks.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/coverage.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/drc.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/dsp.tsv`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/exceptions.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/hierarchy.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/methodology.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/preflight.txt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/ram.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/status.txt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/summary_max.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/summary_min.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/usage.txt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/utilization.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/report_20270102_204902/violations.tsv`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/accumulate_f.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/accumulate_t.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/c1_c2_all.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/c1_c2_data.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/c1_c2_valid.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/c2_c3_all.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/c2_c3_data.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/c2_c3_valid.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/c3_c4_all.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/c3_c4_data.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/c3_c4_valid.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/c4_pool_all.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/c4_pool_data.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/c4_pool_valid.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/channel_position.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/context_freq_ram.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/context_time_ram.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/conv1_context.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/conv1_context_read.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/conv1_core.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/conv2.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/conv2_context.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/conv2_position.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/conv3.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/conv3_context.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/conv3_position.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/conv4.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/conv4_context.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/conv4_position.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/correction_f.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/correction_t.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/edge_to_feature.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/edges.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/feature_all.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/feature_to_conv1.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/feature_valid.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/graph_control.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/half_up_f.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/half_up_t.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/input_gate.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/integrated_control.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/lookup_f.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/lookup_t.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/mac_data.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/mac_enable.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/mac_reset.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/max_aggregation.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/mean_boundary_f.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/mean_boundary_t.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/nearest_even_f.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/nearest_even_t.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/normalization_f.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/normalization_t.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/pool.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/pool_bit_1.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/pool_bit_2.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/pool_bit_3.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/pool_bit_4.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/pool_bit_5.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/pool_bit_6.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/pool_bit_7.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/pool_bit_8.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/pool_bit_stages.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/pool_divider.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/pool_enable.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/pool_retire.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/position_time.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/q16_residual_f.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/q16_residual_t.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/ready_fan_in.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/reciprocal_f.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/reciprocal_t.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/retirement_f.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/retirement_t.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/slot_to_mac.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/paths/timestamp_position.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/preflight.txt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/rom.tsv`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/status.tsv`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/status.txt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/scope_20270102_205058/usage.txt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/synth_20270102_204323/checkpoint.digest.txt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/synth_20270102_204323/initial.rpt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/synth_20270102_204323/preflight.txt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/synth_20270102_204323/status.txt`
- `portable_artifacts/phase3c7/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/synth_20270102_204323/usage.txt`

Checksum file `PHASE3C7_SHA256SUMS.txt` accompanies the payload.
