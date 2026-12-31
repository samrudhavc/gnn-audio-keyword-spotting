#!/usr/bin/env bash
set -euo pipefail

exp_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$exp_dir/../../../../.." && pwd)"
profile="${1:-}"
case "$profile" in conv2|conv3|conv4) ;; *) echo "usage: $0 <conv2|conv3|conv4> [unique_run_id]" >&2; exit 2 ;; esac
run_id="${2:-run_$(date +%Y%m%d_%H%M%S)}"
case "$run_id" in *[!A-Za-z0-9_.-]*|'') echo "invalid run id" >&2; exit 2 ;; esac
result_root="$exp_dir/results/pipelined_synthesis/$profile"
out_dir="$result_root/$run_id"
settings="${VIVADO_SETTINGS:-/opt/Xilinx/2025.2/Vivado/settings64.sh}"

for tool in vivado xsim xelab xvlog; do
    if pgrep -x "$tool" >/dev/null 2>&1; then
        echo "Refusing to start: active $tool process exists" >&2
        pgrep -ax "$tool" >&2 || true
        exit 2
    fi
done
[[ ! -e "$out_dir" ]] || { echo "refusing to overwrite $out_dir" >&2; exit 2; }
[[ -r "$settings" ]] || { echo "Vivado settings not readable: $settings" >&2; exit 127; }
if ! command -v vivado >/dev/null 2>&1; then source "$settings"; fi

mkdir -p "$out_dir"
out_dir="$(cd -- "$out_dir" && pwd)"
export TMPDIR="$out_dir/tmp"
mkdir -p "$TMPDIR"
{
    printf 'run_id=%s\nprofile=%s\noutput=%s\nTMPDIR=%s\nvirtual_memory_limit_kib=6291456\ntimeout_seconds=300\nthreads=1\npart=xczu7ev-ffvc1156-2-e\ntop=convolution_tiny_int8_bram_pipelined\n' \
        "$run_id" "$profile" "$out_dir" "$TMPDIR"
    printf '\n--- Vivado ---\n'; vivado -version
    printf '\n--- RAM and swap before run ---\n'; free -h; swapon --show
    printf '\n--- filesystems ---\n'; df -h "$TMPDIR" "$repo_root"; df -i "$TMPDIR" "$repo_root"
    printf '\n--- limits ---\n'; ulimit -a
    printf '\n--- active tools ---\n'; pgrep -ax -f '(^|/)(vivado|xsim|xelab|xvlog)( |$)' || true
    printf '\n--- source and parameter hashes ---\n'
    sha256sum \
        "$exp_dir/convolution_tiny_int8_bram_pipelined.sv" \
        "$repo_root/HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/convolution_tiny_int8_bram_generalized.sv" \
        "$repo_root/HW/synthesis/tiny_absolute_ooc/experiments/int8_bram_generalized/tiny_context_memory_bram_param.sv" \
        "$repo_root/HW/src/mnist_pkg.sv" \
        "$repo_root/HW/mem_tiny/conv_${profile#conv}_weights.mem"
} > "$out_dir/run_environment.txt" 2>&1

cd "$out_dir"
ulimit -v 6291456
set -o pipefail
/usr/bin/time -v -o "$out_dir/resource_usage.txt" \
    timeout --signal=TERM --kill-after=30s 300s \
    vivado -mode batch -nojournal -nolog \
        -source "$exp_dir/synth_pipelined_int8.tcl" \
        -tclargs "$profile" "$out_dir" 2>&1 | tee "$out_dir/vivado.log"
