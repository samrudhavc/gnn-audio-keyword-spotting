# Tiny mean pool OOC run metadata

- Command: `bash HW/synthesis/tiny_absolute_ooc/run_mean_pool_ooc.sh run_20261228_01`
- Vivado: 2025.2, build 6299465
- Part: `xczu7ev-ffvc1156-2-e`
- Top: `tiny_mean_pool`
- Parameters: `CHANNELS=64`, `MAX_EVENTS=16384`, `COUNT_WIDTH=15`, `SUM_WIDTH=22`
- Clock constraint: `HW/synthesis/tiny_absolute_ooc/clock_10ns.xdc` (10.000 ns)
- Synthesis threads: 1
- Virtual-address limit: 6 GiB (`ulimit -v 6291456` KiB)
- Timeout: 300 seconds
- Temporary directory: this run directory's `tmp/`
- Synthesis elapsed: 139.049 s
- Full command elapsed: 3:03.31
- `/usr/bin/time` peak RSS: 3,856,824 KiB; swap operations: 0; exit status: 0
- Vivado synth peak PSS/VSS: 3,425.891 / 5,687.098 MB
- Synthesis result: success, 0 errors, 0 critical warnings; 1 synthesis warning
- Final reports: `utilization.rpt`, `utilization_hierarchical.rpt`, `ram_utilization.rpt`, `timing_summary.rpt`, `critical_paths.rpt`, `logic_levels.rpt`, and `drc.rpt`

SHA-256 values captured in `run_environment.txt`:

| Artifact | SHA-256 |
|---|---|
| `HW/src/tiny_mean_pool.sv` | `f3af633911597a015274ac82b23ea325ad591bbc8417cfcdbf827d88cddad37c` |
| `HW/src/tiny_graph_pool_absolute.sv` | `81bdd71bb2b370cbab483d6f42ecb09e8599aaba457ab382d1c63b4eae0f5387` |
| Tiny quantized checkpoint | `944c4e7319411d8d687dd57ff41a99f33e90ecdac4ea39928f29a725e88e60e7` |
| Conv1 weight memory | `97a4408eef2cd89f61a731dde14533833aca2c997016d8bf96357e3b7d1ffb69` |
| Conv2 weight memory | `792ae030c889b6e200bdf7cc2f4ccc244e34181d90012d1f3ec3b75d2cbd5183` |
| Conv3 weight memory | `85ab9b434580a09d1301d8b347891b4b790cdd5b5dcb4412e1b2918474e33506` |
| Conv4 weight memory | `a9e404d30b0b72fd996befbf4b9c129888ce9050938b8237a27a6a948c7c62e9` |
| FC parameter header | `7f0f83e4960af95e3d5c9db10b546a33c3d29d590985dcc0c6794ab856200993` |

The functional pooling RTL hash was also checked against the file at tag
`tiny-absolute-rtl-verified-v1`; both hashes matched.
