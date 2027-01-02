# Phase 3C.5 integrated absolute feature verification

## Identity and scope

Worktree `gcnn-audio-fpga-timing`, branch `fedora_tiny_timing_dev`, HEAD and protected pool tag `tiny-absolute-pipelined-pool-integrated-verified-v1` at `4f58cae96a13b58c3706720210f105caf39edf39`. Reference top [tiny_graph_pool_absolute_pipelined_pool](../tiny_absolute_pipelined_pool_integrated/tiny_graph_pool_absolute_pipelined_pool.sv). The other tags resolve to 46c462e (golden RTL), 1a6ed2b (BRAM) and 2998461 (pipelined cascade).

This experiment uses Vivado 2025.2 GUI behavioral XSim on xczu7ev-ffvc1156-2-e. All weights are the existing HW/mem_tiny/conv_1_weights.mem through conv_4_weights.mem. There is no synthesis, implementation, host classifier execution, training or reference regeneration in this phase.

## Integration

The complete ordered RTL lists are [graph.list](graph.list) followed for full and stress runs by [full.list](full.list). Each run adds only its simulation top file (tb_graph.sv, tb_full.sv or tb_stress.sv). The package graph_pkg from mnist_pkg.sv comes first. There are three copied wrappers. The audit checks them byte for byte after applying just the listed substitutions and one comment edit.

| Protected module | Experimental module | Changed instance type |
|---|---|---|
| generate_graph_tiny_absolute | graph_c5 | u_feature_gen → feature_gen_tiny_absolute_pipelined |
| tiny_graph_conv1_absolute | frontend_c5 | graph → graph_c5 |
| tiny_graph_pool_absolute_pipelined_pool | accelerator_c5 | conv1_stage → frontend_c5 |

```text
accelerator_c5
  conv1_stage  frontend_c5
    graph  graph_c5
      u_edges_gen  edges_gen_tiny
      u_feature_gen  feature_gen_tiny_absolute_pipelined
        mean_pipe  tiny_absolute_mean_reciprocal
        normalize_pipe  tiny_absolute_q16_normalization
    conv1  convolution_tiny_conv1 (vector_multiplication_tiny)
  conv2_stage / conv3_stage / conv4_stage  convolution_tiny_int8_bram_pipelined
    tiny_context_memory_bram_param per stage (700 channels)
  pool_stage  tiny_mean_pool_pipelined (64 channels, MAX_EVENTS 16384)
    tiny_bounded_divider_pipelined
```

The graph accepts valid only on ready. Its transaction_active flag keeps ready low through the output pulse. The edge generator holds the accepted event and constructs 21 ordered slots. Its edge_event.valid pulse starts feature accumulation. The optimized feature stage registers event and edge metadata and carries the arithmetic through mean and normalization before SEND_OUTPUT. There is no feature-output ready or retry. The frontend reserves Conv1 from initial acceptance until Conv1 returns, and checks conv_ready on the graph pulse. The whole accelerator admits a new event only when all four receivers and the pool are ready and outstanding is clear. Conv4 valid clears outstanding. Receiver assertions guard each one-cycle handoff. This single-event reservation absorbs variable latency without changing control or introducing a FIFO.

Event words include timestamp, channel, is_last and valid. Each slot includes dt and is_connected. The final marker clears graph and convolution context validity, including BRAM validity rather than RAM contents. The pool consumes Conv4 valid and is_last, stops admission through ISSUE, DRAIN and HOLD, and clears on pooled transfer or reset. Synchronous reset flushes outstanding work and arithmetic valid state. The stage checks exercise the actual control protocol without imposing a fixed expected retirement cycle.

## Stimulus, capture and comparison method

Each paired simulation instantiates independent drivers on the same clock. A source presents the next event after acceptance and holds it until that particular top is ready. The full regression ties each sink ready high. The graph test aborts one extra probe per fixture during a busy edge scan, then replays the entire immutable sequence from event zero. The graph probe uses eight intervening falling edges plus a busy check. The dedicated integrated probes below use internal state or valid signals.

