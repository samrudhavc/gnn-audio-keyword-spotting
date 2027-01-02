#!/usr/bin/env bash
set -euo pipefail

exp_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$exp_dir/../../../../.." && pwd)"
mode="${1:-}"
run_id="${2:-}"
settings="${VIVADO_SETTINGS:-/opt/Xilinx/2025.2/Vivado/settings64.sh}"
case "$mode" in
    synth|report) ;;
    *) echo "usage: $0 <synth|report> <unique-run-id>" >&2; exit 2 ;;
esac
[[ -n "$run_id" && "$run_id" != *[!A-Za-z0-9_.-]* ]] || {
    echo "run id must contain only letters, digits, _, . or -" >&2; exit 2;
}
result_root="$exp_dir/results/synthesis"
run_dir="$result_root/$run_id"
if [[ "$mode" == synth ]]; then
    [[ ! -e "$run_dir" ]] || { echo "refusing to overwrite $run_dir" >&2; exit 73; }
    mkdir -p "$run_dir"
    session_dir="$run_dir/synthesis_session"
else
    [[ -f "$run_dir/tiny_mean_pool_pipelined_synth.dcp" ]] || {
        echo "report mode requires the saved checkpoint: $run_dir/tiny_mean_pool_pipelined_synth.dcp" >&2; exit 66;
    }
    session_dir="$run_dir/report_session_$(date +%Y%m%d_%H%M%S)"
    [[ ! -e "$session_dir" ]] || { echo "refusing to overwrite $session_dir" >&2; exit 73; }
    mkdir -p "$session_dir"
fi
mkdir -p "$session_dir"
mkdir -p "$result_root"
exec 9>"$result_root/.pipelined_pool_ooc.lock"
flock -n 9 || { echo "another pool synthesis/report session holds the lock" >&2; exit 75; }

for utility in timeout /usr/bin/time sha256sum python3; do
    command -v "$utility" >/dev/null || { echo "missing required utility: $utility" >&2; exit 127; }
done
[[ -r "$settings" ]] || { echo "Vivado settings not readable: $settings" >&2; exit 127; }
if ! command -v vivado >/dev/null 2>&1; then source "$settings"; fi
vivado_version="$(vivado -version | head -n 1)"
[[ "$vivado_version" == *"v2025.2"* ]] || {
    echo "preflight stop: expected Vivado 2025.2, found: $vivado_version" >&2; exit 70;
}
for tool in vivado xsim xelab xvlog; do
    if pgrep -x "$tool" >/dev/null 2>&1; then
        echo "preflight stop: active $tool process" >&2
        pgrep -ax "$tool" >&2 || true
        exit 70
    fi
done

session_dir="$(cd -- "$session_dir" && pwd)"
export TMPDIR="$session_dir/tmp"
mkdir -p "$TMPDIR"
mem_available_kb="$(awk '/MemAvailable:/ {print $2}' /proc/meminfo)"
swap_free_kb="$(awk '/SwapFree:/ {print $2}' /proc/meminfo)"
disk_free_kb="$(df -Pk "$session_dir" | awk 'NR==2 {print $4}')"
inode_free="$(df -Pi "$session_dir" | awk 'NR==2 {print $4}')"
if (( mem_available_kb < 8388608 )); then echo "preflight stop: MemAvailable=${mem_available_kb}KiB (<8GiB)" >&2; exit 70; fi
if (( swap_free_kb < 4194304 )); then echo "preflight stop: SwapFree=${swap_free_kb}KiB (<4GiB)" >&2; exit 70; fi
if (( disk_free_kb < 15728640 )); then echo "preflight stop: repository-local free disk=${disk_free_kb}KiB (<15GiB)" >&2; exit 70; fi
if (( inode_free > 0 && inode_free < 10000 )); then echo "preflight stop: free inodes=${inode_free} (<10000)" >&2; exit 70; fi

top="tiny_mean_pool_pipelined"
part="xczu7ev-ffvc1156-2-e"
threads=1
timeout_seconds=600
vm_limit_kib=6291456
if [[ "$mode" == synth ]]; then
    tcl_file="$exp_dir/synth_pipelined_pool_checkpoint.tcl"
    tcl_args=("$run_dir")
