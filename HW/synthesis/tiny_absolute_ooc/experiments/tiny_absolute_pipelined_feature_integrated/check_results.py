"""Recheck preserved compact evidence against the live, original XSim outputs."""
import ast
import csv
import json
from summarize import verify_delta, marker
from verify import compare, here, names, run_dir, sha

out = here/'evidence'
data = json.loads((out/'results.json').read_text())
for src in here.glob('*.py'):
    ast.parse(src.read_text())
for source in [*here.iterdir(),*out.iterdir()]:
    if source.is_file():
        assert all(s==s.rstrip() for s in source.read_text().splitlines()),source
for table in out.glob('*.csv'):
    with table.open() as stream:
        rows=list(csv.reader(stream,strict=True))
    assert len(set(map(len,rows)))==1
    assert len(rows)-1=={'timing':140,'samples':56,'comparisons':30}[table.stem]
for mode in ('graph','full'):
    for name,row in zip(names,data[mode],strict=True):
        live=compare(mode,name)
        run=here/'runs'/row['run']
        verify_delta(run,mode=='full')
        for key,value in live.items():
            if key!='lanes':
                assert row[key]==value
        for k,lane in enumerate(live['lanes']):
            assert all(row['lanes'][k][key]==value for key,value in lane.items())
            if mode=='full':
                assert sha(out/f'{name}_pool{k}.mem')==row['pool_sha256'][k]
        print('PASS',run.name)
    total=data['totals'][mode]
    assert (total['events'],total['samples'],total['connected'])==(35786,28,454047)
with (out/'comparisons.csv').open() as stream:
    checks=list(csv.DictReader(stream))
for path in data['comparison_paths']:
    for mode in ('graph','full'):
        rows=[r for r in checks if r['path']==path and r['mode']==mode]
        n=5 if mode=='full' else 1
        assert [sum(int(r[key]) for r in rows) for key in ('events','metadata','edge_slots','feature_scalars','mismatches')]==[35786,35786*n,751506*n,71572,0]
        if mode=='full':
            assert [sum(int(r[key]) for r in rows) for key in ('conv1','conv2','conv3','conv4','pool')]==[286288,572576,1145152,2290304,1792]
run=run_dir('stress','directed')
assert run.name==data['stress']['run']
for key in ('TARGET','RECOVERY','HOLD','STRESS'):
    lines=(run/'kernel.log').read_text().splitlines()
    assert [marker(x) for x in lines if x.startswith(key+' ')]==data['stress'][key]
print('PASS',run.name)
