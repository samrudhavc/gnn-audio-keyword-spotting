"""Compare transaction-indexed captures, without using either RTL as a reference generator."""
import csv
import hashlib
import json
import re
import sys
from pathlib import Path

here = Path(__file__).resolve().parent
root = here.parents[4]
verification = root / 'HW/verification'
prior = here.parent / 'tiny_absolute_pipelined_pool_integrated/results/full_regression'
feature = here.parent / 'absolute_feature_timing_optimization/phase3c3/results/feature_captures'
names = ['directed', 'random', 'sample_0', 'sample_1', 'sample_2']
counts = [(32,5),(4671,20),(11273,1),(9386,1),(10424,1)]
classifier = json.loads((verification/'tiny_absolute_pool/classifier_reference.json').read_text())


def sha(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()


def run_dir(mode, name):
    runs = [p for p in (here/'runs').glob(f'{mode}_{name}_*') if (p/'end.txt').exists()]
    run = max(runs, key=lambda p: (p/'end.txt').stat().st_mtime_ns)
    assert f'C5_PASS {mode} errors=0' in (run/'kernel.log').read_text()
    return run


def words(file):
    return [int(s,16) for s in file.read_text().splitlines()]


def stats(seq):
    return dict(min=min(seq), max=max(seq), mean=round(sum(seq)/len(seq),6), count=len(seq), total=sum(seq))


def compare(mode, name):
    run = run_dir(mode,name)
    base = verification/'tiny_absolute_graph'/name
    events, edges, features = [words(base/(item+'.mem')) for item in ('events','edges','features')]
    n = len(events)
    final = [i for i,x in enumerate(events) if x&2]
    assert (n,len(final)) == counts[names.index(name)] and final[-1]==n-1
    assert all(x&1 for x in events) and len(edges)==len(features)==n
    assert features == words(feature/(name+'_optimized.mem'))
    degrees = [sum((x>>(17*j))&1 for j in range(21)) for x in edges]
    full = mode=='full'
    stages = [features]
    if full:
        stages += [words(base/'integer.mem')]
        stages += [words(verification/'tiny_absolute_layers'/name/f'conv{k}.mem') for k in range(2,5)]
    assert all(len(stage)==n for stage in stages)
    result = dict(dataset=name,run=run.name,events=n,samples=len(final),connected=sum(degrees),
                  isolated=degrees.count(0),maximum=degrees.count(21),lanes=[])
    times = [[],[]]
    captures = [run/((f'events{k}' if full else f'g{k}')+'.txt') for k in range(2)]
    result['capture_sha256'] = [sha(file) for file in captures]
    fields = 3*len(stages)
    with captures[0].open() as a, captures[1].open() as b:
        for i,(left,right) in enumerate(zip(a,b,strict=True)):
            ref = [x for stage in stages for x in (events[i],edges[i],stage[i])]
            pair = []
            for k,line in enumerate((left,right)):
                values = line.split()
                data = [int(x,16) for x in values[:fields]]
                t = [int(x) for x in values[fields:]]
                assert data==ref, (name,i,k)
                pair.append(data)
                assert len(t)==(8 if full else 3)
                if full:
                    assert bool(t[-1])==bool(events[i]&2)
                assert all(x<y for x,y in zip(t,t[1:]) if y)
                times[k].append(t)
            assert pair[0]==pair[1]
    for k,t in enumerate(times):
        assert len(t)==n
        assert all(y[0]==max(x)+1 for x,y in zip(t,t[1:]))
        metrics = dict(interval=stats([y[0]-x[0] for x,y in zip(t,t[1:])]),
                       graph=stats([x[2]-x[0] for x in t]),
                       feature=stats([x[2]-x[1] for x in t]),cycles=max(t[-1]))
        if full:
            for j in range(1,5):
                metrics[f'conv{j}']=stats([x[j+2]-x[j+1] for x in t])
            metrics['event']=stats([x[6]-x[0] for x in t])
            metrics['pool']=stats([t[i][7]-t[i][6] for i in final])
            metrics['final_to_transfer']=stats([t[i][7]-t[i][0] for i in final])
            metrics['sample_cycles']=[t[i][7]-t[j+1][0]+1 for j,i in zip([-1]+final,final)]
            metrics['events_per_cycle']=n/metrics['cycles']
        result['lanes'].append(metrics)
    if full:
        ref_file = verification/'tiny_absolute_pool'/name/'pooled.mem'
        old, = [f for f in prior.glob(f'{name}*/{name}_pipelined_pool.mem') if f.stat().st_size]
        files = [run/'pool0.mem',run/'pool1.mem',ref_file,old]
        result['pool_sha256'] = [sha(f) for f in files]
        assert len(set(result['pool_sha256']))==1
        values = words(files[1])
        assert len(values)==len(final) and all(words(f)==values for f in files)
        if name.startswith('sample'):
            for source in ['integer_conv','pytorch_conv']:
                assert list(values[0].to_bytes(64,'little'))==classifier[name][source]['pooled']
    result['per_path'] = dict(event_words=n*len(stages),edge_slots=21*n*len(stages),feature_scalars=2*n)
    if full:
        result['per_path']['bytes']=[n*ch for ch in (8,16,32,64)]+[64*len(final)]
    return result


if __name__=='__main__':
    for name in sys.argv[2:] or names:
        row = compare(sys.argv[1],name)
        print(row['run'],row['events'],row['connected'],row['isolated'],row['maximum'],[x['cycles'] for x in row['lanes']])
