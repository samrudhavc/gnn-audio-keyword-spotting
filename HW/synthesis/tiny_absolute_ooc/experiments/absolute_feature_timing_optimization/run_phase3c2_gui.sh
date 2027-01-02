#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(cd -- "$script_dir/../../../../.." && pwd)
results_dir="$script_dir/results"
scratch_dir="$results_dir/tmp"
mkdir -p "$scratch_dir"
if pgrep -x vivado >/dev/null || pgrep -x xsim >/dev/null || pgrep -x xelab >/dev/null || pgrep -x xvlog >/dev/null; then
    echo "An existing Vivado/XSim process is active; refusing concurrent launch." >&2
    exit 2
fi
available_kib=$(awk '/MemAvailable:/ {print $2}' /proc/meminfo)
if [[ -z "$available_kib" || "$available_kib" -lt 3000000 ]]; then
    echo "Insufficient available RAM for the established GUI simulation workflow." >&2
    exit 2
fi
avail_kib=$(df -Pk "$results_dir" | awk 'NR==2 {print $4}')
if [[ -z "$avail_kib" || "$avail_kib" -lt 2000000 ]]; then
    echo "Less than 2 GiB free in repository results filesystem." >&2
    exit 2
fi
export TMPDIR="$scratch_dir"
export TEMP="$scratch_dir"
export TMP="$scratch_dir"
source /opt/Xilinx/2025.2/Vivado/settings64.sh
cd "$repo_root"
run_stamp=$(date +%Y%m%d_%H%M%S)
run_log="$results_dir/run_${run_stamp}.log"
run_journal="$results_dir/run_${run_stamp}.jou"
summary_log="$results_dir/compact_${run_stamp}.log"
timeout --signal=TERM --kill-after=20s 900s \
    vivado -mode gui -source "$script_dir/run_phase3c2_gui.tcl" \
    -log "$run_log" \
    -journal "$run_journal"

grep -E "PHASE3C2_RUN_BEGIN|_PASS|FAIL|fatal|errors=[1-9]" "$run_log" > "$summary_log" || true
pass_count=$(grep -c "_PASS" "$summary_log" || true)
if [[ "$pass_count" -lt 4 ]]; then
    echo "One or more Phase 3C.2 directed PASS markers are missing; inspect $run_log" >&2
    exit 1
fi
