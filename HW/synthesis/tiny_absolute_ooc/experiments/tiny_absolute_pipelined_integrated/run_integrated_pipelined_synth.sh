#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$script_dir/../../../../.." && pwd)"
results_root="$script_dir/results/synthesis"
mode="${1:-}"
settings="${VIVADO_SETTINGS:-/opt/Xilinx/2025.2/Vivado/settings64.sh}"
if [[ "$mode" != synth && "$mode" != report ]]; then
    echo "usage: $0 synth [unique-run-id] | report <existing-run-directory>" >&2
    exit 2
fi

if [[ "$mode" == synth ]]; then
    run_id="${2:-run_$(date -u +%Y%m%d_%H%M%S)}"
    case "$run_id" in *[!A-Za-z0-9_.-]*|'') echo "invalid run id" >&2; exit 2 ;; esac
    run_dir="$results_root/$run_id"
    [[ ! -e "$run_dir" ]] || { echo "refusing to overwrite $run_dir" >&2; exit 73; }
    mkdir -p "$run_dir"
else
    [[ -n "${2:-}" ]] || { echo "report mode requires an existing run directory" >&2; exit 2; }
    run_dir="$2"
    [[ "$run_dir" == /* ]] || run_dir="$repo_root/$run_dir"
    [[ -f "$run_dir/tiny_graph_pool_absolute_pipelined_synth.dcp" ]] || {
        echo "missing pipelined integrated DCP in $run_dir" >&2; exit 66;
    }
fi
run_dir="$(cd -- "$run_dir" && pwd)"
mkdir -p "$results_root"
exec 9>"$results_root/.$mode.lock"
flock -n 9 || { echo "another synthesis/report session holds the lock" >&2; exit 75; }

for process in vivado xsim xelab xvlog; do
    if pgrep -x "$process" >/dev/null; then
        echo "active $process process; refusing to start" >&2
        pgrep -ax "$process" >&2 || true
        exit 70
    fi
done

command -v timeout >/dev/null
command -v /usr/bin/time >/dev/null
command -v sha256sum >/dev/null
[[ -r "$settings" ]] || { echo "Vivado settings not readable: $settings" >&2; exit 127; }
if ! command -v vivado >/dev/null 2>&1; then source "$settings"; fi

mem_available_kb="$(awk '/MemAvailable:/ {print $2}' /proc/meminfo)"
swap_free_kb="$(awk '/SwapFree:/ {print $2}' /proc/meminfo)"
disk_free_kb="$(df -Pk "$run_dir" | awk 'NR==2 {print $4}')"
repo_inode_free="$(df -Pi "$repo_root" | awk 'NR==2 {print $4}')"
if (( mem_available_kb < 8388608 )); then echo "preflight stop: MemAvailable below 8 GiB" >&2; exit 70; fi
if (( swap_free_kb < 4194304 )); then echo "preflight stop: SwapFree below 4 GiB" >&2; exit 70; fi
if (( disk_free_kb < 15728640 )); then echo "preflight stop: free space below 15 GiB" >&2; exit 70; fi

tmp_dir="$run_dir/tmp_$mode"
export TMPDIR="$tmp_dir"
mkdir -p "$TMPDIR"
{
    printf 'mode=%s\nrun_dir=%s\nrepo_root=%s\n' "$mode" "$run_dir" "$repo_root"
    printf 'top=tiny_graph_pool_absolute_pipelined\npart=xczu7ev-ffvc1156-2-e\nthreads=1\nclock_ns=10\n'
    printf 'virtual_memory_limit_kib=6291456\ntimeout_seconds=600\nTMPDIR=%s\n' "$TMPDIR"
    printf 'timestamp_utc=%s\nmem_available_kib=%s\nswap_free_kib=%s\ndisk_free_kib=%s\nrepo_inode_free=%s\n' \
        "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$mem_available_kb" "$swap_free_kb" "$disk_free_kb" "$repo_inode_free"
    printf '\n--- Vivado ---\n'; vivado -version
    printf '\n--- process limits ---\n'; ulimit -a
    printf '\n--- top processes ---\n'; ps -eo pid,comm,rss,vsz --sort=-rss | head -20
} > "$run_dir/${mode}_preflight.txt" 2>&1

if [[ "$mode" == synth ]]; then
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
        "$repo_root/HW/src/tiny_mean_pool.sv" \
        "$script_dir/tiny_graph_pool_absolute_pipelined.sv" \
        "$repo_root/HW/mem_tiny/conv_1_weights.mem" "$repo_root/HW/mem_tiny/conv_2_weights.mem" \
        "$repo_root/HW/mem_tiny/conv_3_weights.mem" "$repo_root/HW/mem_tiny/conv_4_weights.mem" \
        "$repo_root/HW/synthesis/tiny_absolute_ooc/clock_10ns.xdc" \
        > "$run_dir/synthesis_inputs.sha256"
    tcl_file="$script_dir/synth_integrated_pipelined_checkpoint.tcl"
else
    tcl_file="$script_dir/report_integrated_pipelined_checkpoint.tcl"
fi

cd "$run_dir"
ulimit -v 6291456
set +e
/usr/bin/time -v -o "$run_dir/${mode}_resource_usage.txt" \
    timeout --signal=TERM --kill-after=30s 600s \
    vivado -mode batch -nojournal -nolog -source "$tcl_file" -tclargs "$run_dir" \
    2>&1 | tee "$run_dir/${mode}_vivado.log"
run_status="${PIPESTATUS[0]}"
set -e
printf 'runner_exit_status=%s\n' "$run_status" > "$run_dir/${mode}_run_status.txt"
exit "$run_status"
