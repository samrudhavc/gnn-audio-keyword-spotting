#!/usr/bin/env bash
set -euo pipefail
test_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$test_dir/../../../../../../" && pwd)"
run_dir="$test_dir/results/run_full_profile_overflow"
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
printf 'top=tb_tiny_mean_pool_full_overflow\nrepo_root=%s\nrun_dir=%s\nTMPDIR=%s\n' \
  "$repo_root" "$run_dir" "$TMPDIR" | tee "$run_dir/runner_metadata.txt"
cd "$repo_root"
timeout --signal=TERM --kill-after=15s 300s vivado -mode gui \
  -log "$run_dir/vivado.log" -journal "$run_dir/vivado.jou" \
  -source "$test_dir/run_overflow_gui.tcl"
