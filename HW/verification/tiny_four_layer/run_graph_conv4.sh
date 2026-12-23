#!/usr/bin/env bash
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/../../.." && pwd)"
dataset="${1:-integrated_directed}"
case "$dataset" in
  integrated_directed) event_count=32 ;;
  random) event_count=4671 ;;
  sample_0) event_count=11273 ;;
  sample_1) event_count=9386 ;;
  sample_2) event_count=10424 ;;
  *) printf 'Unknown dataset: %s\n' "$dataset" >&2; exit 2 ;;
esac
work_dir="$repo_root/HW/verification/tiny_four_layer/sim_cli"
vivado_bin="${VIVADO_BIN:-/opt/Xilinx/2025.2/Vivado/bin}"
mkdir -p "$work_dir"
cd "$work_dir"
export TMPDIR="${TMPDIR:-/tmp}"
"$vivado_bin/xvlog" -sv "$repo_root/HW/src/mnist_pkg.sv" "$repo_root/HW/src/edges_gen_tiny.sv" "$repo_root/HW/src/feature_gen_tiny.sv" "$repo_root/HW/src/generate_graph_tiny.sv" "$repo_root/HW/src/vector_multiplication_tiny.sv" "$repo_root/HW/src/convolution_tiny_conv1.sv" "$repo_root/HW/src/tiny_graph_conv1.sv" "$repo_root/HW/src/convolution_tiny_int8.sv" "$repo_root/HW/src/tiny_graph_conv2.sv" "$repo_root/HW/src/tiny_graph_conv3.sv" "$repo_root/HW/src/tiny_graph_conv4.sv" "$repo_root/HW/tb/tb_tiny_graph_conv4.sv"
"$vivado_bin/xelab" -mt off tb_tiny_graph_conv4 -s graph_conv4
log="graph_conv4_${dataset}.log"
"$vivado_bin/xsim" graph_conv4 -runall -testplusarg "BASE=$repo_root/HW/verification/tiny_conv1_work/$dataset" -testplusarg "REFS=$repo_root/HW/verification/tiny_four_layer/$dataset" -testplusarg "N=$event_count" -log "$log"
# XSim can report a fatal and still return status 0; require the success line.
grep -Eq 'GRAPH_CONV4 .*numerical_errors=0 protocol_errors=0' "$log"
