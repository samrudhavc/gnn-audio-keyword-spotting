#!/usr/bin/env bash
set -euo pipefail
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(cd -- "$script_dir/../../../../../../" && pwd)
result_dir="$script_dir/results"
mkdir -p "$result_dir/tmp" "$result_dir/feature_captures"
for proc in vivado xsim xelab xvlog; do
    if pgrep -x "$proc" >/dev/null; then echo "Active $proc process; refusing parallel Vivado/XSim run." >&2; exit 2; fi
done
available_kib=$(awk '/MemAvailable:/ {print $2}' /proc/meminfo)
free_kib=$(df -Pk "$result_dir" | awk 'NR==2 {print $4}')
if [[ -z "$available_kib" || "$available_kib" -lt 3000000 ]]; then echo "RAM preflight below 3 GiB." >&2; exit 2; fi
if [[ -z "$free_kib" || "$free_kib" -lt 2000000 ]]; then echo "Scratch filesystem preflight below 2 GiB." >&2; exit 2; fi
export TMPDIR="$result_dir/tmp" TEMP="$result_dir/tmp" TMP="$result_dir/tmp"
source /opt/Xilinx/2025.2/Vivado/settings64.sh
cd "$repo_root"
python3 "$script_dir/generate_phase3c3_fixtures.py"
stamp=$(date +%Y%m%d_%H%M%S)
log="$result_dir/run_${stamp}.log"
journal="$result_dir/run_${stamp}.jou"
timeout --signal=TERM --kill-after=30s 1800s vivado -mode gui \
    -source "$script_dir/run_phase3c3_gui.tcl" -log "$log" -journal "$journal"
compact="$result_dir/compact_${stamp}.log"
grep -E 'PHASE3C3_(BEGIN|END|ALL_RUNS_RETURNED)|PHASE3C3_.*PASS|FEATURE_PIPELINE_EQUIV_PASS|FEATURE_RESET_RECOVERY_PASS|FAIL|fatal|errors=[1-9]' "$log" > "$compact" || true
actual=$(grep -c 'PASS' "$compact" || true)
if [[ "$actual" -lt 9 ]] || ! grep -q PHASE3C3_ALL_RUNS_RETURNED "$compact"; then
    echo "Missing Phase 3C.3 completion markers ($actual PASS markers; expected at least 9). Inspect $log" >&2
    exit 1
fi
python3 "$script_dir/summarize_phase3c3.py"
echo "Phase 3C.3 suite completed; compact evidence: $compact"
