"""Check all Tiny convolution parameters and existing FPGA memory packing."""
from pathlib import Path
import torch

ROOT = Path(__file__).resolve().parent
CHECKPOINT = ROOT / 'checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt'


def main():
    state = torch.load(CHECKPOINT, map_location='cpu', weights_only=False)['state_dict']
    total = 0
    for layer, (inputs, outputs) in enumerate(((4, 8), (10, 16), (18, 32), (34, 64)), 1):
        prefix = f'model.conv{layer}.'
        stored_weights = state[prefix+'qlinear.weight']
        stored_biases = state[prefix+'qlinear.bias']
        assert torch.equal(stored_weights, stored_weights.round()), (layer, 'non-integral weight')
        assert torch.equal(stored_biases, stored_biases.round()), (layer, 'non-integral bias')
        weights = stored_weights.to(torch.int64)
        biases = stored_biases.to(torch.int64)
        assert tuple(weights.shape) == (outputs, inputs) and tuple(biases.shape) == (outputs,)
        zi = int(state[prefix+'observer_input.zero_point'])
        zw = int(state[prefix+'observer_weight.zero_point'])
        zo = int(state[prefix+'observer_output.zero_point'])
        multiplier = int(state[prefix+'qscale_m'])
        scales = [float(state[prefix+f'observer_{name}.scale']) for name in ('input', 'weight', 'output')]
        qscales = [int(state[prefix+f'qscale_{name}']) for name in ('in', 'w', 'out')]
        for measured, fixed in zip(scales, qscales):
            assert measured == float(torch.tensor(fixed, dtype=torch.float32) / 2**32), (layer, 'scale', measured, fixed)
        assert float(state[prefix+'m']) == float(torch.tensor(multiplier, dtype=torch.float32) / 2**32)
        words = [int(line, 16) for line in (ROOT.parent / f'HW/mem_tiny/conv_{layer}_weights.mem').read_text().split()]
        stride = 1 if layer == 1 else (inputs-2)//8+1
        assert len(words) == outputs*stride
        for channel in range(outputs):
            row = words[channel*stride:(channel+1)*stride]
            if layer == 1:
                raw = [(row[0] >> (32+16*j)) & 65535 for j in range(inputs)]
            else:
                raw = [(row[j//8] >> (8*(j%8))) & 255 for j in range(inputs-2)]
                raw += [(row[-1] >> 48)&255, (row[-1] >> 56)&255]
            decoded_bias = row[-1] & 0xffffffff
            if decoded_bias >= 2**31:
                decoded_bias -= 2**32
            assert raw == (weights[channel]+zw).tolist(), (layer, channel, 'weight')
            assert decoded_bias == int(biases[channel]), (layer, channel, 'bias')
            total += inputs+1
        print(f'conv{layer} shape={inputs}x{outputs} zi={zi} zw={zw} zo={zo} multiplier_q32={multiplier} scales={scales} qscales={qscales} words={len(words)} checked={outputs*(inputs+1)} mismatches=0')
    print(f'total_checkpoint_memory_checks={total} errors=0')


if __name__ == '__main__':
    main()
