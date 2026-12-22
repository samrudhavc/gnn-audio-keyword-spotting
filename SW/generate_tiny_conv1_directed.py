"""Directed Conv1-only stimuli and checkpoint-based integer expectations."""
from pathlib import Path
import torch
from generate_tiny_conv1_random_reference import even

def main():
    # Twenty-one populated channels around 300, followed by a target at 300.
    stream = [(1000+i, 200+10*i, (i*3001)%65536, (i*7001)%65536, False) for i in range(21)]
    stream += [(1200,300,65535,65535,False), (1300,300,0,0,False),
               (1400,310,65535,0,True), (0,0,0,65535,False),
               (20000,0,65535,0,True), (0,699,0,0,False),
               (20001,699,65535,65535,True), (0,300,0,0,True)]
    ckpt=torch.load('checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt',map_location='cpu',weights_only=False)['state_dict']
    weights=ckpt['model.conv1.qlinear.weight'].to(torch.int64).tolist()
    biases=ckpt['model.conv1.qlinear.bias'].to(torch.int64).tolist()
    context={}; events=[]; edges=[]; features=[]; outputs=[]
    for t,ch,tf,ff,last in stream:
        packed=0; msgs=[[tf,ff,0,even(100*2**32,200*65537)]]
        for slot in range(21):
            offset=(slot if slot<=10 else slot-21)*10
            candidate=ch+offset
            if candidate in context:
                old_t,old_tf,old_ff=context[candidate]
                dt=t-old_t
                if 0<=dt<=20000:
                    packed|=((dt<<1)|1)<<(17*slot)
                    msgs.append([old_tf,old_ff,even(dt*2**32,20000*65537),even((offset+100)*2**32,200*65537)])
        vals=[]
        for w,b in zip(weights,biases):
            vals.append(max([123]+[max(0,min(255,even((b+sum(x*y for x,y in zip(msg,w)))*229,2**32)+123)) for msg in msgs]))
        events.append((t<<12)|(ch<<2)|(int(last)<<1)|1); edges.append(packed)
        features.append((tf<<16)|ff); outputs.append(sum(v<<(8*i) for i,v in enumerate(vals)))
        if last: context.clear()
        else: context[ch]=(t,tf,ff)
    assert edges[21].bit_count() >= 21 and sum((edges[21]>>(17*s))&1 for s in range(21))==21
    out=Path('../HW/verification/tiny_conv1_work/directed'); out.mkdir(parents=True,exist_ok=True)
    for name,values,width in [('events',events,8),('edges',edges,90),('features',features,8),('integer',outputs,16)]:
        (out/f'{name}.mem').write_text(''.join(f'{x:0{width}x}\n' for x in values))
    print(f'events={len(events)} samples={sum((x>>1)&1 for x in events)} all_neighbours_event=21')

if __name__=='__main__': main()
