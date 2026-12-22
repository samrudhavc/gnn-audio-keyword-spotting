"""Compare the trained Tiny Conv1 with an exact integer MAC on real SHD data."""
from pathlib import Path

import dotmap
import torch
import yaml
from torch_geometric.utils import add_self_loops, remove_self_loops

from data.dataset import SpikingDS
from models.recognition import LNRecognition


def main():
    torch.set_num_threads(1)
    config = dotmap.DotMap(yaml.safe_load(Path('configs/digits_tiny_aug.yaml').read_text()))
    checkpoint = torch.load('checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt', map_location='cpu', weights_only=False)
    model = LNRecognition(config=config)
    for index in range(1, 5):
        layer = getattr(model.model, f'conv{index}')
        layer.qlinear = torch.nn.Linear(layer.input_dim, layer.output_dim, bias=True)
    model.load_state_dict(checkpoint['state_dict'], strict=True)
    model.eval()
    conv = model.model.conv1
    data = SpikingDS(files=['datasets/hdspikes/processed/test/0.pt'], config=config, train=False)[0]
    edges, _ = remove_self_loops(data.edge_index)
    edges, _ = add_self_loops(edges, num_nodes=data.num_nodes)
    source, target = edges
    with torch.no_grad():
        positions = data.pos[source] - data.pos[target]
        positions[:, 0] *= -50
        positions[:, 1] += 1 / 7
        positions[:, 1] *= 7 / 2
        inputs = conv.observer_input.quantize_tensor(torch.cat((data.x[source], positions), dim=1)).to(torch.int64)
        expected = conv.message_quant(None, data.x[source], data.pos[target], data.pos[source]).to(torch.int64)
        accum = inputs @ conv.qlinear.weight.to(torch.int64).T + conv.qlinear.bias.to(torch.int64)
        quotient = torch.div(accum * 229, 2**32, rounding_mode='floor')
        remainder = torch.remainder(accum * 229, 2**32)
        rounded = quotient + ((remainder > 2**31) | ((remainder == 2**31) & (quotient.remainder(2) == 1))).to(torch.int64)
        actual = (rounded + 123).clamp(0, 255)
        float_rounded = (torch.round(accum.to(torch.float32) * conv.m) + 123).clamp(0, 255).to(torch.int64)
        print(f'float32-rounded exact accumulator vs model message mismatches={(float_rounded != expected).sum().item()}')
        difference = (actual != expected).nonzero()
        print(f'nodes={data.num_nodes} messages={len(source)} message_values={actual.numel()} integer_vs_model_mismatches={len(difference)}')
        for edge, channel in difference[:10].tolist():
            print(f'message={edge} source={source[edge].item()} target={target[edge].item()} channel={channel} integer={actual[edge,channel].item()} model={expected[edge,channel].item()} input={inputs[edge].tolist()} accumulator={accum[edge,channel].item()}')
            a = accum[edge, channel].item()
            f = conv.qlinear(inputs[edge:edge+1].to(torch.float32))[0, channel]
            print(f'weights={conv.qlinear.weight[channel].tolist()} bias={conv.qlinear.bias[channel].item():.0f} exact_acc={a} float32_acc_single={f.item():.0f} float32_acc_batched={conv.qlinear(inputs.to(torch.float32))[edge, channel].item():.0f} exact_scaled={a*229/2**32:.12f} float32_scaled={(f*conv.m).item():.12f} integer_round={rounded[edge,channel].item()} float32_round={torch.round(f*conv.m).item():.0f}')
        aggregate = torch.full((data.num_nodes, 8), 123, dtype=torch.int64)
        aggregate.scatter_reduce_(0, target[:, None].expand(-1, 8), actual, reduce='amax', include_self=True)
        model_output = conv(data).to(torch.int64)
        differences = (aggregate != model_output).nonzero()
        print(f'output_values={aggregate.numel()} integer_vs_model_mismatches={len(differences)}')
        for node, channel in differences[:10].tolist():
            print(f'node={node} channel={channel} integer={aggregate[node,channel].item()} model={model_output[node,channel].item()}')
        reference_dir = Path('../HW/verification/tiny_conv1_work/reference')
        reference_dir.mkdir(parents=True, exist_ok=True)
        with (reference_dir / 'shd_conv1_expected.mem').open('w') as file:
            for row in model_output.tolist():
                file.write(''.join(f'{value:02x}' for value in reversed(row)) + '\n')
        with (reference_dir / 'shd_conv1_integer_mac.mem').open('w') as file:
            for row in aggregate.tolist():
                file.write(''.join(f'{value:02x}' for value in reversed(row)) + '\n')
        print(f'Wrote checkpoint model and integer-MAC outputs to {reference_dir}')


if __name__ == '__main__':
    main()
