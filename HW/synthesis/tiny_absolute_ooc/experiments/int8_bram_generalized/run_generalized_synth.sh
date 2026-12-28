#!/usr/bin/env bash
set -euo pipefail

exp_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$exp_dir/../../../../.." && pwd)"
profile="${1:-}"
case "$profile" in conv2|conv3|conv4) ;; *) echo "usage: $0 <conv2|conv3|conv4> [unique_run_id]" >&2; exit 2 ;; esac
run_id="${2:-run_$(date +%Y%m%d_%H%M%S)}"
case "$run_id" in *[!A-Za-z0-9_.-]*|'') echo "Invalid run id: $run_id" >&2; exit 2 ;; esac
result_root="$exp_dir/results/synthesis/$profile"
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
    printf 'run_id=%s\nprofile=%s\noutput=%s\nTMPDIR=%s\nvirtual_memory_limit_kib=6291456\ntimeout_seconds=300\nthreads=1\npart=xczu7ev-ffvc1156-2-e\ntop=convolution_tiny_int8_bram_generalized\n' \
        "$run_id" "$profile" "$out_dir" "$TMPDIR"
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
    printf '\n--- hashes ---\n'
    sha256sum "$exp_dir/convolution_tiny_int8_bram_generalized.sv" \
        "$exp_dir/tiny_context_memory_bram_param.sv" \
        "$repo_root/HW/src/mnist_pkg.sv" \
        "$repo_root/HW/src/tiny_graph_conv${profile#conv}_absolute.sv" \
        "$repo_root/HW/mem_tiny/conv_${profile#conv}_weights.mem"
} > "$out_dir/run_environment.txt" 2>&1

cd "$out_dir"
ulimit -v 6291456
set -o pipefail
/usr/bin/time -v -o "$out_dir/resource_usage.txt" \
    timeout --signal=TERM --kill-after=30s 300s \
    vivado -mode batch -nojournal -nolog \
        -source "$exp_dir/synth_generalized_int8.tcl" \
        -tclargs "$profile" "$out_dir" 2>&1 | tee "$out_dir/vivado.log"
