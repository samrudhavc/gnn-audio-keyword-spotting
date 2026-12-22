"""Replay the verified random graph vectors through an independent integer Conv1."""
from pathlib import Path
import sys
import torch


def even(n, d):
    q, r = divmod(n, d)
    return q + (2*r > d or (2*r == d and q % 2 == 1))


def main():
    base = Path(sys.argv[1]) if len(sys.argv)>1 else Path('../HW/verification/tiny_graph/random')
    dest = Path(sys.argv[2]) if len(sys.argv)>2 else Path('../HW/verification/tiny_conv1_work/random')
    prefix = sys.argv[3] if len(sys.argv)>3 else 'random_'
    dest.mkdir(parents=True, exist_ok=True)
    events, edges, features = ([int(x,16) for x in (base/f'{prefix}{name}.mem').read_text().split()] for name in ('events','edges','features'))
    state = torch.load('checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt', map_location='cpu', weights_only=False)['state_dict']
    weights = state['model.conv1.qlinear.weight'].to(torch.int64).tolist()
    biases = state['model.conv1.qlinear.bias'].to(torch.int64).tolist()
    context = {}
    outputs = []
    for event, packed, feature in zip(events, edges, features):
        channel = (event >> 2) & 1023
        own = [feature >> 16, feature & 65535]
        messages = [own + [0, even(100*2**32,200*65537)]]
        for slot in range(21):
            edge = (packed >> (17*slot)) & 0x1ffff
            if edge & 1:
                offset = (slot if slot <= 10 else slot-21)*10
                source = channel+offset
                assert source in context
                messages.append(context[source] + [even((edge>>1)*2**32,20000*65537), even((offset+100)*2**32,200*65537)])
        result = []
        for w,b in zip(weights,biases):
            values = [max(0,min(255,even((b+sum(a*z for a,z in zip(m,w)))*229,2**32)+123)) for m in messages]
            result.append(max([123]+values))
        outputs.append(sum(x << (8*i) for i,x in enumerate(result)))
        if event & 2:
            context.clear()
        else:
            context[channel] = own
    for name, values, width in [('events',events,8), ('edges',edges,90), ('features',features,8), ('integer',outputs,16)]:
        (dest/f'{name}.mem').write_text(''.join(f'{v:0{width}x}\n' for v in values))
    print(f'events={len(events)} samples={sum(bool(x&2) for x in events)} reference={dest}')


if __name__ == '__main__':
    main()
