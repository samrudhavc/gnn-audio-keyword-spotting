"""Build C++ graph references for directed integration cases."""
from pathlib import Path
import torch
import edge_generator

def main():
    samples = [
      [(1000+i,200+10*i) for i in range(21)] + [(1200,300),(1300,300),(1400,310)],
      [(0,0),(20000,0)], [(0,699),(20001,699)], [(0,300)],
      [(0,100),(20000,200),(20001,100)]]
    events=[]; all_edges=[]; all_features=[]
    for sample in samples:
        t=torch.tensor([x[0] for x in sample],dtype=torch.float32)
        ch=torch.tensor([x[1] for x in sample],dtype=torch.float32)
        generator=edge_generator.EdgeGenerator(700,100,20000,1000000,10,'global')
        edges, features=generator.generate_edges(t,ch)
        q=(features/(65537/2**32)).clamp(0,65535).round().to(torch.int64)
        slots=[0]*len(sample)
        for src,dst in edges.t().tolist():
            dt=sample[dst][0]-sample[src][0]; offset=sample[src][1]-sample[dst][1]
            slot=offset//10 if offset>=0 else 21+offset//10
            assert not ((slots[dst]>>(17*slot))&1)
            slots[dst]|=((dt<<1)|1)<<(17*slot)
        for i,(tm,c) in enumerate(sample):
            events.append((tm<<12)|(c<<2)|((i==len(sample)-1)<<1)|1)
            all_edges.append(slots[i]); all_features.append((int(q[i,0])<<16)|int(q[i,1]))
    out=Path('../HW/verification/tiny_conv1_work/integrated_directed_input'); out.mkdir(parents=True,exist_ok=True)
    for name,values,width in [('events',events,8),('edges',all_edges,90),('features',all_features,8)]:
        (out/f'{name}.mem').write_text(''.join(f'{x:0{width}x}\n' for x in values))
    print(f'events={len(events)} samples={len(samples)} edges={sum(sum((x>>(17*s))&1 for s in range(21)) for x in all_edges)}')

if __name__=='__main__': main()
