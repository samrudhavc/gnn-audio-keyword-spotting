#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$script_dir/../../.." && pwd)"
run_id="${1:-run_$(date +%Y%m%d_%H%M%S)}"
case "$run_id" in *[!A-Za-z0-9_.-]*|'') echo "invalid run id: $run_id" >&2; exit 2 ;; esac
result_root="$script_dir/results/tiny_mean_pool"
out_dir="$result_root/$run_id"
vivado_settings="${VIVADO_SETTINGS:-/opt/Xilinx/2025.2/Vivado/settings64.sh}"

for tool in vivado xsim xelab xvlog; do
    if pgrep -x "$tool" >/dev/null 2>&1; then
        echo "Refusing to start: active $tool process exists" >&2
        pgrep -ax "$tool" >&2 || true
        exit 2
    fi
done
if [[ -e "$out_dir" ]]; then
    echo "Refusing to overwrite existing result directory: $out_dir" >&2
    exit 2
fi
if [[ ! -r "$vivado_settings" ]]; then
    echo "Vivado settings not readable: $vivado_settings" >&2
    exit 127
fi
if ! command -v vivado >/dev/null 2>&1; then
    # shellcheck disable=SC1090
    source "$vivado_settings"
fi

mkdir -p "$out_dir"
out_dir="$(cd -- "$out_dir" && pwd)"
export TMPDIR="$out_dir/tmp"
mkdir -p "$TMPDIR"
{
    printf 'run_id=%s\noutput=%s\nTMPDIR=%s\nvirtual_memory_limit_kib=6291456\ntimeout_seconds=300\nthreads=1\npart=xczu7ev-ffvc1156-2-e\ntop=tiny_mean_pool\nCHANNELS=64\nMAX_EVENTS=16384\nCOUNT_WIDTH=15\nSUM_WIDTH=22\n' \
        "$run_id" "$out_dir" "$TMPDIR"
    printf '\n--- Vivado ---\n'
    vivado -version | head -3
    printf '\n--- memory ---\n'
    free -h
    printf '\n--- swap ---\n'
    swapon --show
    printf '\n--- disk ---\n'
    df -h "$TMPDIR" "$repo_root"
    printf '\n--- inode ---\n'
    df -i "$TMPDIR" "$repo_root"
    printf '\n--- active tool processes ---\n'
    pgrep -ax -f '(^|/)(vivado|xsim|xelab|xvlog)( |$)' || true
    printf '\n--- source and parameter hashes ---\n'
    sha256sum "$repo_root/HW/src/tiny_mean_pool.sv" \
        "$repo_root/HW/src/tiny_graph_pool_absolute.sv" \
        "$repo_root/SW/checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt" \
        "$repo_root/HW/mem_tiny/conv_1_weights.mem" \
        "$repo_root/HW/mem_tiny/conv_2_weights.mem" \
        "$repo_root/HW/mem_tiny/conv_3_weights.mem" \
        "$repo_root/HW/mem_tiny/conv_4_weights.mem" \
        "$repo_root/HW/verification/tiny_pool/classifier_params.h"
} > "$out_dir/run_environment.txt" 2>&1

cd "$out_dir"
ulimit -v 6291456
set -o pipefail
/usr/bin/time -v -o "$out_dir/resource_usage.txt" \
    timeout --signal=TERM --kill-after=30s 300s \
    vivado -mode batch -nojournal -nolog \
        -source "$script_dir/synth_mean_pool_ooc.tcl" -tclargs "$out_dir" \
        2>&1 | tee "$out_dir/vivado.log"
