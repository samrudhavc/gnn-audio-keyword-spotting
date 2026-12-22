"""Generate independent fixed-point Tiny Conv1 vectors from trained SHD model.

Run from SW: ../.gcnn-audio-env/bin/python tiny_conv1_integer_reference.py 0 1 2
Inputs use graph-generator quantized node features; position features are exact
rational transforms quantized with checkpoint input scale 65537/2**32.
"""
import sys
from pathlib import Path
import dotmap
import torch
import yaml
from torch_geometric.utils import add_self_loops, remove_self_loops
from data.dataset import SpikingDS
from models.recognition import LNRecognition


def divide_even(n, d):
    q = torch.div(n, d, rounding_mode='floor')
    r = n - q * d
    return q + ((2*r > d) | ((2*r == d) & (q.remainder(2) != 0))).to(torch.int64)


def dump(path, rows, digits):
    with path.open('w') as f:
        for x in rows:
            f.write(f'{x:0{digits}x}\n')


def main():
    torch.set_num_threads(1)
    cfg = dotmap.DotMap(yaml.safe_load(Path('configs/digits_tiny_aug.yaml').read_text()))
    checkpoint = torch.load('checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt', map_location='cpu', weights_only=False)
    model = LNRecognition(config=cfg)
    for i in range(1, 5):
        conv = getattr(model.model, f'conv{i}')
        conv.qlinear = torch.nn.Linear(conv.input_dim, conv.output_dim)
    model.load_state_dict(checkpoint['state_dict'], strict=True)
    model.eval()
    net = model.model
    conv = net.conv1
    assert (int(conv.qscale_in), int(conv.qscale_m), int(conv.observer_input.zero_point), int(conv.observer_output.zero_point)) == (65537, 229, 0, 123)
    weights = conv.qlinear.weight.to(torch.int64)
    biases = conv.qlinear.bias.to(torch.int64)
    for sample in map(int, sys.argv[1:] or ['0']):
        data = SpikingDS(files=[f'datasets/hdspikes/processed/test/{sample}.pt'], config=cfg, train=False)[0]
        edges, _ = remove_self_loops(data.edge_index)
        edges, _ = add_self_loops(edges, num_nodes=data.num_nodes)
        source, target = edges
        times = torch.round(data.pos[:, 0] * 1000000).to(torch.int64)
        channels = torch.round(data.pos[:, 1] * 700).to(torch.int64)
        x = conv.observer_input.quantize_tensor(data.x).to(torch.int64)
        dt = times[target] - times[source]
        offset = channels[source] - channels[target]
        assert torch.all((dt >= 0) & (dt <= 20000))
        assert torch.all((offset >= -100) & (offset <= 100) & (offset.remainder(10) == 0))
        msg = torch.stack((x[source, 0], x[source, 1],
                           divide_even(dt * 2**32, 20000*65537).clamp(0,65535),
                           divide_even((offset+100)*2**32, 200*65537).clamp(0,65535)), dim=1)
        accumulator = msg @ weights.T + biases
        output = (divide_even(accumulator*229, 2**32) + 123).clamp(0,255)
        layer = torch.full((data.num_nodes, 8), 123, dtype=torch.int64)
        layer.scatter_reduce_(0, target[:, None].expand(-1,8), output, reduce='amax', include_self=True)
        with torch.no_grad():
            original = conv(data).to(torch.int64)
            def predict(first):
                work = data.clone()
                work.batch = torch.zeros(data.num_nodes, dtype=torch.long)
                work.x = first.to(torch.float32)
                for c in (net.conv2, net.conv3, net.conv4):
                    work.x = c(work)
                pooled = net.pooling(work, net.conv4.observer_output)
                return int(net.fc2(torch.relu(net.fc1(pooled))).argmax(dim=-1).item())
            original_prediction = predict(original)
            integer_prediction = predict(layer)
        delta = layer-original
        unique, counts = torch.unique(delta, return_counts=True)
        distribution = dict(zip(unique.tolist(), counts.tolist()))
        print(f'sample={sample} nodes={data.num_nodes} edges={data.edge_index.shape[1]} mismatches={(delta != 0).sum().item()} max_abs={delta.abs().max().item()} distribution={distribution} label={int(data.y.item())} original_prediction={original_prediction} integer_prediction={integer_prediction}', flush=True)
        out = Path(f'../HW/verification/tiny_conv1_work/sample_{sample}')
        out.mkdir(parents=True, exist_ok=True)
        packed_edges = [0]*data.num_nodes
        for s,t in edges.T.tolist():
            if s == t:
                continue
            offset_value = int(channels[s]-channels[t])
            slot = offset_value//10 if offset_value >= 0 else 21+offset_value//10
            dt_value = int(times[t]-times[s])
            assert ((packed_edges[t] >> (slot*17)) & 1) == 0
            packed_edges[t] |= ((dt_value << 1)|1) << (slot*17)
        events = [(int(times[i]) << 12) | (int(channels[i]) << 2) | (int(i == data.num_nodes-1)<<1) | 1 for i in range(data.num_nodes)]
        features = [(int(row[0])<<16)|int(row[1]) for row in x]
        pack = lambda rows: [sum(int(v) << (8*j) for j,v in enumerate(row)) for row in rows]
        dump(out/'events.mem', events, 8)
        dump(out/'edges.mem', packed_edges, 90)
        dump(out/'features.mem', features, 8)
        dump(out/'integer.mem', pack(layer.tolist()), 16)
        dump(out/'pytorch.mem', pack(original.tolist()), 16)
        print(f'written {out}', flush=True)


if __name__ == '__main__':
    main()
