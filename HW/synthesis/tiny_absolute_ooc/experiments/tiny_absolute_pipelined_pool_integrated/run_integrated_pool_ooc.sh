#!/usr/bin/env bash
set -euo pipefail

exp_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$exp_dir/../../../../.." && pwd)"
mode="${1:-}"
run_id="${2:-}"
settings="${VIVADO_SETTINGS:-/opt/Xilinx/2025.2/Vivado/settings64.sh}"
case "$mode" in synth|report) ;; *) echo "usage: $0 <synth|report> <unique-run-id>" >&2; exit 2 ;; esac
[[ -n "$run_id" && "$run_id" != *[!A-Za-z0-9_.-]* ]] || { echo "invalid run id" >&2; exit 2; }
result_root="$exp_dir/results/synthesis"
run_dir="$result_root/$run_id"
if [[ "$mode" == synth ]]; then
    [[ ! -e "$run_dir" ]] || { echo "refusing to overwrite $run_dir" >&2; exit 73; }
    mkdir -p "$run_dir"
    session_dir="$run_dir/synthesis_session"
else
    [[ -f "$run_dir/tiny_graph_pool_absolute_pipelined_pool_synth.dcp" ]] || { echo "saved DCP required for report mode" >&2; exit 66; }
    session_dir="$run_dir/report_session_$(date +%Y%m%d_%H%M%S)"
    [[ ! -e "$session_dir" ]] || { echo "refusing to overwrite $session_dir" >&2; exit 73; }
fi
mkdir -p "$session_dir" "$result_root"
exec 9>"$result_root/.integrated_pool_ooc.lock"
flock -n 9 || { echo "another OOC Vivado session holds the lock" >&2; exit 75; }

for utility in timeout /usr/bin/time sha256sum python3; do command -v "$utility" >/dev/null || { echo "missing utility $utility" >&2; exit 127; }; done
[[ -r "$settings" ]] || { echo "Vivado settings unreadable: $settings" >&2; exit 127; }
source "$settings"
vivado_version="$(vivado -version | head -n 1)"
[[ "$vivado_version" == *"v2025.2"* ]] || { echo "expected Vivado 2025.2, got $vivado_version" >&2; exit 70; }
for tool in vivado xsim xelab xvlog; do
    if pgrep -x "$tool" >/dev/null 2>&1; then echo "preflight stop: active $tool" >&2; pgrep -ax "$tool" >&2 || true; exit 70; fi
done

session_dir="$(cd -- "$session_dir" && pwd)"
export TMPDIR="$session_dir/tmp"
mkdir -p "$TMPDIR"
mem_available_kb="$(awk '/MemAvailable:/ {print $2}' /proc/meminfo)"
swap_free_kb="$(awk '/SwapFree:/ {print $2}' /proc/meminfo)"
disk_free_kb="$(df -Pk "$session_dir" | awk 'NR==2 {print $4}')"
inode_free="$(df -Pi "$session_dir" | awk 'NR==2 {print $4}')"
(( mem_available_kb >= 8388608 )) || { echo "preflight stop: MemAvailable=${mem_available_kb}KiB (<8GiB)" >&2; exit 70; }
(( swap_free_kb >= 4194304 )) || { echo "preflight stop: SwapFree=${swap_free_kb}KiB (<4GiB)" >&2; exit 70; }
(( disk_free_kb >= 15728640 )) || { echo "preflight stop: free disk=${disk_free_kb}KiB (<15GiB)" >&2; exit 70; }
(( inode_free == 0 || inode_free >= 10000 )) || { echo "preflight stop: inodes=${inode_free} (<10000)" >&2; exit 70; }

top=tiny_graph_pool_absolute_pipelined_pool
part=xczu7ev-ffvc1156-2-e
timeout_seconds=600
vm_limit_kib=6291456
if [[ "$mode" == synth ]]; then
    tcl_file="$exp_dir/synth_integrated_pool_checkpoint.tcl"
    tcl_args=("$run_dir")