else
    tcl_file="$exp_dir/report_pipelined_pool_checkpoint.tcl"
    tcl_args=("$run_dir/tiny_mean_pool_pipelined_synth.dcp" "$session_dir/reports")
    mkdir -p "$session_dir/reports"
fi
{
    printf 'mode=%s\nrun_id=%s\nrun_dir=%s\nsession_dir=%s\nTMPDIR=%s\n' "$mode" "$run_id" "$run_dir" "$session_dir" "$TMPDIR"
    printf 'vivado_version=%s\n' "$vivado_version"
    printf 'part=%s\ntop=%s\nclock_period_ns=10.000\nthreads=%s\n' "$part" "$top" "$threads"
    printf 'virtual_address_limit_kib=%s\ntimeout_seconds=%s\n' "$vm_limit_kib" "$timeout_seconds"
    printf 'mem_available_before_kib=%s\nswap_free_before_kib=%s\ndisk_free_before_kib=%s\ninodes_free=%s\n' "$mem_available_kb" "$swap_free_kb" "$disk_free_kb" "$inode_free"
    printf '\n--- memory ---\n'; free -h
    printf '\n--- swap ---\n'; swapon --show
    printf '\n--- repository and TMPDIR filesystems ---\n'; df -h "$repo_root" "$TMPDIR"
    printf '\n--- inode availability ---\n'; df -i "$repo_root" "$TMPDIR"
    printf '\n--- process limits before batch cap ---\n'; ulimit -a
    printf '\n--- active Vivado/XSim processes ---\n'; pgrep -ax -f '(^|/)(vivado|xsim|xelab|xvlog)( |$)' || true
    printf '\n--- timing constraint ---\n'; cat "$repo_root/HW/synthesis/tiny_absolute_ooc/clock_10ns.xdc"
    printf '\n--- source and verification hashes ---\n'
    sha256sum \
        "$exp_dir/tiny_mean_pool_pipelined.sv" \
        "$exp_dir/tiny_bounded_divider_pipelined.sv" \
        "$repo_root/HW/src/tiny_mean_pool.sv" \
        "$repo_root/HW/synthesis/tiny_absolute_ooc/clock_10ns.xdc" \
        "$repo_root/HW/synthesis/tiny_absolute_ooc/results/tiny_mean_pool/run_20261228_01/utilization.rpt" \
        "$repo_root/HW/synthesis/tiny_absolute_ooc/results/tiny_mean_pool/run_20261228_01/timing_summary.rpt" \
        "$exp_dir/POOL_PIPELINE_VERIFICATION_SUMMARY.md" \
        "$exp_dir/PHASE3B3_SHA256SUMS.txt"
} > "$session_dir/preflight.txt" 2>&1

cd "$session_dir"
before_swap="$(awk '/pswpin|pswpout/ {printf "%s=%s ", $1, $2} END {print ""}' /proc/vmstat)"
ulimit -v "$vm_limit_kib"
set +e
/usr/bin/time -v -o "$session_dir/resource_usage.txt" \
    timeout --signal=TERM --kill-after=30s "${timeout_seconds}s" \
    vivado -mode batch -nojournal -nolog -source "$tcl_file" -tclargs "${tcl_args[@]}" \
    > "$session_dir/vivado.log" 2>&1 &
job_pid=$!
python3 "$exp_dir/monitor_vivado_memory.py" "$job_pid" "$session_dir/memory_telemetry.tsv" \
    > "$session_dir/telemetry_summary.txt" 2>&1 &
monitor_pid=$!
wait "$job_pid"
status=$?
wait "$monitor_pid"
monitor_status=$?
set -e
printf 'runner_exit_status=%s\n' "$status" > "$session_dir/run_status.txt"
printf 'monitor_exit_status=%s\n' "$monitor_status" >> "$session_dir/run_status.txt"
printf 'vmstat_before=%s\n' "$before_swap" >> "$session_dir/run_status.txt"
printf 'vmstat_after=%s\n' "$(awk '/pswpin|pswpout/ {printf "%s=%s ", $1, $2} END {print ""}' /proc/vmstat)" >> "$session_dir/run_status.txt"
printf 'session_finished=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$session_dir/run_status.txt"
cat "$session_dir/run_status.txt"
cat "$session_dir/telemetry_summary.txt"
tail -n 4 "$session_dir/vivado.log"
exit "$status"
