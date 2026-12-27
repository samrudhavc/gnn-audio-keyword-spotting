"""Generate separate absolute-feature graph/Conv1 references for XSim."""
from __future__ import annotations

import hashlib
import random
import sys
from pathlib import Path

import dotmap
import torch
import yaml

ROOT = Path(__file__).resolve().parent
OUTROOT = ROOT.parent / "HW/verification/tiny_absolute_graph"
CONFIG = ROOT / "configs/digits_tiny_aug_absolute.yaml"
CHECKPOINT = ROOT / "checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt"
sys.path.insert(0, str(ROOT))
from data.edge_generator_absolute import EdgeGenerator, EXTENSION_PATH
from models.recognition import LNRecognition
from tiny_conv1_integer_reference import divide_even

NUM_CHANNELS = 700
CHANNEL_RADIUS = 100
TIME_RADIUS = 20000
TIME_WINDOW = 1000000
SKIP = 10
MAX_EDGES = 21


def q_rational(mean: torch.Tensor, denominator: int) -> torch.Tensor:
    return divide_even(mean.to(torch.int64) * 65535, denominator).clamp(0, 65535)


def pack_sample(name, times, channels, model, sample_index=0, label=-1):
    # Historical C++ accesses stride-2 views from the packed [N,2] dataset pos.
    packed = torch.stack((torch.as_tensor(times, dtype=torch.float32),
                          torch.as_tensor(channels, dtype=torch.float32)), dim=1)
    edge_generator = EdgeGenerator(NUM_CHANNELS, CHANNEL_RADIUS, TIME_RADIUS,
                                   TIME_WINDOW, SKIP, "global")
    edges, feature = edge_generator.generate_edges(packed[:, 0], packed[:, 1])
    if feature.shape != (len(times), 2):
        raise RuntimeError(f"bad historical feature shape {tuple(feature.shape)}")

    historical_mean_t = torch.round(feature[:, 0].to(torch.float64) * TIME_WINDOW).to(torch.int64)
    historical_mean_f = torch.round(feature[:, 1].to(torch.float64) * NUM_CHANNELS).to(torch.int64)
    q_historical = torch.stack((q_rational(historical_mean_t, TIME_WINDOW),
                                q_rational(historical_mean_f, NUM_CHANNELS)), dim=1)
    torch_q = model.model.conv1.observer_input.quantize_tensor(feature).to(torch.int64)

    slot_words = [0] * len(times)
    sources, targets = [], []
    sum_t = [0] * len(times)
    sum_f = [0] * len(times)
    neighbour_count = [0] * len(times)
    for source, target in edges.t().tolist():
        dt = int(times[target]) - int(times[source])
        offset = int(channels[source]) - int(channels[target])
        if not (0 <= source < target < len(times) and 0 <= dt <= TIME_RADIUS and
                abs(offset) <= CHANNEL_RADIUS and offset % SKIP == 0):
            raise RuntimeError(f"invalid historical edge {source}->{target}")
        slot = offset // SKIP if offset >= 0 else MAX_EDGES + offset // SKIP
        if slot_words[target] & 1 << (17 * slot):
            raise RuntimeError("duplicate edge slot")
        slot_words[target] |= ((dt << 1) | 1) << (17 * slot)
        sources.append(source)
        targets.append(target)
        sum_t[target] += int(times[source])
        sum_f[target] += int(channels[source])
        neighbour_count[target] += 1

    # Match the finite-width RTL's exact integer accumulation and positive
    # half-up mean before rational Q16 quantization.
    mean_t = torch.tensor([
        (total + count // 2) // count if count else 0
        for total, count in zip(sum_t, neighbour_count)
    ], dtype=torch.int64)
    mean_f = torch.tensor([
        (total + count // 2) // count if count else 0
        for total, count in zip(sum_f, neighbour_count)
    ], dtype=torch.int64)
    q = torch.stack((q_rational(mean_t, TIME_WINDOW),
                     q_rational(mean_f, NUM_CHANNELS)), dim=1)

    events = [
        (int(t) << 12) | (int(c) << 2) | (int(i == len(times) - 1) << 1) | 1
        for i, (t, c) in enumerate(zip(times, channels))
    ]

    # Independent integer Conv1 reference using rational feature quantization.
    source = torch.tensor(sources + list(range(len(times))), dtype=torch.int64)
    target = torch.tensor(targets + list(range(len(times))), dtype=torch.int64)
    dt = torch.tensor([int(times[t]) - int(times[s]) for s, t in zip(sources, targets)] +
                      [0] * len(times), dtype=torch.int64)
    offset = torch.tensor([int(channels[s]) - int(channels[t]) for s, t in zip(sources, targets)] +
                          [0] * len(times), dtype=torch.int64)
    pos_t = divide_even(dt * (1 << 32), TIME_RADIUS * int(model.model.conv1.qscale_in)).clamp(0, 65535)
    pos_f = divide_even((offset + CHANNEL_RADIUS) * (1 << 32),
                        (2 * CHANNEL_RADIUS) * int(model.model.conv1.qscale_in)).clamp(0, 65535)
    messages = torch.cat((q[source], pos_t[:, None], pos_f[:, None]), dim=1)
    conv = model.model.conv1
    accum = messages @ conv.qlinear.weight.to(torch.int64).T + conv.qlinear.bias.to(torch.int64)
    out = (divide_even(accum * int(conv.qscale_m), 1 << 32) +
           int(conv.observer_output.zero_point)).clamp(0, 255)
    conv1 = torch.full((len(times), 8), int(conv.observer_output.zero_point), dtype=torch.int64)
    conv1.scatter_reduce_(0, target[:, None].expand(-1, 8), out, reduce="amax", include_self=True)
    packed_conv1 = [sum(int(v) << (8 * c) for c, v in enumerate(row)) for row in conv1.tolist()]

    folder = OUTROOT / name
    folder.mkdir(parents=True, exist_ok=True)
    words = {
        "events.mem": (events, 8),
        "edges.mem": (slot_words, 90),
        "features.mem": ([int(a) << 16 | int(b) for a, b in q.tolist()], 8),
        "features_historical.mem": ([int(a) << 16 | int(b) for a, b in q_historical.tolist()], 8),
        "features_pytorch.mem": ([int(a) << 16 | int(b) for a, b in torch_q.tolist()], 8),
        "integer.mem": (packed_conv1, 16),
    }
    for filename, (values, digits) in words.items():
        (folder / filename).write_text("".join(f"{value:0{digits}x}\n" for value in values))
    mismatch = int((q != torch_q).any(dim=1).sum())
    info = {
        "name": name, "sample_index": sample_index, "label": label,
        "events": len(times), "connected_edges": len(sources),
        "feature_rows_differing_from_pytorch_quantization": mismatch,
        "feature_scalar_mismatches": int((q != torch_q).sum()),
        "max_abs_feature_quantized_difference": int((q - torch_q).abs().max()),
        "integer_mean_rows_differing_from_historical_float_mean": int(
            ((mean_t != historical_mean_t) | (mean_f != historical_mean_f)).sum()),
        "integer_mean_scalar_differences": int((mean_t != historical_mean_t).sum() +
                                                (mean_f != historical_mean_f).sum()),
        "hardware_q_rows_differing_from_historical_q": int((q != q_historical).any(dim=1).sum()),
        "feature_order": ["absolute_mean_timestamp/time_window", "absolute_mean_channel/num_channels"],
        "conv1_output_channels": 8,
    }
    (folder / "metadata.json").write_text(__import__("json").dumps(info, indent=2) + "\n")
    print(name, "events", len(times), "edges", len(sources),
          "input_q_rows_vs_pytorch", mismatch, flush=True)
    return info


def processed_sample(sample_id):
    data = torch.load(ROOT / f"datasets/hdspikes/processed/test/{sample_id}.pt",
                      map_location="cpu", weights_only=False)
    pos = data.pos.clone()
    pos[:, 0] -= pos[0, 0]
    pos[:, 0] *= 1e6
    pos[:, 0] = torch.round(pos[:, 0])
    pos = pos[pos[:, 0] < TIME_WINDOW]
    return [int(x) for x in pos[:, 0].tolist()], [int(x) for x in pos[:, 1].tolist()], int(data.y)


def random_samples():
    rng = random.Random(20261125)
    samples = []
    for test_id in range(20):
        count = rng.randint(1, 500)
        times, channels = [], []
        timestamp = 0
        repeated = [rng.randrange(NUM_CHANNELS) for _ in range(5)]
        for i in range(count):
            if i: timestamp += rng.randint(0, 2000)
            distribution = test_id % 5
            if distribution == 0: channel = rng.randrange(700)
            elif distribution == 1: channel = rng.randint(250, 450)
            elif distribution == 2: channel = rng.choice([rng.randint(0, 30), rng.randint(669, 699)])
            elif distribution == 3: channel = rng.choice(repeated)
            else: channel = rng.choice(list(range(200, 401, 10)))
            times.append(timestamp); channels.append(channel)
        samples.append((times, channels))
    return samples


def merge_sample_dirs(name: str, parts: list[str]):
    folder = OUTROOT / name
    folder.mkdir(parents=True, exist_ok=True)
    for filename in ("events.mem", "edges.mem", "features.mem", "features_historical.mem",
                     "features_pytorch.mem", "integer.mem"):
        lines = []
        for part in parts:
            lines.extend((OUTROOT / part / filename).read_text().splitlines())
        (folder / filename).write_text("\n".join(lines) + "\n")


def main():
    torch.set_num_threads(1)
    cfg = dotmap.DotMap(yaml.safe_load(CONFIG.read_text()))
    payload = torch.load(CHECKPOINT, map_location="cpu", weights_only=False)
    model = LNRecognition(cfg)
    for i in range(1, 5):
        layer = getattr(model.model, f"conv{i}")
        layer.qlinear = torch.nn.Linear(layer.input_dim, layer.output_dim, bias=True)
    model.load_state_dict(payload["state_dict"], strict=True); model.eval()

    directed = [
        [(1000 + i, 200 + 10 * i) for i in range(21)] + [(1200, 300), (1300, 300), (1400, 310)],
        [(0, 0), (20000, 0)], [(0, 699), (20001, 699)], [(0, 300)],
        [(0, 100), (20000, 200), (20001, 100)],
    ]
    information = []
    directed_parts = []
    for sid, pairs in enumerate(directed):
        part = f"directed_{sid:02d}"
        directed_parts.append(part)
        information.append(pack_sample(part, [p[0] for p in pairs], [p[1] for p in pairs],
                                       model, sid, -1))
    merge_sample_dirs("directed", directed_parts)
    random_parts = []
    for sid, (times, channels) in enumerate(random_samples()):
        part = f"random_{sid:02d}"
        random_parts.append(part)
        information.append(pack_sample(part, times, channels, model, sid, -1))
    merge_sample_dirs("random", random_parts)
    for sid in (0, 1, 2):
        times, channels, label = processed_sample(sid)
        information.append(pack_sample(f"sample_{sid}", times, channels, model, sid, label))

    metadata = {
        "feature_implementation": "absolute_cpp_53279b9",
        "historical_source_commit": "53279b9",
        "current_relative_extension_untouched": True,
        "absolute_extension_path": str(EXTENSION_PATH),
        "absolute_extension_sha256": hashlib.sha256(EXTENSION_PATH.read_bytes()).hexdigest(),
        "quantized_checkpoint_sha256": hashlib.sha256(CHECKPOINT.read_bytes()).hexdigest(),
        "configuration": str(CONFIG.relative_to(ROOT)),
        "samples": information,
    }
    OUTROOT.mkdir(parents=True, exist_ok=True)
    (OUTROOT / "metadata.json").write_text(__import__("json").dumps(metadata, indent=2) + "\n")
    print("wrote", OUTROOT, flush=True)


if __name__ == "__main__":
    main()
