import random
import torch
import edge_generator


# ---------------------------------------------------------
# Configuration
# ---------------------------------------------------------

SEED = 20261125
NUM_RANDOM_TESTS = 500

NUM_CHANNELS = 700
CHANNEL_RADIUS = 100
TIME_RADIUS = 20000
TIME_WINDOW = 1000000
SKIP_CHANNELS = 10

random.seed(SEED)
torch.manual_seed(SEED)

generator = edge_generator.EdgeGenerator(
    NUM_CHANNELS,
    CHANNEL_RADIUS,
    TIME_RADIUS,
    TIME_WINDOW,
    SKIP_CHANNELS,
    "global"
)


# ---------------------------------------------------------
# Python reference implementation
# ---------------------------------------------------------

def python_reference(times, channels):
    channel_last_event = [None] * NUM_CHANNELS

    python_edges = []
    python_features = []

    for idx in range(len(times)):

        time = float(times[idx])
        channel = int(channels[idx])

        sum_time = 0.0
        sum_channel = 0.0
        count = 0

        for n_channel in range(
            int(channel - CHANNEL_RADIUS),
            int(channel + CHANNEL_RADIUS + 1),
            SKIP_CHANNELS
        ):

            if n_channel < 0 or n_channel >= NUM_CHANNELS:
                continue

            previous = channel_last_event[n_channel]

            if previous is not None:

                n_time, n_idx = previous

                if time - n_time <= TIME_RADIUS:

                    python_edges.append((n_idx, idx))

                    sum_time += time - n_time
                    sum_channel += abs(channel - n_channel)

                    count += 1

        if count > 0:

            mean_time = round(sum_time / count + 1e-6)
            mean_channel = round(sum_channel / count + 1e-6)

            python_features.append([
                mean_time / TIME_RADIUS,
                mean_channel / CHANNEL_RADIUS
            ])

        else:
            python_features.append([0.0, 0.0])

        channel_last_event[channel] = (time, idx)

    if python_edges:
        python_edge_tensor = torch.tensor(
            python_edges,
            dtype=torch.int64
        ).t().contiguous()
    else:
        python_edge_tensor = torch.empty(
            (2, 0),
            dtype=torch.int64
        )

    python_feature_tensor = torch.tensor(
        python_features,
        dtype=torch.float32
    ).reshape(-1, 2)

    return python_edge_tensor, python_feature_tensor


# ---------------------------------------------------------
# Generate random event sequences
# ---------------------------------------------------------

def generate_random_events(test_number):

    # Different graph sizes
    if test_number % 5 == 0:
        num_events = random.randint(1, 20)
    elif test_number % 5 == 1:
        num_events = random.randint(20, 100)
    elif test_number % 5 == 2:
        num_events = random.randint(100, 300)
    elif test_number % 5 == 3:
        num_events = random.randint(300, 500)
    else:
        num_events = random.randint(1, 500)

    # Different channel distributions
    distribution = test_number % 4

    if distribution == 0:
        # Entire channel range
        channel_values = [
            random.randint(0, NUM_CHANNELS - 1)
            for _ in range(num_events)
        ]

    elif distribution == 1:
        # Concentrated around the centre
        channel_values = [
            max(0, min(699, random.randint(250, 450)))
            for _ in range(num_events)
        ]

    elif distribution == 2:
        # Concentrated near lower and upper boundaries
        channel_values = [
            random.choice([
                random.randint(0, 30),
                random.randint(669, 699)
            ])
            for _ in range(num_events)
        ]

    else:
        # Repeated channels
        selected_channels = [
            random.randint(0, NUM_CHANNELS - 1)
            for _ in range(5)
        ]

        channel_values = [
            random.choice(selected_channels)
            for _ in range(num_events)
        ]

    # Generate monotonically increasing timestamps.
    # This satisfies the chronological ordering expected by
    # both implementations.
    time_values = []
    current_time = random.randint(0, 1000)

    for _ in range(num_events):

        current_time += random.randint(1, 5000)
        time_values.append(current_time)

    times = torch.tensor(
        time_values,
        dtype=torch.float32
    )

    channels = torch.tensor(
        channel_values,
        dtype=torch.float32
    )

    return times, channels


# ---------------------------------------------------------
# Compare C++ and Python implementations
# ---------------------------------------------------------

