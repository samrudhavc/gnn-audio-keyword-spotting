#!/usr/bin/env bash
set -euo pipefail
exp_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$exp_dir/../../../../.." && pwd)"
top="${1:?usage: run_pool_pipeline_gui.sh <divider|divider_full|pool|fixture>}"
dataset="${2:-}"
case "$top" in
  divider) sim_top=tb_tiny_bounded_divider_pipelined ;;
  divider_full)
    sim_top=tb_tiny_bounded_divider_full
    export TINY_POOL_CASES="$exp_dir/fixtures/divider_cases.mem"
    export TINY_POOL_TOKEN_COUNT="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["divider"]["records"])' "$exp_dir/fixtures/verification_fixture_manifest.json")"
    ;;
  pool) sim_top=tb_tiny_mean_pool_pipelined_equiv ;;
  stress) sim_top=tb_tiny_mean_pool_pipelined_stress ;;
  fixture)
    sim_top=tb_tiny_mean_pool_fixture_regression
    case "$dataset" in
      directed) events=32; samples=5 ;;
      random) events=4671; samples=20 ;;
      sample_0) events=11273; samples=1 ;;
      sample_1) events=9386; samples=1 ;;
      sample_2) events=10424; samples=1 ;;
      *) echo "fixture mode requires directed, random, sample_0, sample_1, or sample_2" >&2; exit 2 ;;
    esac
    ;;
  *) echo "unknown test '$top' (use divider, divider_full, pool, stress, or fixture)" >&2; exit 2 ;;
esac
if [[ "$top" == fixture ]]; then
  run_dir="${3:-$exp_dir/results/run_${top}_${dataset}_$(date +%Y%m%d_%H%M%S)}"
else
  run_dir="${2:-$exp_dir/results/run_${top}_$(date +%Y%m%d_%H%M%S)}"
fi
mkdir -p "$run_dir/tmp"
export TMPDIR="$run_dir/tmp"
if [[ -x /opt/Xilinx/2025.2/Vivado/settings64.sh ]]; then
  # shellcheck disable=SC1091
  source /opt/Xilinx/2025.2/Vivado/settings64.sh
fi
command -v vivado >/dev/null || { echo "Vivado 2025.2 is not on PATH" >&2; exit 2; }
if pgrep -af '[v]ivado|[x]sim|[x]elab|[x]vlog' >/dev/null; then
  echo "another Vivado/XSim process is active" >&2; exit 2
fi
export TINY_POOL_TOP="$sim_top"
export TINY_POOL_RUN_DIR="$run_dir"
if [[ "$top" == fixture ]]; then
  export TINY_POOL_DATASET="$dataset"
  export TINY_POOL_BASE="$repo_root/HW/verification/tiny_absolute_graph/$dataset"
  export TINY_POOL_LAYERS="$repo_root/HW/verification/tiny_absolute_layers/$dataset"
  export TINY_POOL_POOLS="$repo_root/HW/verification/tiny_absolute_pool/$dataset"
  export TINY_POOL_EVENTS="$events" TINY_POOL_SAMPLES="$samples"
  export TINY_POOL_CAPTURE="$run_dir/${dataset}_pipelined_pool.mem"
fi
printf 'top=%s\nrun_dir=%s\nTMPDIR=%s\n' "$sim_top" "$run_dir" "$TMPDIR" | tee "$run_dir/runner_metadata.txt"
cd "$repo_root"
timeout --signal=TERM --kill-after=15s 300s vivado -mode gui \
  -log "$run_dir/vivado.log" -journal "$run_dir/vivado.jou" \
  -source "$exp_dir/run_pool_pipeline_gui.tcl"
