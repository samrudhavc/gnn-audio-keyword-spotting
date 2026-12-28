#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$script_dir/../../../../.." && pwd)"
out_dir="${1:-/tmp/tiny_context_memory_ooc_$(date +%Y%m%d_%H%M%S)}"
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
export TMPDIR="$out_dir/tmp"
mkdir -p "$TMPDIR"
cd "$out_dir"
ulimit -v 6291456
set -o pipefail
/usr/bin/time -v -o "$out_dir/resource_usage.txt" \
    timeout --signal=TERM --kill-after=30s 300s \
    vivado -mode batch -nojournal -nolog \
        -source "$script_dir/synth_context_memory.tcl" -tclargs "$out_dir" \
    2>&1 | tee "$out_dir/vivado.log"
