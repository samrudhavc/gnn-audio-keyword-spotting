from pathlib import Path
import random
import torch
import edge_generator

SEED = 20261125
NUM_TESTS = 20

NUM_CHANNELS = 700
CHANNEL_RADIUS = 100
TIME_RADIUS = 20000
TIME_WINDOW = 1000000
SKIP_CHANNELS = 10
MAX_EDGES = 21

INPUT_SCALE = 1.5259021893143654e-05

rng = random.Random(SEED)

OUTPUT_DIR = Path("../HW/verification/tiny_graph/random")
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

event_words = []
edge_words = []
feature_words = []

total_edges = 0
total_events = 0


def generate_events(test_id):

    count = rng.randint(1, 500)

    times = []
    channels = []

    timestamp = 0

    repeated_channels = [
        rng.randrange(NUM_CHANNELS)
        for _ in range(5)
    ]

    for i in range(count):

        if i > 0:
            timestamp += rng.randint(0, 2000)

        distribution = test_id % 5

        if distribution == 0:
            channel = rng.randrange(700)

        elif distribution == 1:
            channel = rng.randint(250, 450)

        elif distribution == 2:
            channel = rng.choice([
                rng.randint(0, 30),
                rng.randint(669, 699)
            ])

        elif distribution == 3:
            channel = rng.choice(repeated_channels)

        else:
            channel = rng.choice(
                list(range(200, 401, 10))
            )

        times.append(timestamp)
        channels.append(channel)

    return times, channels


def edge_slot(offset):

    assert offset % SKIP_CHANNELS == 0

    step = offset // SKIP_CHANNELS

    if step >= 0:
        slot = step
    else:
        slot = MAX_EDGES + step

    assert 0 <= slot < MAX_EDGES

    return slot


def process_sample(times, channels):

    global total_events, total_edges

    generator = edge_generator.EdgeGenerator(
        NUM_CHANNELS,
        CHANNEL_RADIUS,
        TIME_RADIUS,
        TIME_WINDOW,
        SKIP_CHANNELS,
        "global"
    )

    t = torch.tensor(
        times,
        dtype=torch.float32
    )

    f = torch.tensor(
        channels,
        dtype=torch.float32
    )

    edges, features = generator.generate_edges(t, f)

    quantized = (
        features / INPUT_SCALE
    ).clamp(0, 65535).round().to(torch.int64)

    assert features.shape == (len(times), 2)

    slots = [
        [0] * MAX_EDGES
        for _ in times
    ]

    for source, target in edges.t().tolist():

        assert 0 <= source < target < len(times)

        dt = times[target] - times[source]

        offset = channels[source] - channels[target]

        assert 0 <= dt <= TIME_RADIUS
        assert abs(offset) <= CHANNEL_RADIUS

        slot = edge_slot(offset)

        assert slots[target][slot] == 0

        # edge_type:
        # dt[15:0], is_connected[0]

        slots[target][slot] = (dt << 1) | 1

        total_edges += 1

    for i in range(len(times)):

        timestamp = times[i]
        channel = channels[i]

        assert 0 <= timestamp < TIME_WINDOW
        assert 0 <= channel < NUM_CHANNELS

        is_last = int(i == len(times) - 1)

        # event_type:
        # t[19:0], f[9:0], is_last, valid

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
                slots[i][slot] << (17 * slot)
            )

        edge_words.append(packed_edges)

        time_feature = int(quantized[i, 0])
        channel_feature = int(quantized[i, 1])

        feature_word = (
            (time_feature << 16)
            | channel_feature
        )

        feature_words.append(feature_word)

        total_events += 1


for test_id in range(NUM_TESTS):

    times, channels = generate_events(test_id)

    process_sample(times, channels)

    print(
        f"Sample {test_id + 1:02d}: "
        f"{len(times)} events"
    )


def write_mem(filename, words, digits):

    path = OUTPUT_DIR / filename

    with path.open("w") as file:

        for word in words:
            file.write(f"{word:0{digits}X}\n")

    print(f"{path}: {len(words)} words")


assert len(event_words) == total_events
assert len(edge_words) == total_events
assert len(feature_words) == total_events

write_mem(
    "random_events.mem",
    event_words,
    8
)

write_mem(
    "random_edges.mem",
    edge_words,
    90
)

write_mem(
    "random_features.mem",
    feature_words,
    8
)

metadata = OUTPUT_DIR / "metadata.txt"

metadata.write_text(
    f"seed={SEED}\n"
    f"samples={NUM_TESTS}\n"
    f"events={total_events}\n"
    f"edges={total_edges}\n"
)

print()
print("=" * 50)
print("RANDOM GRAPH REFERENCE GENERATION")
print("=" * 50)
print("Seed         :", SEED)
print("Samples      :", NUM_TESTS)
print("Total events :", total_events)
print("Total edges  :", total_edges)
print("Output       :", OUTPUT_DIR)
print("=" * 50)
