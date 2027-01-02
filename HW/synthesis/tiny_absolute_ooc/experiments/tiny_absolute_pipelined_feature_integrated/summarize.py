"""Create a new evidence directory. Existing results are never overwritten."""
import csv
import json
import re
import shutil
import sys
from pathlib import Path
from verify import compare, here, names, root, run_dir, sha


def dump_csv(path, rows):
    with path.open('x') as stream:
        out = csv.DictWriter(stream, fieldnames=list(rows[0]), lineterminator='\n')
        out.writeheader()
        out.writerows(rows)


def marker(line):
    return {k:int(v) for k,v in re.findall(r'(\w+)=(\d+)',line)}


def copy_log(run, target):
    lines = (run/'kernel.log').read_text().splitlines()
    lines = [s for s in lines if s.startswith(('TARGET ','HOLD ','RECOVERY ','GRAPH ','FULL ','STRESS ','C5_PASS '))]
    assert lines[-1].endswith('errors=0')
    (target/(run.name+'.log')).write_text('\n'.join(lines)+'\n')
    return lines


def verify_delta(run, full):
    prefix = 'events' if full else 'g'
    with (run/f'{prefix}0.txt').open() as a,(run/f'{prefix}1.txt').open() as b:
        for i,(x,y) in enumerate(zip(a,b,strict=True)):
            fields = 15 if full else 3
            left,right = [[int(k) for k in s.split()[fields:]] for s in (x,y)]
            assert all(v-u==(5*(i+(j>=2)) if u else 0) for j,(u,v) in enumerate(zip(left,right,strict=True)))


def build(out):
    out.mkdir()
    data = dict(phase='3C.5',comparison_paths=['protected/reference','optimized/reference','optimized/protected'],
                pool_hash_order=['protected','optimized','integer','phase3b_capture'],errors=0)
    timings, samples, checks = [], [], []
    for mode in ('graph','full'):
        data[mode]=[]
        full = mode=='full'
        for name in names:
            row=compare(mode,name)
            run=here/'runs'/row['run']
            verify_delta(run,full)
            markers=copy_log(run,out)
            for k,lane in enumerate(row['lanes']):
                record=marker(markers[k])
                assert (record['opt'],record['n'],record['s'],record['cycles'])==(k,row['events'],row['samples'],lane['cycles'])
                if full:
                    lane['stalled_valid_cycles']=record['stalls']
                    lane['accepted']=lane['completed']=row['events']
                    lane['aborted']=0
                    lane['final_to_valid']=lane['final_to_transfer'].copy()
                    for j,cycles in enumerate(lane['sample_cycles']):
                        samples.append(dict(dataset=name,sample=j,optimized=k,cycles_inclusive=cycles))
                    assert sum(lane['sample_cycles'])==lane['cycles']
                    shutil.copyfile(run/f'pool{k}.mem',out/f'{name}_pool{k}.mem')
                else:
                    assert record['connected']==row['connected'] and record['aborted']==1
                    lane.update(accepted=row['events']+1,completed=row['events'],aborted=1)
                for metric,stat in lane.items():
                    if isinstance(stat,dict):
                        timings.append(dict(mode=mode,dataset=name,optimized=k,metric=metric,**stat))
            for path in data['comparison_paths']:
                count=row['per_path']
                checks.append(dict(mode=mode,dataset=name,path=path,events=row['events'],samples=row['samples'],
                                   connected=row['connected'],metadata=count['event_words'],edge_slots=count['edge_slots'],
                                   feature_scalars=count['feature_scalars'],
                                   **dict(zip(('conv1','conv2','conv3','conv4','pool'),count.get('bytes',[0]*5))),
                                   mismatches=0))
            data[mode].append(row)
    raw=[]
    for mode in ('graph','full'):
        for row in data[mode]:
            run=here/'runs'/row['run']
            raw.extend(sorted(run.glob('g[01].txt' if mode=='graph' else 'events[01].txt')))
            raw.extend(sorted(run.glob('pool[01].mem')))
            raw.append(run/'kernel.log')
    totals={}
    for mode in ('graph','full'):
        rows=data[mode]
        totals[mode]={key:sum(r[key] for r in rows) for key in ('events','samples','connected','isolated','maximum')}
        totals[mode]['monitored_cycles']=[sum(r['lanes'][k]['cycles'] for r in rows) for k in range(2)]
    data['totals']=totals
    stress=run_dir('stress','directed')
    logs=copy_log(stress,out)
    raw.append(stress/'kernel.log')
    (out/'raw_captures.sha256').write_text(''.join(f'{sha(f)}  {f.relative_to(root)}\n' for f in raw))
    data['stress']={'run':stress.name}
    for prefix in ('TARGET','HOLD','RECOVERY','STRESS'):
        data['stress'][prefix]=[marker(line) for line in logs if line.startswith(prefix+' ')]
    for k in range(2):
        for group in ('TARGET','RECOVERY'):
            assert [x['id'] for x in data['stress'][group] if x['opt']==k]==list(range(13))
        assert [x['transfer']-x['valid'] for x in data['stress']['HOLD'] if x['opt']==k]==list(range(11,16))
    dump_csv(out/'timing.csv',timings)
    dump_csv(out/'samples.csv',samples)
    dump_csv(out/'comparisons.csv',checks)
    (out/'results.json').write_text(json.dumps(data,indent=2)+'\n')
    print(totals)


if __name__=='__main__':
    build(Path(sys.argv[1]) if len(sys.argv)>1 else here/'evidence')