Each driver checks order, valid progression, metadata, packed edge vectors and values against the reference at its own transaction index. Full-stage pulses must occur in sequence, with no overlapping phases. The full bench packs byte channel 0 into the least significant byte and checks the complete layer word with four-state inequality. All three numerical comparisons are independently recomputed offline by [verify.py](verify.py) on actual indexed captures. It compares both RTL streams directly to one another and individually to the integer files. No simultaneous-cycle matching is used.

The fixture sources are HW/verification/tiny_absolute_graph/<dataset>/{events,edges,features,integer}.mem, tiny_absolute_layers/<dataset>/conv{2,3,4}.mem and tiny_absolute_pool/<dataset>/pooled.mem under the same verification root. All feature files are checked against the five actual Phase 3C.3 captures. The classifier_reference.json integer_conv and pytorch_conv pooled vectors provide additional SHD comparisons.

The preserved raw graph streams g0.txt and g1.txt contain actual event, 357-bit edge vector and timestamp/channel pair followed by input, edge and graph cycle numbers. Full streams events0.txt and events1.txt contain five triples of metadata, edges and stage payload (graph, Conv1–4) followed by input, edge, graph, Conv1–4 and pooled transfer cycle numbers. Non-final events have a zero in the last field. Suffix 0 means protected and 1 means optimized. Actual pooled captures are retained in [evidence](evidence/). Generated projects, working logs and bulk streams remain under ignored runs/. The JSON identifies the run directories and hashes.

## Execution

From the repository root, with local graphical display access, the reproducible command sequence is

```bash
cd HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_feature_integrated
bash run.sh graph directed random sample_0 sample_1 sample_2
bash run.sh full directed random sample_0 sample_1 sample_2
bash run.sh stress directed
python3 -B summarize.py evidence_new
bash audit.sh
```

Each invocation locks the experiment, checks for active tools, requires 8 GiB available memory, 15 GiB disk and 10,000 free inodes where reported, and checks the installed Vivado version. Btrfs zero inode totals are unavailable. Each fixture gets a fresh directory, project, local TMPDIR and 600-second watchdog. There is no synthesis memory cap. GUI simulation uses mt_level off, runtime all, explicit run all and no waveform logging. A missing kernel PASS marker or a fatal/error line fails the runner. Python rechecks the completed streams. Initial graph comparisons were performed separately before the full campaign. The runner now includes that postcheck for both modes. To audit the preserved results after another campaign, keep the recorded run directories. The summarizer selects the latest successful run per fixture.

Two early directed GUI attempts are preserved. graph_directed_CI94Jso3 failed to connect to the sandboxed X11 display and reported an unavailable part during failed GUI initialization. Running the same part with authorized display access fixed startup. graph_directed_K1zv7zUj loaded the snapshot with an empty custom wave script but never advanced time. The missing marker rejected the attempt. Explicit run all fixed the runner without an RTL or reference change.

## Counting and timing conventions

All interval measurements use rising edges before nonblocking updates. Input acceptance is valid and ready together. Graph latency ends on the graph output pulse sampled by Conv1. Feature latency begins when the edge pulse reaches the feature generator. Phase 3C.3 used a one-time-unit delay after the producing edge to observe the newly registered result. Its 24 and 29 cycles therefore correspond to 25 and 30 cycles at the consuming edge here. Convolution service time is stage output edge minus stage input edge. Event latency ends at Conv4. Final-event latency starts at the last accepted external event. Pool finalization starts at the last Conv4 pulse. Sink valid and transfer coincide when ready stays high. Sample cycles count both the first accepted event edge and the pooled transfer edge, so successive samples partition each stream exactly. No gap between unrelated fixture runs is timed.

Counts for graph and full campaigns intentionally reuse the same 35,786 inputs. The three comparison paths also reuse them. The 21-slot vector checks include disconnected slots and their time fields. One packed comparison verifies all constituent scalars. Scalar coverage is distinct from the number of comparison instructions. Cycle counts below count monitor iterations, not individual Boolean subexpressions or unique inputs. Each graph run has an additional four-edge drain and each full run has a 12-edge drain per lane, outside reported main loop cycles.

