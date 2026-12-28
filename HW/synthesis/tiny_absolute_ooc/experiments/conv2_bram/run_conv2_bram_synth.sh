#!/usr/bin/env bash
set -euo pipefail

exp_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$exp_dir/../../../../.." && pwd)"
run_id="${1:-run_$(date +%Y%m%d_%H%M%S)}"
case "$run_id" in
    *[!A-Za-z0-9_.-]*|'') echo "Invalid run id: $run_id" >&2; exit 2 ;;
esac
out_dir="$exp_dir/results/synthesis/$run_id"
vivado_settings="${VIVADO_SETTINGS:-/opt/Xilinx/2025.2/Vivado/settings64.sh}"

for tool in vivado xsim xelab xvlog; do
    if pgrep -x "$tool" >/dev/null 2>&1; then
        echo "Refusing to start: active $tool process exists" >&2
        pgrep -ax "$tool" >&2 || true
        exit 2
    fi
done
if [[ -e "$out_dir" ]]; then
    echo "Refusing to overwrite existing synthesis output: $out_dir" >&2
    exit 2
fi
if ! command -v vivado >/dev/null 2>&1; then
    if [[ ! -r "$vivado_settings" ]]; then
        echo "Vivado settings not found: $vivado_settings" >&2
        exit 127
    fi
    # shellcheck disable=SC1090
    source "$vivado_settings"
fi

mkdir -p "$out_dir"
out_dir="$(cd -- "$out_dir" && pwd)"
export TMPDIR="$out_dir/tmp"
mkdir -p "$TMPDIR"
cd "$out_dir"
printf 'run_id=%s\noutput=%s\nTMPDIR=%s\nvirtual_memory_limit_kib=6291456\ntimeout_seconds=300\nthreads=1\npart=xczu7ev-ffvc1156-2-e\ntop=convolution_tiny_int8_bram\n' \
    "$run_id" "$out_dir" "$TMPDIR" > run_environment.txt
df -h "$TMPDIR" . >> run_environment.txt
df -i "$TMPDIR" >> run_environment.txt

# Preserve the original 6 GiB virtual-address ceiling and 300-second timeout.
ulimit -v 6291456
set -o pipefail
/usr/bin/time -v -o "$out_dir/resource_usage.txt" \
    timeout --signal=TERM --kill-after=30s 300s \
    vivado -mode batch -nojournal -nolog \
        -source "$exp_dir/synth_conv2_bram.tcl" -tclargs "$out_dir" \
    2>&1 | tee "$out_dir/vivado.log"
