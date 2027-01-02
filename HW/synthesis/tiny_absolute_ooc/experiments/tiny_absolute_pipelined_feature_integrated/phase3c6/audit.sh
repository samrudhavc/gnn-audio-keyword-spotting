#!/usr/bin/env bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
n=HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_feature_integrated
d=$n/phase3c6
bash "$n/audit.sh"
git ls-files -o --exclude-standard -- . ":(exclude)$d/**" | cmp - "$d/initial_paths.txt"
test "$(wc -l <"$n/PHASE3C5_SHA256SUMS.txt")" = 47
test "$(wc -l <"$n/evidence/raw_captures.sha256")" = 41
for f in "$d"/{initial,sources}.sha256 "$d/HOST_SHA256SUMS.txt" "$d"/runs/synth_*/checkpoint.sha256; do
    sha256sum --quiet -c "$f"
done
for f in "$d"/*.sh; do bash -n "$f"; done
cd "$d"
tclsh <<'TCL'
foreach file [glob *.tcl] {
    set fd [open $file]
    if {![info complete [read $fd]]} {exit 1}
    close $fd
}
TCL
python3 -B - <<'PY'
import ast
import csv
import hashlib
import json
from pathlib import Path

for f in Path('.').glob('*.py'):
    ast.parse(f.read_text())
for f in Path('.').rglob('*.csv'):
    with f.open() as file:
        table=list(csv.reader(file,strict=True))
        assert len(table)>1 and len(set(map(len,table)))==1,f
for f in Path('.').rglob('*.json'):
    json.loads(f.read_text())
for f in [*Path('.').glob('*'),*Path('evidence').glob('*')]:
    if f.is_file():
        assert all(s==s.rstrip() for s in f.read_text().splitlines()),f
record=json.loads(Path('evidence/comparison.json').read_text())
dcp=record['checkpoint']
payload=Path(dcp['path']).read_bytes()
assert len(payload)==dcp['bytes'] and hashlib.sha256(payload).hexdigest()==dcp['sha256']
host=json.loads(Path('host.json').read_text())
assert host['checks']==2052 and host['errors']==0
assert all(x<host['tolerance'] for x in host['maxima'].values())
print('PASS artifacts, Python, Bash, Tcl, tables, JSON, whitespace, DCP and classifier')
PY
for t in vivado xsim xsimk xelab xvlog; do if pgrep -ax "$t"; then exit 1; fi; done
echo 'PASS process checks and original untracked inventory'