else
    tcl_file="$exp_dir/report_integrated_pool_checkpoint.tcl"
    tcl_args=("$run_dir")
fi
{
    printf 'mode=%s\nrun_id=%s\nrun_dir=%s\nsession_dir=%s\nTMPDIR=%s\n' "$mode" "$run_id" "$run_dir" "$session_dir" "$TMPDIR"
    printf 'vivado_version=%s\npart=%s\ntop=%s\nclock_period_ns=10.000\nthreads=1\nflatten_hierarchy=rebuilt\n' "$vivado_version" "$part" "$top"
    printf 'virtual_address_limit_kib=%s\ntimeout_seconds=%s\n' "$vm_limit_kib" "$timeout_seconds"
    printf 'mem_available_before_kib=%s\nswap_free_before_kib=%s\ndisk_free_before_kib=%s\ninodes_free=%s\n' "$mem_available_kb" "$swap_free_kb" "$disk_free_kb" "$inode_free"
    printf '\n--- memory ---\n'; free -h
    printf '\n--- swap ---\n'; swapon --show
    printf '\n--- filesystems ---\n'; df -h "$repo_root" "$TMPDIR"; df -i "$repo_root" "$TMPDIR"
    printf '\n--- process limits ---\n'; ulimit -a
    printf '\n--- active Vivado/XSim processes ---\n'; pgrep -ax -f '(^|/)(vivado|xsim|xelab|xvlog)( |$)' || true
    printf '\n--- XDC ---\n'; cat "$repo_root/HW/synthesis/tiny_absolute_ooc/clock_10ns.xdc"
    printf '\n--- source, weights, and baseline hashes ---\n'
    sha256sum \
        "$repo_root/HW/src/mnist_pkg.sv" \
        "$repo_root/HW/src/edges_gen_tiny.sv" \
        "$repo_root/HW/src/feature_gen_tiny_absolute.sv" \
        "$repo_root/HW/src/generate_graph_tiny_absolute.sv" \
        "$repo_root/HW/src/vector_multiplication_tiny.sv" \
        "$repo_root/HW/src/convolution_tiny_conv1.sv" \
        "$repo_root/HW/src/tiny_graph_conv1_absolute.sv" \
        "$repo_root/HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/tiny_context_memory_bram_param.sv" \
        "$repo_root/HW/synthesis/tiny_absolute_ooc/experiments/int8_timing_optimization/convolution_tiny_int8_bram_pipelined.sv" \
        "$repo_root/HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/tiny_bounded_divider_pipelined.sv" \
        "$repo_root/HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/tiny_mean_pool_pipelined.sv" \
        "$exp_dir/tiny_graph_pool_absolute_pipelined_pool.sv" \
        "$repo_root/HW/mem_tiny/conv_1_weights.mem" "$repo_root/HW/mem_tiny/conv_2_weights.mem" \
        "$repo_root/HW/mem_tiny/conv_3_weights.mem" "$repo_root/HW/mem_tiny/conv_4_weights.mem" \
        "$repo_root/HW/synthesis/tiny_absolute_ooc/clock_10ns.xdc"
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
python3 "$repo_root/HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization/monitor_vivado_memory.py" \
    "$job_pid" "$session_dir/memory_telemetry.tsv" > "$session_dir/telemetry_summary.txt" 2>&1 &
monitor_pid=$!
wait "$job_pid"; status=$?
wait "$monitor_pid"; monitor_status=$?
set -e
printf 'runner_exit_status=%s\nmonitor_exit_status=%s\nvmstat_before=%s\nvmstat_after=%s\nsession_finished=%s\n' \
    "$status" "$monitor_status" "$before_swap" "$(awk '/pswpin|pswpout/ {printf "%s=%s ", $1, $2} END {print ""}' /proc/vmstat)" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$session_dir/run_status.txt"
cat "$session_dir/run_status.txt"
cat "$session_dir/telemetry_summary.txt"
tail -n 8 "$session_dir/vivado.log"
exit "$status"