print("=" * 65)
print("RANDOMIZED EDGE GENERATOR VERIFICATION")
print("=" * 65)

print("Random seed:", SEED)
print("Number of tests:", NUM_RANDOM_TESTS)
print("Events per test: 1 to 500")
print()

passed = 0
failed = 0




for test_number in range(1, NUM_RANDOM_TESTS + 1):

    times, channels = generate_random_events(test_number)

    # C++ implementation
    cpp_edges, cpp_features = generator.generate_edges(
        times,
        channels
    )

    # Python reference implementation
    python_edges, python_features = python_reference(
        times,
        channels
    )

    # Exact edge comparison
    edges_match = torch.equal(
        cpp_edges,
        python_edges
    )

    # Feature comparison
    features_match = torch.allclose(
        cpp_features,
        python_features,
        rtol=1e-6,
        atol=1e-7
    )
    # ////////////////////////////////////////////////////////
    diff = torch.abs(cpp_features - python_features)

    print("\nFEATURE MISMATCH DIAGNOSTICS")
    print("Exact equality:", torch.equal(cpp_features, python_features))
    print("Allclose:", torch.allclose(cpp_features, python_features, atol=1e-7, rtol=1e-6))
    print("Maximum absolute difference:", diff.max().item())

    mismatch_indices = torch.nonzero(cpp_features != python_features, as_tuple=False)

    print("Number of differing values:", mismatch_indices.shape[0])

    for idx in mismatch_indices[:20]:
        i, j = idx.tolist()
        print(
            f"Event {i}, feature {j}: "
            f"C++={cpp_features[i, j].item():.12f}, "
            f"Python={python_features[i, j].item():.12f}, "
            f"Difference={diff[i, j].item():.12e}"
        )
    # ////////////////////////////////////////////////////////
    
    if edges_match and features_match:
        passed += 1

    else:
        failed += 1

        print()
        print("MISMATCH DETECTED")
        print("-" * 65)
        print("Test number:", test_number)
        print("Number of events:", len(times))

        print("\nInput timestamps:")
        print(times)

        print("\nInput channels:")
        print(channels)

        print("\nC++ edges:")
        print(cpp_edges)

        print("\nPython edges:")
        print(python_edges)

        print("\nC++ features:")
        print(cpp_features)

        print("\nPython features:")
        print(python_features)

        print("\nEdge match:", edges_match)
        print("Feature match:", features_match)

        print("\nStopping after first mismatch.")
        break
    # ////////////////////////////////////////////////////////
    if not torch.equal(cpp_features, python_features):
        diff = torch.abs(cpp_features - python_features)

        print("\nFEATURE PRECISION DIAGNOSTIC")
        print("----------------------------")
        print("Maximum absolute difference:", diff.max().item())
        print("Number of unequal elements:", torch.count_nonzero(diff).item())

        indices = torch.nonzero(diff > 0, as_tuple=False)

        for index in indices[:20]:
            i, j = index.tolist()
            print(
                f"Event {i}, feature {j}: "
                f"C++={cpp_features[i, j].item():.12f}, "
                f"Python={python_features[i, j].item():.12f}, "
                f"Difference={diff[i, j].item():.12e}"
            )

        print(
            "Close with atol=1e-7:",
            torch.allclose(cpp_features, python_features, atol=1e-7, rtol=0)
        )
        print(
            "Close with atol=1e-6:",
            torch.allclose(cpp_features, python_features, atol=1e-6, rtol=0)
        )

    # ////////////////////////////////////////////////////////

    if test_number % 50 == 0:
        print(
            f"Completed {test_number}/{NUM_RANDOM_TESTS} tests"
            f" | Passed: {passed}"
        )




# ---------------------------------------------------------
# Final report
# ---------------------------------------------------------

print()
print("=" * 65)
print("FINAL VERIFICATION REPORT")
print("=" * 65)

print("Total tests:", passed + failed)
print("Passed:", passed)
print("Failed:", failed)

if failed == 0:
    print()
    print("ALL RANDOMIZED TESTS PASSED.")
    print("C++ and Python outputs match for all tested sequences.")
else:
    print()
    print("VERIFICATION FAILED.")
    print("Investigate the mismatch before proceeding to FPGA RTL.")

print("=" * 65)
