#!/usr/bin/env bash
set -eo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(git -C "$here" rev-parse --show-toplevel)
cd "$root"
exec 9<"$here"
flock -n 9
source /opt/Xilinx/2025.2/Vivado/settings64.sh
set -u
export C5_MODE=$1
shift
case "$C5_MODE" in graph|full|stress) ;; *) exit 2;; esac
mkdir -p "$here/runs"
for dataset in "$@"; do
    case "$dataset" in directed|random|sample_[012]) ;; *) exit 2;; esac
    for tool in vivado xsim xelab xvlog; do
        if pgrep -ax "$tool"; then exit 75; fi
    done
    export C5_RUN=$(mktemp -d "$here/runs/${C5_MODE}_${dataset}_XXXXXXXX")
    echo "$C5_RUN"
    mkdir "$C5_RUN/tmp"
    export TMPDIR="$C5_RUN/tmp"
    export C5_OUT="$C5_RUN"
    export C5_BASE="$root/HW/verification/tiny_absolute_graph/$dataset"
    export C5_REFS="$root/HW/verification/tiny_absolute_layers/$dataset"
    export C5_POOL="$root/HW/verification/tiny_absolute_pool/$dataset"
    export C5_N=$(wc -l <"$C5_BASE/events.mem")
    export C5_S=$(wc -l <"$C5_POOL/pooled.mem")
    mem=$(awk '/MemAvailable:/{print $2}' /proc/meminfo)
    disk=$(df -Pk .|awk 'END{print $4}')
    nodes=$(df -Pi .|awk 'END{print $4}')
    (date -Is; free -k; df -Pk .; df -Pi .; vivado -version; env|grep '^C5_') >"$C5_RUN/preflight.txt"
    grep -iq '^vivado v2025[.]2 ' "$C5_RUN/preflight.txt"
    (( mem >= 8388608 && disk >= 15728640 && (nodes == 0 || nodes >= 10000) ))
    cd "$C5_RUN"
    timeout -k 15s 600s vivado -mode gui -source "$here/gui.tcl" > console.log 2>&1 || { tail -20 console.log; exit 1; }
    grep 'C5_PASS .*errors=0' kernel.log
    if grep -Ei 'fatal:|error:' kernel.log; then exit 1; fi
    date -Is > end.txt
    if [[ $C5_MODE != stress ]]; then python3 "$here/verify.py" "$C5_MODE" "$dataset"; fi
    cd "$root"
done