The main loops check valid ordering, unknown control values, mutually exclusive ready/busy, stage ownership and receiver availability. The graph requires ready exactly when its outstanding count is zero. The full driver keeps valid asserted and the capture checker verifies that the next event was accepted on the very next edge after Conv4 or the final pooled transfer. Thus intervals include real context and pool work. They measure independent saturation under these particular fixtures. No system-level clock or universal worst-case input rate follows.

## Integrity and provenance

The preflight ran the Phase 3C.4 audit before adding this experiment. [initial_paths.txt](initial_paths.txt) and [initial.sha256](initial.sha256) cover the 134 pre-existing non-ignored Git untracked paths. The current audit runs those same checks with only this experiment excluded from the old inventory comparison. Existing manifests stay byte-identical. Phase 3C.1 hashes for the report and initial inventory were retrospective, with contemporaneous provenance only for the validator and arithmetic JSON. Phase 3C.3 recorded an initial status count of 85 versus 86 paths subsequently enumerated. Both records remain as found.

The unrelated SW/verification/edge_generator_randomized/SHA256SUMS.txt still lists two absent historical files, edge_generator.cpython-311-x86_64-linux-gnu.so and verification/edge_generator_randomized/random_edge_precision_diagnostic.log. Its data/dataset.py digest is stale. Current SHA256 7258b25cd565c65e529d5346bf2209347a44218b1c75a8691c21ac74b2d9d8ad matches the golden tag. The other three entries pass. No changes were made to software.

The protected Phase 3C.4 manifest covers 123 payloads and its standalone checkpoint is 461,752 bytes. External manifests are under ~/MAINPROJECT/FPGA_BASELINE_BACKUPS/tiny_pipelined_v1/manifests and tiny_pipelined_pool_v1. The original fedora_hw_dev worktree retains its existing status at 1a6ed2b. The three DCP SHA256 digests in feature, integrated pool and standalone pool order are

```text
71287c10ba72248fbd90ae0f65523577ca742fb38ba5eaa8d4353c6f51532893
839ae8e7cafe2f54f09d3adce9f30737f1a9bfafbaf9e00382511891244402f6
81316862e01dcc324eec49f1ee81e059915bc244304b1c2fa2d1d45025c66cd5
```

## Graph results

Both graph drivers accepted, checked and completed every listed fixture event. Each also accepted and reset-aborted five probes across the five runs. This gives 35,791 accepted = 35,786 completed + 5 aborted per graph driver. All three comparison paths matched.

| Dataset | Events | Samples | Connected | No neighbors | All 21 | Protected cycles | Optimized cycles |
|---|---:|---:|---:|---:|---:|---:|---:|
| Directed | 32 | 5 | 220 | 6 | 2 | 2,272 | 2,432 |
| Random | 4,671 | 20 | 19,427 | 1,062 | 0 | 331,641 | 354,996 |
| SHD 0 | 11,273 | 1 | 159,422 | 177 | 628 | 800,383 | 856,748 |
| SHD 1 | 9,386 | 1 | 136,625 | 200 | 696 | 666,406 | 713,336 |
| SHD 2 | 10,424 | 1 | 138,353 | 202 | 536 | 740,104 | 792,224 |
| Total | 35,786 | 28 | 454,047 | 1,647 | 1,862 | 2,540,806 | 2,719,736 |

Each graph comparison path covers 35,786 event words, 751,506 ordered 17-bit slots and 71,572 scalar feature values. The edge pulse reached the feature stage 45 cycles after admission. The graph pulse reached the consumer after exactly 70 versus 75 cycles. Independent saturated intervals were 71 versus 76 cycles throughout. The graph transaction flag clears on the consuming edge and permits admission on the following edge. These measurements are distinct from the standalone feature's 25 and 30 cycle intervals.

## Integrated A/B results

Each accelerator accepted 35,786 events, retired 35,786 at each layer and transferred 28 pooled vectors. There were zero aborts or mismatches in the normal streams. The graph table above gives the identical input populations. Every timing field was compared across indexed events after accounting for accumulated offsets. Including transfer edges, each sample added exactly five cycles per accepted event.

