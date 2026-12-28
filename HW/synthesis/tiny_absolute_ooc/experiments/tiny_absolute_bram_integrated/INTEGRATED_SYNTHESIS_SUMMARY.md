# Integrated Tiny BRAM accelerator OOC synthesis

## Status

**Recovery update:** the missing timing, hold, DRC, methodology, clock, and
constraint reports were recovered in a separate run. See
`INTEGRATED_TIMING_RECOVERY_SUMMARY.md` and
`results/synthesis/recovery_20261228_210512/`. The status below describes
only the original timed-out run and remains preserved as its historical
record.

Vivado completed `synth_design` for the functionally verified
`tiny_graph_pool_absolute_bram` top. It reported zero synthesis errors and
zero critical warnings. The runner's 300-second timeout then expired while
the Tcl script was generating post-synthesis timing reports. The completed
utilization and hierarchical-utilization reports are valid and preserved;
the timing summary, critical-path report, RAM report command, and DRC command
did not complete. This is a **successful synthesis with incomplete report
collection**, not a synthesis failure. No retry was made.

## Baseline and parameter integrity

- Branch: `fedora_hw_dev`
- Golden commit: `46c462ed1dfd25086ad23c46fab61f271ab4cd83`
- Golden tag: `tiny-absolute-rtl-verified-v1`
- Functional matrix: 70,689,736 checks, plus 2,758 flow/reset checks; zero errors.
- Vivado: 2025.2, build 6299465.
- Part: `xczu7ev-ffvc1156-2-e`.
- Top: `tiny_graph_pool_absolute_bram`.
- Clock constraint: 10.000 ns on `clk`; there are no top-level input/output delay constraints.
- Threads: one (`general.maxThreads=1`).
- Virtual address limit: 6,291,456 KiB.
- Wall timeout: 300 seconds, with 30-second TERM-to-KILL grace.
- `TMPDIR`: run-local directory below this experiment's persistent result path.

The source order was:

1. `HW/src/mnist_pkg.sv`
2. `HW/src/edges_gen_tiny.sv`
3. `HW/src/feature_gen_tiny_absolute.sv`
4. `HW/src/generate_graph_tiny_absolute.sv`
5. `HW/src/vector_multiplication_tiny.sv`
6. `HW/src/convolution_tiny_conv1.sv`
7. `HW/src/tiny_graph_conv1_absolute.sv`
8. `experiments/int8_bram_generalized/tiny_context_memory_bram_param.sv`
9. `experiments/int8_bram_generalized/convolution_tiny_int8_bram_generalized.sv`
10. `HW/src/tiny_mean_pool.sv`
11. `tiny_graph_pool_absolute_bram.sv`

The testbenches, golden Conv2–Conv4 comparison wrappers, original shared
INT8 engine, specialized Conv2 engine, classifier, and reference arrays were
not read by synthesis. String generics pointed to the four existing absolute
paths under `HW/mem_tiny/conv_{1,2,3,4}_weights.mem`; `MAX_EVENTS=16384`.

| Layer | Configuration used by integrated top |
|---|---|
| Conv1 | 4 message inputs, 8 outputs; 16-bit input/weight and 8-bit output; input/weight/output zero points 0/27166/123; Q32 multiplier 229 |
| Conv2 | 8 feature + 2 position inputs, 16 outputs; ZP 123/131/147; input scale Q32 261778656; multiplier 62865412; 700×64-bit context |
| Conv3 | 16 feature + 2 position inputs, 32 outputs; ZP 147/114/135; input scale Q32 302987200; multiplier 45890364; 700×128-bit context |
| Conv4 | 32 feature + 2 position inputs, 64 outputs; ZP 135/119/118; input scale Q32 263328320; multiplier 48936452; 700×256-bit context |
| Pool | 64 unsigned 8-bit channels; max 16,384 events; 15-bit count; 22-bit sums |

## Preflight and run record

