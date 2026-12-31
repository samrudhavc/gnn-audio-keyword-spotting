from pathlib import Path
import json
ROOT=Path(__file__).resolve().parent/'fixtures'/'arithmetic_boundary'
PROFILES={2:(8,16,123,131,147,261778656,62865412),3:(16,32,147,114,135,302987200,45890364),4:(32,64,135,119,118,263328320,48936452)}
MASK40=(1<<40)-1

def signed40(x):
    x &= MASK40
    return x-(1<<40) if x&(1<<39) else x

def quant(n,d,zi,scale):
    div=d*scale; x=n*(1<<32)+zi*div; q,r=divmod(x,div)
    if 2*r>div or (2*r==div and q&1): q+=1
    return min(255,q)

def tie_acc(mult, parity):
    v=(mult & -mult).bit_length()-1
    mod=1<<(32-v); reduced=mult>>v
    a=((1<<(31-v))*pow(reduced,-1,mod))%mod
    candidates=[a+k*mod for k in range(-2,3) if -(1<<31) <= a+k*mod < (1<<31)]
    for cand in candidates:
        if (((cand*mult)&0xffffffff)==0x80000000 and (((cand*mult)>>32)&1)==parity): return cand
    raise AssertionError((mult,parity,candidates))

def make(layer):
    ni,no,zi,zw,zo,scale,mult=PROFILES[layer]
    # Repeated neighbors cover all slot/address boundaries; a following sample
    # repeats them after last-event validity clear, so stale payload is rejected.
    target=350; offsets=[s*10 if s<=10 else (s-21)*10 for s in range(21)]
    channels=[target+x for x in offsets]
    events=[]; edge_words=[]; in_words=[]
    for j,ch in enumerate(channels):
        vals=[0 if (j+i)%2==0 else 255 for i in range(ni)]
        if ni>2: vals[2]=zi
        events.append((10000+j*100,ch,0)); edge_words.append(0); in_words.append(sum(v<<(8*i) for i,v in enumerate(vals)))
    dtvals=[100+(s*997)%19000 for s in range(21)]; dtvals[0]=0; dtvals[10]=20000
    packed=sum(((dtvals[s]<<1)|1)<<(17*s) for s in range(21))
    targetvals=[0 if i%2==0 else 255 for i in range(ni)]
    events.append((100000,target,1)); edge_words.append(packed); in_words.append(sum(v<<(8*i) for i,v in enumerate(targetvals)))
    events.append((200000,target,1)); edge_words.append(packed); in_words.append(sum(v<<(8*i) for i,v in enumerate(targetvals)))
    # Packed Tiny weight rows, identical layout to the trained ROM (feature
    # bytes low-first, then time/channel bytes and signed 32-bit bias).
    stride=ni//8+1; words=[]
    for c in range(no):
        raw=[zw]*ni
        if c==0: raw[0]=255
        if c==1: raw[0]=0
        pos_t=zw; pos_f=zw
        bias=0
        if c==2: bias=tie_acc(mult,0)
        elif c==3: bias=tie_acc(mult,1)
        elif c==4: bias=tie_acc(mult,0)-1
        elif c==5: bias=tie_acc(mult,0)+1
        elif c==6: bias=2147483647
        elif c==7: bias=-2147483648
        elif c==8: bias=0 # exact output-zero/ReLU threshold
        elif c==9: pos_t=0; pos_f=255
        for k in range(stride-1):
            w=sum(raw[k*8+i]<<(8*i) for i in range(min(8,ni-k*8)))
            words.append(w)
        words.append((bias&0xffffffff)|(pos_t<<48)|(pos_f<<56))
    outdir=ROOT/f'conv{layer}'; outdir.mkdir(parents=True,exist_ok=True)
    (outdir/'weights.mem').write_text(''.join(f'{w:016x}\n' for w in words))
    ctx={}; expected=[]; observed={'positive_products':0,'negative_products':0,'positive_saturation':0,'zero_saturation':0,'threshold_outputs':0,'max_connected_event':False,'stale_neighbor_event_self_only':False,'tie_even_acc':tie_acc(mult,0),'tie_odd_acc':tie_acc(mult,1),'tie_below_acc':tie_acc(mult,0)-1,'tie_above_acc':tie_acc(mult,0)+1}
    for ei,(t,ch,last) in enumerate(events):
        outs=[]; active=[]
        ew=edge_words[ei]
        for s in range(21):
            e=(ew>>(17*s))&0x1ffff
            if e&1:
                addr=ch+offsets[s]
                if 0<=addr<700 and addr in ctx:
                    active.append((ctx[addr],quant(e>>1,20000,zi,scale),quant(offsets[s]+100,200,zi,scale)))
        if ei==21: observed['max_connected_event']=len(active)==21
        if ei==22: observed['stale_neighbor_event_self_only']=len(active)==0
        active.append((in_words[ei],quant(0,20000,zi,scale),quant(100,200,zi,scale)))
        for c in range(no):
            row=words[c*stride:(c+1)*stride]
            raw_bias=row[-1]&0xffffffff
            bias=signed40(raw_bias if raw_bias < (1<<31) else raw_bias-(1<<32))
            m=zo
            for msg,pt,pf in active:
                acc=bias
                for i in range(ni):
                    rawf=(msg>>(8*i))&255; raww=(row[i//8]>>(8*(i%8)))&255
                    prod=(rawf-zi)*(raww-zw)
                    if prod>0: observed['positive_products']+=1
                    if prod<0: observed['negative_products']+=1
                    acc=signed40(acc+prod)
                acc=signed40(acc+(pt-zi)*(((row[-1]>>48)&255)-zw))
                acc=signed40(acc+(pf-zi)*(((row[-1]>>56)&255)-zw))
                prod=acc*mult; q=prod>>32; r=prod&0xffffffff
                if r>0x80000000 or (r==0x80000000 and q&1): q+=1
                val=max(0,min(255,q+zo)); m=max(m,val)
            outs.append(m)
            if m==255: observed['positive_saturation']+=1
            if m==0: observed['zero_saturation']+=1
            if m==zo: observed['threshold_outputs']+=1
        expected.append(sum(v<<(8*i) for i,v in enumerate(outs)))
        if last: ctx.clear()
        else: ctx[ch]=in_words[ei]
    def dump(name,arr,width): (outdir/name).write_text(''.join(f'{x:0{width}x}\n' for x in arr))
    arith=[]
    for c in range(2,6):
        row=words[c*stride:(c+1)*stride]; raw_bias=row[-1]&0xffffffff; acc=signed40(raw_bias if raw_bias<(1<<31) else raw_bias-(1<<32)); prod=acc*mult; q=prod>>32; r=prod&0xffffffff
        if r>0x80000000 or (r==0x80000000 and q&1): q+=1
        arith.append(((q&((1<<72)-1))<<112)|((prod&((1<<72)-1))<<40)|(acc&MASK40))
    dump('arithmetic.mem',arith,46)
    dump('events.mem',[(t<<12)|(ch<<2)|(last<<1)|1 for t,ch,last in events],8)
    dump('edges.mem',edge_words,90); dump('features.mem',in_words,ni*2); dump('expected.mem',expected,no*2)
    (outdir/'coverage.json').write_text(json.dumps({'layer':layer,'events':len(events),'samples':2,'connected_edges':21,'profile':PROFILES[layer],'coverage':observed},indent=2)+'\n')
    print(layer,len(events),observed)
for l in PROFILES: make(l)