| Fixture | Protected cycles | Optimized cycles | Increase | Final input to transfer, mean protected → optimized |
|---|---:|---:|---:|---:|
| Directed | 37,666 | 37,826 | 160 | 931.6 → 936.6 |
| Random | 3,872,451 | 3,895,806 | 23,355 | 739.4 → 744.4 |
| SHD 0 | 23,296,851 | 23,353,216 | 56,365 | 386 → 391 |
| SHD 1 | 19,879,392 | 19,926,322 | 46,930 | 386 → 391 |
| SHD 2 | 20,418,558 | 20,470,678 | 52,120 | 386 → 391 |
| Total | 67,504,918 | 67,683,848 | 178,930 | 735.857 → 740.857 |

| Comparisons | Protected vs integer | Optimized vs integer | Optimized vs protected |
|---|---:|---:|---:|
| Metadata at graph and four layers | 178,930 | 178,930 | 178,930 |
| Ordered slots at graph and four layers | 3,757,530 | 3,757,530 | 3,757,530 |
| Feature scalars | 71,572 | 71,572 | 71,572 |
| Conv1 bytes | 286,288 | 286,288 | 286,288 |
| Conv2 bytes | 572,576 | 572,576 | 572,576 |
| Conv3 bytes | 1,145,152 | 1,145,152 | 1,145,152 |
| Conv4 bytes | 2,290,304 | 2,290,304 | 2,290,304 |
| Pool bytes | 1,792 | 1,792 | 1,792 |
| Total Conv1–4 and pool bytes | 4,296,112 | 4,296,112 | 4,296,112 |
| Mismatches | 0 | 0 | 0 |

Service and throughput measurements use minimum / weighted mean / maximum cycles. Stage averages weight events, final latencies weight samples and interval averages weight the 35,781 within-fixture gaps.

| Measurement | Protected | Optimized |
|---|---:|---:|
| Input acceptance interval | 313 / 1886.528 / 2917 | 318 / 1891.528 / 2922 |
| Conv1 service | 46 | 46 |
| Conv2 service | 44 / 297.757 / 464 | 44 / 297.757 / 464 |
| Conv3 service | 60 / 516.762 / 816 | 60 / 516.762 / 816 |
| Conv4 service | 92 / 954.773 / 1520 | 92 / 954.773 / 1520 |
| External input to Conv4 | 312 / 1885.292 / 2916 | 317 / 1890.292 / 2921 |
| Final Conv4 to pool valid | 74 | 74 |
| Final input to pool valid and transfer | 386 / 735.857 / 2866 | 391 / 740.857 / 2871 |

At continuous valid and always-ready sink the two drivers achieved 530.124 and 528.723 events per million simulated cycles including finalization. The new feature stage increased the combined cycle count by 0.2651%, reducing event rate at equal clock by 0.2644%. The arithmetic II of one does not set the serialized cascade's interval. [Timing CSV](evidence/timing.csv) and [sample duration CSV](evidence/samples.csv) contain all fixture statistics and individual sample durations.

## Pool capture handoff

The SHA256 values below cover the exact optimized hexadecimal .mem files, including newlines. Each matches the protected lane, immutable pooled.mem and saved Phase 3B.5 capture byte for byte. The empty historical sample_0 timeout file was preserved and the successful sample_0_retry600 capture used. Channel zero occupies the low byte. All 192 SHD bytes also match both stored integer_conv and pytorch_conv arrays.

| Fixture | SHA256 |
|---|---|
| [directed](evidence/directed_pool1.mem) | `c0c0c78968336cb66a0b46e73a7d7800ca7127b2f332282c5b40563797bd6e75` |
| [random](evidence/random_pool1.mem) | `6344fcde73bd0f2286ba57711d98886f4b16c2f447bc238f6237823666bff936` |
| [sample_0](evidence/sample_0_pool1.mem) | `c6fd5a8ee3f7fa5b802dead4bfcd2f499a2aacc4d43a2718c2f347b72780f729` |
| [sample_1](evidence/sample_1_pool1.mem) | `c44d4a35727c9f0e374980d7592112427edeaa88839ad2b1c716d5d04d3c1078` |
| [sample_2](evidence/sample_2_pool1.mem) | `238c144d06dcfb3306fe7ed0bbcf96480621fc8b0652011eccdf56858183af0d` |