The recorded preflight (`results/synthesis/run_20261228_204702/preflight.txt`)
showed 11,127,584 KiB available RAM, 8,387,940 KiB free swap, and 54,666,152
KiB free on the repository filesystem. No Vivado/XSim process was active.
Vivado version and the exact clock XDC are recorded there. Initial system
swap counters were `pswpin=0`, `pswpout=166` pages.
The repository Btrfs filesystem does not expose inode counts (`df -Pi` shows
zero counters); `/tmp` had 1,048,418 free inodes and was not used for this
run's temporary files.

Exact executed command, from the run directory:

```bash
ulimit -v 6291456
timeout --signal=TERM --kill-after=30s 300s \
  vivado -mode batch -nojournal -nolog \
  -source /home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main/HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/synth_integrated_ooc.tcl \
  -tclargs /home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main/HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_bram_integrated/results/synthesis/run_20261228_204702
```

The Tcl used `synth_design -top tiny_graph_pool_absolute_bram -part
xczu7ev-ffvc1156-2-e -mode out_of_context -flatten_hierarchy rebuilt`,
`MAX_EVENTS=16384`, and the four absolute trained weight paths. Source and
weight hashes are in the run's `source_hashes.txt`.

`synth_design` finished in 273 Tcl seconds / 4:33 Vivado elapsed time. The
whole wrapper stopped at exactly 5:00 with status 124 while
`report_timing_summary` was updating timing parameters. This was a timeout,
not an allocator exception, signal fault, or reported kernel OOM kill. The
final `/usr/bin/time` record only measured the wrapper process and reported
3,512 KiB RSS, so it is not a useful Vivado peak-RSS measurement. Vivado's
own synthesis telemetry is used below. Host global swap counters rose by 4
pages in and 11,844 pages out during the run (about 46 MiB written); this is
not a per-process counter.

## Measured utilization

From the completed `utilization.rpt` for synthesized design state:

| Resource | Used | Available on selected part | Utilization |
|---|---:|---:|---:|
| CLB LUTs | 31,961 | 230,400 | 13.87% |
| LUT as logic | 31,257 | 230,400 | 13.57% |
| LUT as memory | 704 | 101,760 | 0.69% |
| CLB registers / flip-flops | 12,919 | 460,800 | 2.80% |
| CARRY8 | 2,450 | 28,800 | 8.51% |
| RAMB36E2 | 14 | 312 | 4.49% |
| RAMB18E2 | 1 | 624 | 0.16% |
| BRAM tile equivalents | 14.5 | 312 | 4.65% |
| URAM | 0 | 96 | 0.00% |
| DSP48E2 | 43 | 1,728 | 2.49% |

The hierarchical report shows the three context payloads mapped as expected:
Conv2 700×64 → 2 RAMB36E2; Conv3 700×128 → 4 RAMB36E2; Conv4 700×256 →
7 RAMB36E2 + 1 RAMB18E2. These total 13.5 BRAM36 equivalents. The full
design uses 14.5 equivalents, leaving one additional RAMB36E2 in the
synthesized design. The reports do not establish its semantic source, so it
is left unattributed. Preliminary `weight_words` ROM entries were reported
as LUTs. The graph and Conv1 context arrays use 704 LUTRAM cells total.

Hierarchical utilization (LUTs / FFs / BRAM36 / BRAM18 / DSP):

| Hierarchy | LUTs | FFs | RAMB36 | RAMB18 | DSP |
|---|---:|---:|---:|---:|---:|
| Absolute graph + Conv1 stage | 9,383 | 4,105 | 0 | 0 | 34 |
| Conv2 generalized BRAM | 4,011 | 1,839 | 2 | 0 | 3 |
| Conv3 generalized BRAM | 5,809 | 2,169 | 4 | 0 | 3 |
| Conv4 generalized BRAM | 9,682 | 2,814 | 7 | 1 | 3 |
| Mean pool | 3,076 | 1,991 | 0 | 0 | 0 |
| Top-level direct logic | 0 | 1 | 1 | 0 | 0 |
| **Top total** | **31,961** | **12,919** | **14** | **1** | **43** |

The 43 DSP48E2 count agrees with the 32 Conv1 MAC DSPs, nine INT8-layer
DSPs, and two absolute feature-quantization DSPs seen in standalone and
hierarchical reports. The final primitive report lists 2,450 CARRY8,
31,257 logic LUTs, 704 RAMD64E LUT cells, 43 DSP48E2, 14 RAMB36E2, and one
RAMB18E2.

