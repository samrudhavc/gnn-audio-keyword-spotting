#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$script_dir/../../.." && pwd)"
top="${1:-edges_gen_tiny}"
stamp="$(date +%Y%m%d_%H%M%S)"
out_dir="${2:-/tmp/tiny_absolute_ooc_runs/${top}_${stamp}}"
xdc_path="${3:-}"
profile="${4:-}"
vivado_settings="${VIVADO_SETTINGS:-/opt/Xilinx/2025.2/Vivado/settings64.sh}"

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
if [[ -n "$xdc_path" && "$xdc_path" != /* ]]; then
    xdc_path="$repo_root/$xdc_path"
fi
export TMPDIR="$out_dir/tmp"
mkdir -p "$TMPDIR"
cd "$out_dir"

# Bound one Vivado process while retaining headroom for the OS and desktop.
ulimit -v 6291456
set -o pipefail
/usr/bin/time -v -o "$out_dir/resource_usage.txt" \
    timeout --signal=TERM --kill-after=30s 300s \
    vivado -mode batch -nojournal -nolog \
        -source "$script_dir/synth_ooc.tcl" -tclargs "$top" "$out_dir" "$xdc_path" "$profile" \
    2>&1 | tee "$out_dir/vivado.log"
