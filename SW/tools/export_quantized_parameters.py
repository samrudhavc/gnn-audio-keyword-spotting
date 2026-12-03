import csv
import hashlib
import json
from pathlib import Path

import torch

CHECKPOINT = Path(
    "checkpoints/quantized_from_local_float/"
    "best_model_quantized_from_float.ckpt"
)

OUTPUT = Path("/workspace/HW_GNN_ACCELERATOR/parameters")
CONV_DIR = OUTPUT / "quantized_conv"
FC_DIR = OUTPUT / "floating_point_fc"

CONV_DIR.mkdir(parents=True, exist_ok=True)
FC_DIR.mkdir(parents=True, exist_ok=True)


def tensor_to_list(tensor):
    return tensor.detach().cpu().tolist()


def scalar_value(state, key):
    value = state.get(key)
    if value is None:
        return None
    if torch.is_tensor(value):
        return value.detach().cpu().item()
    return value


def export_integer_tensor(tensor, path):
    values = tensor.detach().cpu().to(torch.float64)

    if not torch.isfinite(values).all():
        raise ValueError(f"Non-finite values found in {path}")

    rounded = values.round()

    if not torch.equal(values, rounded):
        raise ValueError(f"Non-integer values found in {path}")

    integer_values = rounded.to(torch.int64)

    with path.open("w", newline="") as file:
        writer = csv.writer(file)
        if integer_values.ndim == 1:
            for value in integer_values.tolist():
                writer.writerow([value])
        elif integer_values.ndim == 2:
            writer.writerows(integer_values.tolist())
        else:
            raise ValueError(
                f"Unsupported tensor dimension {integer_values.ndim}: {path}"
            )

    return {
        "shape": list(integer_values.shape),
        "export_type": "signed_integer_decimal_csv",
        "min": int(integer_values.min().item()),
        "max": int(integer_values.max().item()),
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
    }


def export_float_tensor(tensor, path):
    values = tensor.detach().cpu().to(torch.float32)

    if not torch.isfinite(values).all():
        raise ValueError(f"Non-finite values found in {path}")

    with path.open("w", newline="") as file:
        writer = csv.writer(file)
        if values.ndim == 1:
            for value in values.tolist():
                writer.writerow([format(value, ".9g")])
        elif values.ndim == 2:
            writer.writerows([
                [format(value, ".9g") for value in row]
                for row in values.tolist()
            ])
        else:
            raise ValueError(
                f"Unsupported tensor dimension {values.ndim}: {path}"
            )

    return {
        "shape": list(values.shape),
        "export_type": "float32_decimal_csv",
        "min": float(values.min().item()),
        "max": float(values.max().item()),
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
    }


print(f"Loading checkpoint: {CHECKPOINT}")

checkpoint = torch.load(
    CHECKPOINT,
    map_location="cpu",
    weights_only=False
)
state = checkpoint["state_dict"]

manifest = {
    "checkpoint": str(CHECKPOINT),
    "checkpoint_sha256": hashlib.sha256(
        CHECKPOINT.read_bytes()
    ).hexdigest(),
    "convolution_layers": {},
    "fully_connected_layers": {},
}

# Export quantized convolution parameters.
for layer in ["conv1", "conv2", "conv3", "conv4"]:
    prefix = f"model.{layer}."
    print(f"\nExporting {layer}...")

    weight_key = prefix + "qlinear.weight"
    bias_key = prefix + "qlinear.bias"

    weight_path = CONV_DIR / f"{layer}_weight.csv"
    bias_path = CONV_DIR / f"{layer}_bias.csv"

    weight_info = export_integer_tensor(
        state[weight_key], weight_path
    )
    bias_info = export_integer_tensor(
        state[bias_key], bias_path
    )

    quantization = {}

    keys = [
        "num_bits_model",
        "num_bits_scale",
        "qscale_in",
        "qscale_w",
        "qscale_out",
        "qscale_m",
        "m",
        "observer_input.scale",
        "observer_input.zero_point",
        "observer_weight.scale",
        "observer_weight.zero_point",
        "observer_output.scale",
        "observer_output.zero_point",
    ]

    for key in keys:
        quantization[key] = scalar_value(state, prefix + key)

    manifest["convolution_layers"][layer] = {
        "weight_file": str(weight_path.relative_to(OUTPUT)),
        "bias_file": str(bias_path.relative_to(OUTPUT)),
        "weight": weight_info,
        "bias": bias_info,
        "quantization": quantization,
    }

    print("  Weight:", weight_info)
    print("  Bias:  ", bias_info)

# Export the currently floating-point classifier parameters.
for layer in ["fc1", "fc2"]:
    print(f"\nExporting {layer}...")

    prefix = f"model.{layer}."
    layer_info = {}

    for parameter in ["weight", "bias"]:
        key = prefix + parameter

        if key not in state:
            print(f"  WARNING: {key} not found")
            continue

        path = FC_DIR / f"{layer}_{parameter}.csv"
        layer_info[parameter] = export_float_tensor(
            state[key], path
        )
        layer_info[parameter]["file"] = str(
            path.relative_to(OUTPUT)
        )

    manifest["fully_connected_layers"][layer] = layer_info

manifest_path = OUTPUT / "parameter_manifest.json"

with manifest_path.open("w") as file:
    json.dump(manifest, file, indent=4)

print("\n========================================")
print("PARAMETER EXPORT COMPLETED")
print("Output directory:", OUTPUT)
print("Manifest:", manifest_path)
print("========================================")
