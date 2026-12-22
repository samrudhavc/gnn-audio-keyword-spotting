from pathlib import Path
import hashlib
import torch
import edge_generator

# ---------------------------------------
# Configuration
# ---------------------------------------

NUM_CHANNELS = 700
CHANNEL_RADIUS = 100
TIME_RADIUS = 20000
TIME_WINDOW = 1000000
SKIP_CHANNELS = 10
MAX_EDGES = 21

INPUT_SCALE = 1.5259021893143654e-05

DATASET_DIR = Path(
    "datasets/hdspikes/processed/test"
)

OUTPUT_DIR = Path(
    "../HW/verification/tiny_graph/shd"
)

OUTPUT_DIR.mkdir(
    parents=True,
    exist_ok=True
)

# Start with one complete speech sample.
SAMPLE_IDS = [0]

event_words = []
edge_words = []
feature_words = []

sample_information = []

total_events = 0
total_edges = 0


# ---------------------------------------
# Load and preprocess real SHD data
# ---------------------------------------

def load_sample(sample_id):

    path = DATASET_DIR / f"{sample_id}.pt"

    data = torch.load(
        path,
        map_location="cpu",
        weights_only=False
    )

    pos = data.pos.clone()

    original_events = len(pos)

    assert original_events > 0

    # Match SpikingDS.__getitem__ exactly.

    pos[:, 0] = pos[:, 0] - pos[0, 0]

    pos[:, 0] *= 1e6

    pos[:, 0] = torch.round(pos[:, 0])

    pos = pos[pos[:, 0] < TIME_WINDOW]

    assert len(pos) > 0

    assert torch.isfinite(pos).all()

    times = pos[:, 0].to(torch.int64)

    channels = pos[:, 1].to(torch.int64)

    assert torch.all(
        times[1:] >= times[:-1]
    )

    assert torch.all(times >= 0)

    assert torch.all(times < TIME_WINDOW)

    assert torch.all(channels >= 0)

    assert torch.all(
        channels < NUM_CHANNELS
    )

    assert torch.equal(
        channels.to(pos.dtype),
        pos[:, 1]
    )

    label = int(data.y.item())

    return (
        path,
        pos,
        times.tolist(),
        channels.tolist(),
        label,
        original_events
    )


# ---------------------------------------
# Hardware edge-slot mapping
# ---------------------------------------

def edge_slot(offset):

    assert offset % SKIP_CHANNELS == 0

    step = offset // SKIP_CHANNELS

    if step >= 0:
        slot = step
    else:
        slot = MAX_EDGES + step

    assert 0 <= slot < MAX_EDGES

    return slot


# ---------------------------------------
# Generate software graph reference
# ---------------------------------------

def process_sample(sample_id):

    global total_events
    global total_edges

    (
        path,
        pos,
        times,
        channels,
        label,
        original_events
    ) = load_sample(sample_id)

    generator = edge_generator.EdgeGenerator(
        NUM_CHANNELS,
        CHANNEL_RADIUS,
        TIME_RADIUS,
        TIME_WINDOW,
        SKIP_CHANNELS,
        "global"
    )

    edges, features = generator.generate_edges(
        pos[:, 0],
        pos[:, 1]
    )

    assert features.shape == (
        len(times), 2
    )

    quantized = (
        features / INPUT_SCALE
    ).clamp(
        0, 65535
    ).round().to(torch.int64)

    slots = [
        [0] * MAX_EDGES
        for _ in times
    ]

    sample_edges = 0

    for source, target in edges.t().tolist():

        assert 0 <= source < target < len(times)

        dt = times[target] - times[source]

        offset = (
            channels[source]
            - channels[target]
        )

        assert 0 <= dt <= TIME_RADIUS

        assert abs(offset) <= CHANNEL_RADIUS

        slot = edge_slot(offset)

        assert slots[target][slot] == 0

        slots[target][slot] = (
            (dt << 1) | 1
        )

        sample_edges += 1

    # -----------------------------------
    # Pack hardware reference words
    # -----------------------------------

    for i in range(len(times)):

        timestamp = times[i]

        channel = channels[i]

        is_last = int(
            i == len(times) - 1
        )

        event_word = (
            (timestamp << 12)
            | (channel << 2)
            | (is_last << 1)
            | 1
        )

        event_words.append(event_word)

        packed_edges = 0

        for slot in range(MAX_EDGES):

            packed_edges |= (
                slots[i][slot]
                << (17 * slot)
            )

        edge_words.append(packed_edges)

        time_feature = int(
            quantized[i, 0]
        )

        channel_feature = int(
            quantized[i, 1]
        )

        feature_word = (
            (time_feature << 16)
            | channel_feature
        )

        feature_words.append(feature_word)

    total_events += len(times)

    total_edges += sample_edges

    sample_information.append(
        f"sample={sample_id},"
        f"label={label},"
        f"events={len(times)},"
        f"edges={sample_edges}"
    )

    print()
    print("Sample:", path)
    print("Label:", label)
    print("Original events:", original_events)
    print("Processed events:", len(times))
    print("Connected edges:", sample_edges)
    print("Duration (us):", times[-1])
    print("Minimum channel:", min(channels))
    print("Maximum channel:", max(channels))

    print(
        "Average edges/event:",
        sample_edges / len(times)
    )


# ---------------------------------------
# Write reference memory files
# ---------------------------------------

def write_mem(filename, words, digits):

    path = OUTPUT_DIR / filename

    with path.open("w") as file:

        for word in words:

            file.write(
                f"{word:0{digits}X}\n"
            )

    print(
        f"{path}: {len(words)} words"
    )


for sample_id in SAMPLE_IDS:

    process_sample(sample_id)


assert len(event_words) == total_events

assert len(edge_words) == total_events

assert len(feature_words) == total_events


write_mem(
    "shd_events.mem",
    event_words,
    8
)

write_mem(
    "shd_edges.mem",
    edge_words,
    90
)

write_mem(
    "shd_features.mem",
    feature_words,
    8
)


# ---------------------------------------
# Save reproducibility information
# ---------------------------------------

extension_path = Path(
    edge_generator.__file__
)

extension_hash = hashlib.sha256(
    extension_path.read_bytes()
).hexdigest()

metadata = OUTPUT_DIR / "metadata.txt"

metadata.write_text(
    f"dataset=SHD\n"
    f"split=test\n"
    f"samples={len(SAMPLE_IDS)}\n"
    f"events={total_events}\n"
    f"edges={total_edges}\n"
    f"input_scale={INPUT_SCALE}\n"
    f"torch_version={torch.__version__}\n"
    f"extension_sha256={extension_hash}\n"
    + "\n".join(sample_information)
    + "\n"
)

print()
print("=" * 50)
print("REAL SHD GRAPH REFERENCE GENERATION")
print("=" * 50)
print("Samples      :", len(SAMPLE_IDS))
print("Total events :", total_events)
print("Total edges  :", total_edges)
print("Output       :", OUTPUT_DIR)
print("=" * 50)