## Integrated versus standalone OOC subtotal

| Resource | Standalone subtotal | Integrated measured | Difference | Difference (%) |
|---|---:|---:|---:|---:|
| LUTs | 32,593 | 31,961 | -632 | -1.94% |
| FFs | 12,913 | 12,919 | +6 | +0.05% |
| BRAM36 equivalents | 14.5 | 14.5 | 0 | 0.00% |
| DSP48E2 | 43 | 43 | 0 | 0.00% |

The hierarchy is consistent with lower LUT counts after integrating and
flattening: graph + Conv1 is 259 LUTs below the two standalone totals;
Conv2, Conv3, Conv4, and pooling are lower by 118, 178, 61, and 16 LUTs,
respectively. These are observed differences only; the reports do not
isolate which cross-boundary sharing or pruning caused them. FF, BRAM, and
DSP differences are small or zero. This subtotal comparison is not a
physical implementation estimate.

## Timing, warnings, and report gaps

The synthesis timing-optimization phase itself completed, but no final
timing report was saved before the wrapper timeout. Therefore WNS, TNS,
failing endpoint count, unconstrained endpoint count, worst startpoint and
endpoint, path delay split, and logic levels are **unavailable**. The XDC
only creates the 10 ns clock; top-level I/O delays are absent. No timing
closure claim is made. `critical_paths.rpt`, `timing_summary.rpt`,
`ram_utilization.rpt`, and `drc.rpt` do not exist; DRC did not run.

Vivado reported `synth_design` peak memory 4,299.543 MB; synthesis peak PSS
was 6,647.066 MB overall (main 3,469.884 MB, forked 3,507.035 MB), and peak
VSS was 10,793.402 MB overall (main 4,295.629 MB, forked 6,497.777 MB).
These aggregate PSS/VSS values are Vivado telemetry and can exceed the
per-process 6 GiB virtual-address limit because Vivado reports main and
forked processes together. The runner's external timeout fired during report
generation at five minutes. The log has 158 infos, 30 warning messages,
zero critical warnings, and zero errors at `synth_design` completion; the
synthesis summary line reports four warnings. Warnings include infeasible
`ram_style="block"` on the graph-generator context mapping to LUTRAM,
generated RAM output-register timing advisories, and synthesis/package
notices. Full warning text is in `vivado.log`.

The standalone WNS figures (graph -8.131 ns, Conv1 -5.157 ns, Conv2
-8.281 ns, Conv3 -12.371 ns, Conv4 -16.536 ns, pooling -8.878 ns) are not
substitutes for the missing integrated timing result. The integrated
critical hierarchy and dominant path cannot be determined from this run.
Based on the already measured standalone evidence only, future timing
investigation should start with Conv4 and the absolute feature/pooling
division paths, then use a saved integrated synthesized checkpoint to
identify whether integration changes the path. No optimization is proposed
as implemented work.

## Preserved files and integrity

The complete run is under `results/synthesis/run_20261228_204702/`:

- `vivado.log`: synthesis and timeout transcript.
- `utilization.rpt`, `utilization_hierarchical.rpt`: completed reports.
- `preflight.txt`: resource snapshot, tool version, and XDC.
- `source_hashes.txt`: exact RTL and weight hashes consumed by the run.
- `resource_usage.txt`, `run_status.txt`: wrapper telemetry and status 124.
- `tmp/`: repository-local temporary directory (empty after cleanup).

The golden commit/tag, functional RTL, four weight memories, three
checkpoints, classifier parameters, and Phase 2N captures remain unchanged.
The source/weight hashes in the run record match the functional report. No
placement, routing, implementation, bitstream, staging, or commit was done.

## Recommended next phase

Review the successful synthesized utilization and BRAM mapping, alongside
the report-generation timeout. Before any further integrated run, decide
whether a separately authorized report-capture attempt is warranted. A
future runner should save a synthesized checkpoint immediately after
`synth_design`, then generate timing and DRC reports from that saved design
in a separately bounded report step. This run is not automatically retried.
