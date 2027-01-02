#!/usr/bin/env bash
set -euo pipefail
exp_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$exp_dir/../../../../.." && pwd)"
mode="${1:?usage: run_integrated_pool_gui.sh fixture <dataset> | flow_reset}"
dataset="${2:-}"
run_tag="${3:-}"
timeout_seconds="${TINY_POOL_TIMEOUT:-300}"
run_dir=""
if [[ "$mode" == fixture ]]; then
  case "$dataset" in
    directed) events=32; samples=5 ;;
    random) events=4671; samples=20 ;;
    sample_0) events=11273; samples=1 ;;
    sample_1) events=9386; samples=1 ;;
    sample_2) events=10424; samples=1 ;;
    *) echo "unknown fixture: $dataset" >&2; exit 2 ;;
  esac
  run_dir="$exp_dir/results/full_regression/$dataset${run_tag:+_$run_tag}"
  export TINY_POOL_TOP=tb_tiny_graph_pool_absolute_pipelined_pool
  export TINY_POOL_DATASET="$dataset" TINY_POOL_EVENTS="$events" TINY_POOL_SAMPLES="$samples"
  export TINY_POOL_CAPTURE="$run_dir/${dataset}_pipelined_pool.mem"
elif [[ "$mode" == flow_reset ]]; then
  run_dir="$exp_dir/results/flow_reset${run_tag:+_$run_tag}"
  export TINY_POOL_TOP=tb_tiny_graph_pool_absolute_pipelined_pool_flow_reset
elif [[ "$mode" == pool_reset_phases ]]; then
  run_dir="$exp_dir/results/pool_reset_phases${run_tag:+_$run_tag}"
  export TINY_POOL_TOP=tb_pool_reset_phases
else
  echo "unknown mode: $mode" >&2; exit 2
fi
if [[ -e "$run_dir/vivado.log" ]]; then
  echo "refusing to overwrite existing run: $run_dir" >&2; exit 2
fi
mkdir -p "$run_dir/tmp"
export TMPDIR="$run_dir/tmp" TINY_POOL_RUN_DIR="$run_dir" TINY_POOL_MODE="$mode"
if [[ -x /opt/Xilinx/2025.2/Vivado/settings64.sh ]]; then
  # shellcheck disable=SC1091
  source /opt/Xilinx/2025.2/Vivado/settings64.sh
fi
command -v vivado >/dev/null || { echo "Vivado 2025.2 is not on PATH" >&2; exit 2; }
if pgrep -af '[v]ivado|[x]sim|[x]elab|[x]vlog' >/dev/null; then
  echo "another Vivado/XSim process is active" >&2; exit 2
fi
printf 'mode=%s\ndataset=%s\nrepo_root=%s\nrun_dir=%s\nTMPDIR=%s\ntimeout_seconds=%s\n' \
  "$mode" "$dataset" "$repo_root" "$run_dir" "$TMPDIR" "$timeout_seconds" | tee "$run_dir/runner_metadata.txt"
cd "$repo_root"
timeout --signal=TERM --kill-after=15s "${timeout_seconds}s" vivado -mode gui \
  -log "$run_dir/vivado.log" -journal "$run_dir/vivado.jou" \
  -source "$exp_dir/setup_integrated_pool_gui.tcl"
