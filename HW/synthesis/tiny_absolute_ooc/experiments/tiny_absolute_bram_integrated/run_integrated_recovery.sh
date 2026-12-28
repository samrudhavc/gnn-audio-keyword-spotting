#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$script_dir/../../../../.." && pwd)"
results_root="$script_dir/results/synthesis"
mode="${1:-}"
stamp="$(date +%Y%m%d_%H%M%S)"
vivado_settings="${VIVADO_SETTINGS:-/opt/Xilinx/2025.2/Vivado/settings64.sh}"
if [[ "$mode" != synth && "$mode" != report && "$mode" != conv1 ]]; then
    echo "usage: $0 synth [new-run-directory] | report <synthesis-run-directory> | conv1 <synthesis-run-directory>" >&2
    exit 2
fi

if [[ "$mode" == synth ]]; then
    run_dir="${2:-$results_root/recovery_$stamp}"
    [[ "$run_dir" == /* ]] || run_dir="$repo_root/$run_dir"
    if [[ -e "$run_dir" ]]; then echo "refusing to overwrite existing run: $run_dir" >&2; exit 73; fi
    mkdir -p "$run_dir"
else
    [[ -n "${2:-}" ]] || { echo "report mode needs a synthesis run directory" >&2; exit 2; }
    run_dir="${2:-}"
    [[ "$run_dir" == /* ]] || run_dir="$repo_root/$run_dir"
    [[ -d "$run_dir" && -f "$run_dir/tiny_graph_pool_absolute_bram_synth.dcp" ]] || {
        echo "report mode requires a saved integrated DCP in: $run_dir" >&2; exit 66;
    }
fi
run_dir="$(cd -- "$run_dir" && pwd)"
mkdir -p "$results_root"
exec 9>"$results_root/.integrated_recovery.lock"
if ! flock -n 9; then echo "another Vivado recovery session holds the lock" >&2; exit 75; fi

for tool in timeout /usr/bin/time sha256sum; do
    command -v "$tool" >/dev/null || { echo "required tool not found: $tool" >&2; exit 127; }
done
if ! command -v vivado >/dev/null 2>&1; then
    [[ -r "$vivado_settings" ]] || { echo "Vivado settings not found: $vivado_settings" >&2; exit 127; }
    # shellcheck disable=SC1090
    source "$vivado_settings"
fi

mem_available_kb="$(awk '/MemAvailable:/ {print $2}' /proc/meminfo)"
swap_free_kb="$(awk '/SwapFree:/ {print $2}' /proc/meminfo)"
disk_free_kb="$(df -Pk "$run_dir" | awk 'NR==2 {print $4}')"
inode_free="$(df -Pi "$run_dir" | awk 'NR==2 {print $4}')"
tmp_inode_free="$(df -Pi /tmp | awk 'NR==2 {print $4}')"
if (( mem_available_kb < 8388608 )); then echo "preflight stop: MemAvailable=${mem_available_kb}KiB (<8GiB)" >&2; exit 70; fi
if (( swap_free_kb < 4194304 )); then echo "preflight stop: SwapFree=${swap_free_kb}KiB (<4GiB)" >&2; exit 70; fi
if (( disk_free_kb < 15728640 )); then echo "preflight stop: free disk=${disk_free_kb}KiB (<15GiB)" >&2; exit 70; fi
if (( inode_free > 0 && inode_free < 10000 )); then echo "preflight stop: free repository inodes=${inode_free} (<10000)" >&2; exit 70; fi
if (( tmp_inode_free > 0 && tmp_inode_free < 10000 )); then echo "preflight stop: free /tmp inodes=${tmp_inode_free} (<10000)" >&2; exit 70; fi
for process in vivado xsim xelab xvlog; do
    if pgrep -x "$process" >/dev/null; then echo "preflight stop: active $process process" >&2; exit 70; fi
done

tmp_dir="$run_dir/tmp_$mode"
export TMPDIR="$tmp_dir"
mkdir -p "$TMPDIR"
cd "$run_dir"
{
    printf 'mode=%s\nrun_dir=%s\nrepo_root=%s\n' "$mode" "$run_dir" "$repo_root"
    printf 'top=tiny_graph_pool_absolute_bram\npart=xczu7ev-ffvc1156-2-e\nthreads=1\nclock_ns=10\nvirtual_memory_limit_kib=6291456\ntimeout_seconds=600\n'
    printf 'TMPDIR=%s\ntimestamp_utc=%s\n' "$TMPDIR" "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf 'mem_available_kib=%s\nswap_free_kib=%s\ndisk_free_kib=%s\nrepository_inode_free_reported=%s\ntmp_inode_free=%s\n' "$mem_available_kb" "$swap_free_kb" "$disk_free_kb" "$inode_free" "$tmp_inode_free"
    printf 'vmstat_before='; awk '/pswpin|pswpout/ {printf "%s=%s ", $1, $2} END {print ""}' /proc/vmstat
    printf '\nprocesses:\n'; ps -eo pid,comm,rss,vsz --sort=-rss | head -20
    printf '\nVivado version:\n'; vivado -version
    printf '\nprocess limits:\n'; ulimit -a
} > "${mode}_preflight.txt" 2>&1

if [[ "$mode" == synth ]]; then
    sha256sum \
        "$repo_root/HW/src/mnist_pkg.sv" "$repo_root/HW/src/edges_gen_tiny.sv" \
        "$repo_root/HW/src/feature_gen_tiny_absolute.sv" "$repo_root/HW/src/generate_graph_tiny_absolute.sv" \
        "$repo_root/HW/src/vector_multiplication_tiny.sv" "$repo_root/HW/src/convolution_tiny_conv1.sv" \
        "$repo_root/HW/src/tiny_graph_conv1_absolute.sv" "$repo_root/HW/src/tiny_mean_pool.sv" \
        "$repo_root/HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/tiny_context_memory_bram_param.sv" \
        "$repo_root/HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/convolution_tiny_int8_bram_generalized.sv" \
        "$script_dir/tiny_graph_pool_absolute_bram.sv" \
        "$repo_root/HW/mem_tiny/conv_1_weights.mem" "$repo_root/HW/mem_tiny/conv_2_weights.mem" \
        "$repo_root/HW/mem_tiny/conv_3_weights.mem" "$repo_root/HW/mem_tiny/conv_4_weights.mem" \
        "$repo_root/SW/checkpoints/tiny_aug/float/best_model_tiny_float-epoch=99-train_loss_epoch=0.3478.ckpt" \
        "$repo_root/SW/checkpoints/tiny_aug/calibrated/best_model_tiny_calibrated-epoch=19-train_loss_epoch=0.2807.ckpt" \
        "$repo_root/SW/checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt" \
        "$repo_root/HW/verification/tiny_pool/classifier_params.h" \
        "$script_dir/tb_tiny_graph_pool_absolute_bram.sv" \
        "$script_dir/FULL_REGRESSION_SUMMARY.md" \
        "$script_dir/actual_pooled/sample_0_bram_rtl.mem" "$script_dir/actual_pooled/sample_1_bram_rtl.mem" \
        "$script_dir/actual_pooled/sample_2_bram_rtl.mem" "$script_dir/actual_pooled_host_classifier.json" \
        > recovery_hashes.txt
    tcl_file="$script_dir/synth_integrated_checkpoint.tcl"
elif [[ "$mode" == report ]]; then
    tcl_file="$script_dir/report_integrated_checkpoint.tcl"
else
    tcl_file="$script_dir/report_conv1_core_timing.tcl"
fi

ulimit -v 6291456
set +e
/usr/bin/time -v -o "${mode}_resource_usage.txt" \
    timeout --signal=TERM --kill-after=30s 600s \
    vivado -mode batch -nojournal -nolog -source "$tcl_file" -tclargs "$run_dir" \
    2>&1 | tee "${mode}_vivado.log"
run_status="${PIPESTATUS[0]}"
set -e
printf 'runner_exit_status=%s\n' "$run_status" > "${mode}_run_status.txt"
printf 'vmstat_after=' >> "${mode}_run_status.txt"
awk '/pswpin|pswpout/ {printf "%s=%s ", $1, $2} END {print ""}' /proc/vmstat >> "${mode}_run_status.txt"
exit "$run_status"
