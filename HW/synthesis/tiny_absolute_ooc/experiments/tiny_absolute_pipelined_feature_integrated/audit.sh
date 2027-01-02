#!/usr/bin/env bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
exp=HW/synthesis/tiny_absolute_ooc/experiments
n=$exp/tiny_absolute_pipelined_feature_integrated
p4=$exp/absolute_feature_timing_optimization/phase3c4
# Preserve the prior audit. Filter only the new directory from the old inventory query.
sed "s|^git ls-files --others --exclude-standard |git ls-files --others --exclude-standard -- . ':(exclude)$n/**' |" "$p4/audit.sh" | bash
git ls-files -o --exclude-standard -- . ":(exclude)$n/**" | cmp - "$n/initial_paths.txt"
sha256sum --quiet -c "$n/initial.sha256"
test "$(wc -l <"$p4/PHASE3C4_SHA256SUMS.txt")" = 123
test "$(stat -c %s "$p4"/runs/*/feature.dcp)" = 461752
check_hash() {
    printf '%s  %s\n' "$1" "$2" | sha256sum -c -
}
check_hash 71287c10ba72248fbd90ae0f65523577ca742fb38ba5eaa8d4353c6f51532893 "$p4"/runs/*/feature.dcp
check_hash 839ae8e7cafe2f54f09d3adce9f30737f1a9bfafbaf9e00382511891244402f6 "$exp"/tiny_absolute_pipelined_pool_integrated/results/synthesis/run_20270101_01/*.dcp
check_hash 81316862e01dcc324eec49f1ee81e059915bc244304b1c2fa2d1d45025c66cd5 "$exp"/mean_pool_timing_optimization/results/synthesis/run_20270101_phase3b4_pool_retry1/*.dcp
check_hash 7258b25cd565c65e529d5346bf2209347a44218b1c75a8691c21ac74b2d9d8ad SW/data/dataset.py
test ! -e SW/edge_generator.cpython-311-x86_64-linux-gnu.so
test ! -e SW/verification/edge_generator_randomized/random_edge_precision_diagnostic.log
(cd SW && grep -vE '(edge_generator.cpython|random_edge_precision_diagnostic.log|data/dataset.py)' verification/edge_generator_randomized/SHA256SUMS.txt | sha256sum -c -)
echo 'Historical exception confirmed. Two absent files and stale dataset.py hash.'
sed 's/generate_graph_tiny_absolute/graph_c5/;s/feature_gen_tiny_absolute /feature_gen_tiny_absolute_pipelined /' HW/src/generate_graph_tiny_absolute.sv | cmp - "$n/graph_c5.sv"
sed 's/tiny_graph_conv1_absolute/frontend_c5/;s/generate_graph_tiny_absolute /graph_c5 /' HW/src/tiny_graph_conv1_absolute.sv | cmp - "$n/frontend_c5.sv"
sed 's/tiny_graph_pool_absolute_pipelined_pool/accelerator_c5/;s/tiny_graph_conv1_absolute /frontend_c5 /;s/golden absolute/pipelined absolute/' "$exp/tiny_absolute_pipelined_pool_integrated/tiny_graph_pool_absolute_pipelined_pool.sv" | cmp - "$n/accelerator_c5.sv"
for f in "$n"/*.sh; do bash -n "$f"; done
tclsh <<'TCL'
foreach f [glob HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_feature_integrated/*.tcl] {
    set h [open $f]
    if {![info complete [read $h]]} {exit 1}
    close $h
}
TCL
python3 -B "$n/check_results.py"
git diff --check
git diff --cached --check
if [[ -f $n/PHASE3C5_SHA256SUMS.txt ]]; then
    sha256sum --quiet -c "$n/PHASE3C5_SHA256SUMS.txt"
fi
echo 'PASS wrappers, integrity, captures, formats and sources'
