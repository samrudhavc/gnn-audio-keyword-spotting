
from pathlib import Path

import torch
import yaml
import dotmap

from models.recognition import LNRecognition


#CHECKPOINT = "checkpoints/best_model_calibrated.ckpt"
CHECKPOINT = "checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt"
#OUTPUT_DIR = Path("fpga_export_calibrated")
OUTPUT_DIR = Path("fpga_export_tiny")


def checked_int(value, name):
    value = float(value)
    rounded = round(value)

    if abs(value - rounded) > 0.001:
        raise ValueError(f"{name} is not an integer: {value}")

    return int(rounded)


def encode_signed32(value):
    if not -(2**31) <= value < 2**31:
        raise ValueError(f"32-bit bias overflow: {value}")

    return value & 0xFFFFFFFF


def export_layer(conv, layer_number):
    bits = 16 if layer_number == 1 else 8
    input_dim = conv.input_dim
    output_dim = conv.output_dim

    centered = conv.qlinear.weight.detach().cpu()
    biases = conv.qlinear.bias.detach().cpu()

    zero_point = checked_int(
        conv.observer_weight.zero_point.item(),
        "weight zero point"
    )

    assert tuple(centered.shape) == (output_dim, input_dim)
    assert tuple(biases.shape) == (output_dim,)

    max_weight = (1 << bits) - 1
    words = []

    for channel in range(output_dim):
        raw_weights = []

        for j in range(input_dim):
            centered_value = checked_int(
                centered[channel, j].item(),
                f"conv{layer_number} channel{channel} weight{j}"
            )

            raw = centered_value + zero_point

            if not 0 <= raw <= max_weight:
                raise ValueError(
                    f"Unsigned weight overflow: "
                    f"layer={layer_number}, channel={channel}, "
                    f"weight={j}, value={raw}"
                )

            raw_weights.append(raw)

        bias = checked_int(
            biases[channel].item(),
            f"conv{layer_number} channel{channel} bias"
        )

        bias_encoded = encode_signed32(bias)

        if layer_number == 1:
            # Bits 31:0 = bias
            # Bits 95:32 = four 16-bit weights
            packed = bias_encoded

            for j, weight in enumerate(raw_weights):
                packed |= weight << (32 + 16 * j)

            words.append(f"{packed:024x}")

            # Verify the packed representation.
            assert (packed & 0xFFFFFFFF) == bias_encoded

            for j, weight in enumerate(raw_weights):
                decoded = (packed >> (32 + 16*j)) & 0xFFFF
                assert decoded == weight

        else:
            # First eight words: 64 weights, 8 per word.
            channel_words = []

            for block in range((input_dim - 2) // 8):
                packed = 0

                for j in range(8):
                    weight = raw_weights[block * 8 + j]
                    packed |= weight << (8 * j)

                channel_words.append(packed)

            # Final word:
            # bits 31:0   = signed bias
            # bits 47:32  = reserved
            # bits 55:48  = reserved
            # bits 63:56  = remaining weights (see note below)
            #
            # The RTL actually reads:
            # bias = [543:512]
            # weight64 = [567:560]
            # weight65 = [575:568]
            #
            # Relative to word 8:
            # bias = [31:0]
            # weight64 = [55:48]
            # weight65 = [63:56]

            final_word = bias_encoded
            final_word |= raw_weights[input_dim - 2] << 48
            final_word |= raw_weights[input_dim - 1] << 56

            channel_words.append(final_word)

            assert len(channel_words) == (input_dim - 2) // 8 + 1

            # Round-trip verification.
            reconstructed = []

            for word in channel_words[:-1]:
                for j in range(8):
                    reconstructed.append((word >> (8*j)) & 0xFF)

            reconstructed.append(
                (channel_words[-1] >> 48) & 0xFF
            )
            reconstructed.append(
                (channel_words[-1] >> 56) & 0xFF
            )

            assert reconstructed == raw_weights
            assert (channel_words[-1] & 0xFFFFFFFF) == bias_encoded

            words.extend(f"{word:016x}" for word in channel_words)

    expected = output_dim if layer_number == 1 else output_dim * ((input_dim - 2) // 8 + 1)
    assert len(words) == expected

    output_file = OUTPUT_DIR / f"conv_{layer_number}_weights.mem"
    output_file.write_text("\n".join(words) + "\n")

    return {
        "layer": layer_number,
        "words": len(words),
        "weight_zero_point": zero_point,
        "input_zero_point": checked_int(
            conv.observer_input.zero_point.item(),
            "input zero point"
        ),
        "output_zero_point": checked_int(
            conv.observer_output.zero_point.item(),
            "output zero point"
        ),
        "multiplier": checked_int(
            conv.qscale_m.item(),
            "fixed-point multiplier"
        ),
    }



def main():
    with open("configs/digits_tiny_aug.yaml", "r") as f:
        cfg = dotmap.DotMap(yaml.safe_load(f))

    # Load the exact selected checkpoint directly.
    checkpoint = torch.load(
        CHECKPOINT,
        map_location="cpu",
        weights_only=False
    )

    # Construct the normal model architecture.
    model = LNRecognition(config=cfg)

    # Create empty qlinear layers before loading the checkpoint.
    # This is necessary because qlinear is created dynamically
    # during quantization in the original model implementation.
    for i in range(1, 5):
        conv = getattr(model.model, f"conv{i}")
        conv.qlinear = torch.nn.Linear(
            conv.input_dim,
            conv.output_dim,
            bias=True
        )

    # Restore every saved parameter exactly as stored.
    result = model.load_state_dict(
        checkpoint["state_dict"],
        strict=True
    )

    model.eval()

    print("Checkpoint loaded:", result)
    print("Epoch:", checkpoint.get("epoch"))
    print("Global step:", checkpoint.get("global_step"))

    # Do not call model.model.quantize() here.
    # It would recalculate the stored quantization parameters.

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    report = []

    for i in range(1, 5):
        conv = getattr(model.model, f"conv{i}")
        info = export_layer(conv, i)
        report.append(info)

        print(
            f"Conv {i}: exported {info['words']} words "
            f"to {OUTPUT_DIR}"
        )

    print("\nQuantization parameters:")
    for info in report:
        print(info)

    print("\nExport completed.")


if __name__ == "__main__":
    main()
