#!/usr/bin/env bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
p=HW/synthesis/tiny_absolute_ooc/experiments/absolute_feature_timing_optimization/phase3c4
main=../gcnn-audio-fpga-main
backup=$HOME/MAINPROJECT/FPGA_BASELINE_BACKUPS
test "$(git rev-parse HEAD)" = 4f58cae96a13b58c3706720210f105caf39edf39
test "$(git branch --show-current)" = fedora_tiny_timing_dev
git diff --exit-code
git diff --cached --exit-code
git diff --exit-code tiny-absolute-rtl-verified-v1 -- HW/src/{feature_gen_tiny_absolute,mnist_pkg}.sv
git show-ref --tags | grep tiny-absolute | cmp - "$p/tags.txt"
test "$(git -C "$main" rev-parse HEAD)" = 1a6ed2b39145cb7a26ec6261d585148b23fc0cb4
test "$(git -C "$main" branch --show-current)" = fedora_hw_dev
git -C "$main" status --porcelain | cmp - "$p/main.status"
git ls-files --others --exclude-standard | grep -v "^$p/" | cmp - "$p/initial_paths.txt"
for f in $(find HW -iname '*sha256*' -type f ! -path "$p/*") "$backup"/tiny_pipelined_v1/manifests/*[sS][hH][aA]256* "$p"/{initial,protected,sources}.sha256 "$p"/runs/*/checkpoint.sha256; do
    sha256sum --quiet -c "$f"
    echo "PASS $f"
done
(cd "$backup/tiny_pipelined_pool_v1" && sha256sum -c BACKUP_SHA256SUMS.txt)
for x in "$p"/../phase3c3/results/feature_captures/*.mem; do
    cmp "$x" "HW/verification/tiny_absolute_graph/$(basename "$x" _optimized.mem)/features.mem"
done
for t in vivado xsim xelab xvlog; do
    if pgrep -ax "$t"; then exit 1; fi
done
echo 'PASS worktrees, tags, index, captures and process checks'
git diff --exit-code tiny-absolute-rtl-verified-v1 HEAD -- SW/data/dataset.py SW/checkpoints HW_GNN_ACCELERATOR/parameters HW/mem_tiny SW/ps_classifier
python3 - <<'PY'
from pathlib import Path
import json
from hashlib import sha256

def check(path, expected):
    assert sha256(path.read_bytes()).hexdigest() == expected, path

base = Path("HW_GNN_ACCELERATOR/parameters")
data = json.loads((base/"parameter_manifest.json").read_text())
check(Path("SW")/data["checkpoint"], data["checkpoint_sha256"])
for group in ("convolution_layers", "fully_connected_layers"):
    for layer in data[group].values():
        for kind in ("weight", "bias"):
            item = layer[kind]
            check(base/layer.get(kind+"_file", item.get("file")), item["sha256"])
pool = Path("HW/synthesis/tiny_absolute_ooc/experiments/mean_pool_timing_optimization")
divider = json.loads((pool/"fixtures/verification_fixture_manifest.json").read_text())["divider"]
check(pool/divider["fixture"], divider["sha256"])
print("PASS parameter and pool JSON manifests")
PY
if [[ -f "$p/PHASE3C4_SHA256SUMS.txt" ]]; then
    sha256sum --quiet -c "$p/PHASE3C4_SHA256SUMS.txt"
fi
