"""Checkpoint-derived fixed-point references for Tiny Conv2--4.

Reads existing verified event/edge/Conv1 memories. Graph connectivity is
reconstructed independently as the latest preceding event per channel.
Writes separate output memories; never modifies the Conv1 references.
"""
import argparse
from pathlib import Path
import dotmap
import torch
import yaml
from torch_geometric.utils import add_self_loops, remove_self_loops
from data.dataset import SpikingDS
from models.recognition import LNRecognition
from tiny_conv1_integer_reference import divide_even

ROOT = Path(__file__).resolve().parent
WORK = ROOT.parent/'HW/verification/tiny_four_layer'
BASE = ROOT.parent/'HW/verification/tiny_conv1_work'


def load_model(config_path):
    cfg = dotmap.DotMap(yaml.safe_load(config_path.read_text()))
    state = torch.load(ROOT/'checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt', map_location='cpu', weights_only=False)['state_dict']
    model = LNRecognition(config=cfg)
    for i in range(1,5):
        conv = getattr(model.model, f'conv{i}')
        conv.qlinear = torch.nn.Linear(conv.input_dim, conv.output_dim)
    model.load_state_dict(state, strict=True)
    model.eval()
    return cfg, model.model


def graph_from_words(events, edge_words):
    context = {}
    sources, targets, dts, offsets = [], [], [], []
    for target, (event, packed) in enumerate(zip(events, edge_words)):
        channel = (event >> 2) & 1023
        for slot in range(21):
            edge = (packed >> (17*slot)) & 0x1ffff
            if edge & 1:
                offset = (slot if slot <= 10 else slot-21)*10
                source = context[channel+offset]
                sources.append(source); targets.append(target); dts.append(edge>>1); offsets.append(offset)
        sources.append(target); targets.append(target); dts.append(0); offsets.append(0)
        if event & 2:
            context.clear()
        else:
            context[channel] = target
    return tuple(torch.tensor(x, dtype=torch.int64) for x in (sources,targets,dts,offsets))


def fixed_layer(conv, x, source, target, dt, offset):
    zero = int(conv.observer_input.zero_point)
    scale = int(conv.qscale_in)
    def position(n, d):
        # Quantize after adding the integer zero point; ties round to even.
        denominator = d*scale
        return divide_even(n*2**32 + zero*denominator, denominator).clamp(0,255)
    pos_t = position(dt, 20000)
    pos_f = position(offset+100, 200)
    msg = torch.cat((x[source], pos_t[:,None], pos_f[:,None]), dim=1) - zero
    acc = msg @ conv.qlinear.weight.to(torch.int64).T + conv.qlinear.bias.to(torch.int64)
    q = (divide_even(acc*int(conv.qscale_m),2**32) + int(conv.observer_output.zero_point)).clamp(0,255)
    result = torch.full((len(x),conv.output_dim),int(conv.observer_output.zero_point),dtype=torch.int64)
    result.scatter_reduce_(0,target[:,None].expand(-1,conv.output_dim),q,reduce='amax',include_self=True)
    return result


def read_words(path):
    return [int(x,16) for x in path.read_text().split()]


def unpack(words, n):
    return torch.tensor([[(w>>(8*i))&255 for i in range(n)] for w in words],dtype=torch.int64)


def write_rows(path, rows):
    path.parent.mkdir(parents=True,exist_ok=True)
    with path.open('w') as out:
        for row in rows.tolist():
            out.write(''.join(f'{v:02x}' for v in reversed(row))+'\n')


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('datasets', nargs='*', default=['directed','random','sample_0','sample_1','sample_2'])
    parser.add_argument('--config',type=Path,default=ROOT/'configs/digits_tiny_aug.yaml')
    parser.add_argument('--base-dir',type=Path,default=BASE)
    parser.add_argument('--output-dir',type=Path,default=WORK)
    args=parser.parse_args()
    torch.set_num_threads(1)
    cfg, model=load_model(args.config)
    for name in args.datasets:
        folder=args.base_dir/name
        events=read_words(folder/'events.mem'); edges=read_words(folder/'edges.mem')
        x=unpack(read_words(folder/'integer.mem'),8)
        conv1_integer=x
        assert len(events)==len(edges)==len(x)
        source,target,dt,offset=graph_from_words(events,edges)
        actual=[]
        with torch.no_grad():
            for layer in range(2,5):
                conv=getattr(model,f'conv{layer}')
                x=fixed_layer(conv,x,source,target,dt,offset)
                write_rows(args.output_dir/name/f'conv{layer}.mem',x)
                actual.append(x)
        print(f'{name}: events={len(events)} graph_edges={len(source)-len(events)} layers={[tuple(v.shape) for v in actual]}',flush=True)
        if name.startswith('sample_'):
            sample=int(name.split('_')[1])
            data=SpikingDS(files=[str(ROOT/f'datasets/hdspikes/processed/test/{sample}.pt')],config=cfg,train=False)[0]
            data.batch=torch.zeros(data.num_nodes,dtype=torch.long)
            with torch.no_grad():
                for layer in range(2,5):
                    conv=getattr(model,f'conv{layer}')
                    prior=conv1_integer if layer==2 else actual[layer-3]
                    same_input=data.clone(); same_input.x=prior.to(torch.float32)
                    same_output=conv(same_input).to(torch.int64)
                    same_delta=actual[layer-2]-same_output
                    print(f'  conv{layer} same-previous-integer-input: mismatches={(same_delta!=0).sum().item()} max_abs={same_delta.abs().max().item()}',flush=True)
                for layer in range(1,5):
                    data.x=getattr(model,f'conv{layer}')(data)
                    if layer>1:
                        delta=actual[layer-2]-data.x.to(torch.int64)
                        values,counts=torch.unique(delta,return_counts=True)
                        print(f'  conv{layer}: mismatches={(delta!=0).sum().item()} max_abs={delta.abs().max().item()} distribution={dict(zip(values.tolist(),counts.tolist()))}',flush=True)
                pooled=model.pooling(data,model.conv4.observer_output)
                torch_prediction=int(model.fc2(torch.relu(model.fc1(pooled))).argmax())
                data.x=actual[-1].to(torch.float32)
                pooled=model.pooling(data,model.conv4.observer_output)
                fixed_prediction=int(model.fc2(torch.relu(model.fc1(pooled))).argmax())
                print(f'  prediction: pytorch={torch_prediction} integer={fixed_prediction} label={int(data.y.item())}',flush=True)


if __name__=='__main__': main()
