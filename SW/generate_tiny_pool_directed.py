"""Generate deterministic mean-pool stress vectors, including overflow."""
from pathlib import Path

OUT=Path(__file__).resolve().parent.parent/'HW/verification/tiny_pool/directed'
MAX_EVENTS=16384


def even(n,d):
    q,r=divmod(n,d)
    return q+int(2*r>d or (2*r==d and q&1))


def main():
    lengths=[1,2,3,4,MAX_EVENTS,MAX_EVENTS+1,1]
    events=[]; expected=[]
    for sample,n in enumerate(lengths):
        sums=[0]*64
        for i in range(n):
            if sample==0: features=[(c*17)%256 for c in range(64)]
            elif sample==1: features=[(c%4)+i for c in range(64)]
            elif sample==2: features=[0 if i<2 else 255 for c in range(64)]
            elif sample==3: features=[(i*73+c*19)%256 for c in range(64)]
            elif sample==4: features=[255]*64
            elif sample==5: features=[255 if c&1 else 0 for c in range(64)]
            else: features=[0]*64
            sums=[a+b for a,b in zip(sums,features)]
            packed=sum(v<<(8*c) for c,v in enumerate(features)) | (int(i==n-1)<<512)
            events.append(packed)
        if n>MAX_EVENTS: result=1<<512
        else: result=sum(even(v,n)<<(8*c) for c,v in enumerate(sums))
        expected.append(result)
    OUT.mkdir(parents=True,exist_ok=True)
    (OUT/'events.mem').write_text(''.join(f'{v:0129x}\n' for v in events))
    (OUT/'pooled.mem').write_text(''.join(f'{v:0129x}\n' for v in expected))
    print('events',len(events),'samples',len(lengths),'counts',lengths)


if __name__=='__main__': main()