## Flow, reset and recovery

[Stress transcript](evidence/stress_directed_bxhWwotw.log) records each probe on both independent lanes. Target 0 resets after four idle cycles. Targets 1–5 use edge_busy, accumulation with counter 10, mean s2_valid, normalization s2_valid and SEND_OUTPUT before retirement. The protected mean and normalization use CALCULATE_MEAN and QUANTIZE instead of pipeline valid signals. Targets 6–9 observe Conv1 busy and s2_valid for each INT8 unit. Target 10 resets a partially accumulated pool at count 1. Target 11 waits for divider_out_valid and target 12 holds pooled valid for nine blocked cycles before reset. All active targets use observed state. The probes drive reset at a falling edge and hold it for three rising edges.

| Stress measurement | Protected | Optimized |
|---|---:|---:|
| Non-reset monitor cycles | 45,690 | 45,971 |
| Held-valid input cycles while blocked | 37,050 | 37,205 |
| Accepted / Conv4 completed / event aborts | 59 / 50 / 9 | 59 / 50 / 9 |
| Accepted final markers / pooled transfers / discarded final results | 20 / 18 / 2 | 20 / 18 / 2 |
| Post-reset recoveries | 13 | 13 |
| Recovery input to valid and transfer | 386 | 391 |
| Stable blocked pool cycles | 74 | 74 |
| Zero / maximum degree graph outputs | 26 / 2 | 26 / 2 |

Each reset recovery accepted directed event 28 on the first active edge and produced its correct single-event sample. Probes 11 and 12 used the distinct sample at indices 24–25 before reset. The count-1 abort discards partial state without a final marker. Nine earlier probes abort the event before Conv4. Two later probes discard an outstanding sample after Conv4. No reset-aborted item reappeared.

The subsequent 32-event stream includes consecutive samples, two seven-cycle gaps while ready and five pooled holds of 11 to 15 cycles. Stable valid, all 64 bytes and error status were checked under backpressure, including the held reset. The following table measures final input to first valid and transfer.

| Sample | Protected valid / transfer | Optimized valid / transfer |
|---|---:|---:|
| 0 | 2866 / 2877 | 2871 / 2882 |
| 1 | 510 / 522 | 515 / 527 |
| 2 | 386 / 399 | 391 / 404 |
| 3 | 386 / 400 | 391 / 405 |
| 4 | 510 / 525 | 515 / 530 |

No dropped, duplicated or stale transactions, mixed sample values, unstable held outputs or numerical errors were observed. The stress stream reuses directed data. It does not expand the count of distinct fixture inputs.

## Evidence, limitations and decision

[Results JSON](evidence/results.json) contains the per-run metrics. [Comparison CSV](evidence/comparisons.csv) separates graph and integrated paths. Each successful run has a compact kernel transcript. The [raw capture inventory](evidence/raw_captures.sha256) covers 20 event streams, 10 pooled files and 11 kernel logs in ignored runs/. Verify the [portable manifest](PHASE3C5_SHA256SUMS.txt) with sha256sum -c from the repository root. It covers the compact evidence, scripts, wrappers, documentation and raw inventory. The complete local audit also requires the raw files and previously protected backups.

Vivado printed unrelated board catalog warnings and a VRFC 10-3532 generic override warning on the auxiliary glbl module. The actual testbench tops receive W1 through W4 as shown by the elaboration commands and named driver instances. The output checks exercise all four weight files. The two early GUI attempts preceded the 11 successful runs. No functional mismatches required fixes.

**Phase 3C.5 passes** for these behavioral fixtures. The stress scenarios are finite tests, not a formal proof. These three SHD samples provide no new full-test hardware accuracy result. Clock frequency, routing, resource use and physical timing of this integrated design remain unknown.

After approval, begin Phase 3C.6 with the unchanged host C classifier and the three optimized pool1 captures. Then use a fresh, bounded, checkpoint-first 10 ns OOC synthesis of accelerator_c5 on the same part, preserving weights and the Phase 3B strategy. Compare utilization, mapped critical paths, internal coverage and pre-route setup/hold against Phase 3B.6, with particular attention to the standalone feature's small hold margin. Neither step has started.
