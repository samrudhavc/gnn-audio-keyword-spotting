#!/usr/bin/env bash
set -eo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(git -C "$here" rev-parse --show-toplevel)
cd "$root"
exec 9<"$here"
flock -n 9
sha256sum --quiet -c "$here/sources.sha256"
sha256sum --quiet -c "$here/HOST_SHA256SUMS.txt"
sha256sum --quiet -c "$here/../inputs.sha256"
source /opt/Xilinx/2025.2/Vivado/settings64.sh
set -u
mode=${1:-synth}
case "$mode" in
    synth) dcp='' ;;
    report|scope) dcp=$(realpath -e "$2"); sha256sum --quiet -c "$(dirname "$dcp")/checkpoint.sha256" ;;
    *) exit 2 ;;
esac
for tool in vivado xsim xelab xvlog; do
    if pgrep -ax "$tool"; then exit 75; fi
done
mkdir -p "$here/runs"
run="$here/runs/${mode}_$(date +%Y%m%d_%H%M%S)"
mkdir "$run"
echo "$run"
cd "$run"
mkdir tmp
export TMPDIR="$run/tmp" TMP="$run/tmp" TEMP="$run/tmp"
mem=$(awk '/MemAvailable:/{print $2}' /proc/meminfo)
swap=$(awk '/SwapFree:/{print $2}' /proc/meminfo)
disk=$(df -Pk . | awk 'END{print $4}')
nodes=$(df -Pi . | awk 'END{print $4}')
{
    date -Is
    echo "KiB mem=$mem swap=$swap disk=$disk inodes=$nodes"
    echo 'xczu7ev-ffvc1156-2-e rebuilt OOC 10ns threads=1 ulimit -v 6291456'
    cat "$here/sources.sha256"
} > preflight.txt
(( mem >= 8388608 && swap >= 4194304 && disk >= 15728640 && (nodes >= 10000 || nodes == 0) ))
ulimit -v 6291456
vivado -version >> preflight.txt
grep -iq '^vivado v2025[.]2 ' preflight.txt
cmd=(/usr/bin/time -v -o usage.txt timeout -k 30s 600s vivado -mode batch -nolog -nojournal -source "$here/${mode}_integrated_feature_checkpoint.tcl" -tclargs "$root" "$dcp")
printf '%q ' "${cmd[@]}" >> preflight.txt
printf '\n' >> preflight.txt
python3 "$here/../../absolute_feature_timing_optimization/phase3c4/monitor.py" "${cmd[@]}" > vivado.log 2>&1 || { rc=$?; tail -20 vivado.log; exit "$rc"; }
if [[ $mode == synth ]]; then
    cd "$root"
    sha256sum "${run#"$root"/}/accelerator_c5.dcp" > "$run/checkpoint.sha256"
fi
tail -6 "$run/vivado.log"
