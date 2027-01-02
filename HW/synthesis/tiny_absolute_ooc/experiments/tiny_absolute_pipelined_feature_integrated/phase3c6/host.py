"""Build the protected host and compare the captured C5 streams to the saved references."""
import hashlib
import json
import math
import re
import subprocess
import tempfile
from pathlib import Path

here = Path(__file__).resolve().parent
root = here.parents[5]
c5 = here.parent
b = c5.parent/'tiny_absolute_pipelined_pool_integrated/results'
ref = root/'HW/verification/tiny_absolute_pool'
inputs = set()


def read(path):
    inputs.add(path)
    return path.read_text()


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check(condition, context):
    if not condition:
        raise ValueError(context)


def main():
    compiler = 'gcc -std=c11 -O2 -ffp-contract=off -Wall -Wextra -Werror SW/ps_classifier/tiny_classifier.c SW/ps_classifier/tiny_classifier_host.c -lm'.split()
    runs = here/'runs'
    runs.mkdir(exist_ok=True)
    build = Path(tempfile.mkdtemp(prefix='host_',dir=runs))
    binary = build/'classifier'
    subprocess.run(compiler+['-o',str(binary)],cwd=root,check=True)
    inputs.update((root/'SW/ps_classifier').glob('tiny_classifier*.[ch]'))
    refs = json.loads(read(ref/'classifier_reference.json'))
    previous = json.loads(read(b/'host_classifier/phase3b5_host_classifier.json'))
    records = json.loads(read(c5/'evidence/results.json'))['full']
    out = dict(compiler=compiler+['-o',str(binary.relative_to(root))],
               version=subprocess.check_output(['gcc','--version'],text=True).splitlines()[0],
               tolerance=1e-4,samples={},checks=0,errors=0)
    for i in range(3):
        name = f'sample_{i}'
        record, = [r for r in records if r['dataset']==name]
        raw = c5/'runs'/record['run']/'pool1.mem'
        capture = c5/'evidence'/f'{name}_pool1.mem'
        text = read(raw)
        check(re.fullmatch('[0-9a-fA-F]{128}\\n',text) and text==read(capture), name)
        old, = [f for f in (b/'full_regression').glob(f'{name}*/{name}_pipelined_pool.mem') if f.stat().st_size]
        values = list(int(text,16).to_bytes(64,'little'))
        reference = refs[name]
        for path in [old, ref/name/'pooled.mem']:
            check(read(path)==text, path)
        for key in ['integer_conv','pytorch_conv']:
            check(values==reference[key]['pooled'],key)
        out['checks']+=4*64
        host=json.loads(subprocess.check_output([binary],input=' '.join(map(str,values))+'\n',text=True))
        deltas={}
        for key in ['integer_conv','pytorch_conv']:
            target=reference[key]
            deltas[key]={}
            for stage,n in [('dequantized',64),('fc1',64),('relu',64),('logits',20)]:
                errors=[abs(a-b) for a,b in zip(host[stage],target[stage],strict=True)]
                check(len(errors)==n and all(math.isfinite(e) and e<out['tolerance'] for e in errors),(key,stage))
                deltas[key][stage]=max(errors)
                out['checks']+=n
            check(host['prediction']==target['prediction'],key)
            out['checks']+=1
        check(host['prediction']==previous['samples'][name]['prediction'],name)
        check(host['prediction']==max(range(20),key=host['logits'].__getitem__),name)
        out['checks']+=2
        out['samples'][name]=dict(label=reference['label'],actual=host,deltas=deltas,sha256=digest(raw))
        print(name,reference['label'],host['prediction'],digest(raw))
    out['maxima']={stage:max(d[stage] for v in out['samples'].values() for d in v['deltas'].values())
                   for stage in ('dequantized','fc1','relu','logits')}
    out['inputs']={str(f.relative_to(root)):digest(f) for f in sorted(inputs)}
    print(out['version'],out['checks'],out['maxima'])
    (build/'host.json').write_text(json.dumps(out,indent=2)+'\n')
    print(build.relative_to(root))


if __name__=='__main__':
    main()
