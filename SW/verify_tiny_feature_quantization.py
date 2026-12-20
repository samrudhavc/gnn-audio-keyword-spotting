import torch

SCALE = 1.5259021893143654e-05
ZERO_POINT = 0
QMAX = 65535


def rtl_quantize(value, radius):

    numerator = value * QMAX

    quotient, remainder = divmod(
        numerator, radius
    )

    if (
        2 * remainder > radius
        or (
            2 * remainder == radius
            and quotient % 2 == 1
        )
    ):
        quotient += 1

    return min(quotient, QMAX)


def verify(name, radius):

    values = torch.arange(
        radius + 1,
        dtype=torch.float32
    )

    features = values / radius

    software = (
        ZERO_POINT + features / SCALE
    ).clamp(0, QMAX).round().to(torch.int64)

    hardware = torch.tensor(
        [
            rtl_quantize(i, radius)
            for i in range(radius + 1)
        ],
        dtype=torch.int64
    )

    mismatch = torch.where(
        software != hardware
    )[0]

    print(f"\n{name}")
    print("-" * 45)

    print("Total values :", len(values))
    print("Matches      :", len(values) - len(mismatch))
    print("Mismatches   :", len(mismatch))

    for i in mismatch[:20].tolist():

        print(
            f"Input={i:5d} "
            f"SW={software[i].item():5d} "
            f"RTL={hardware[i].item():5d}"
        )

    return len(mismatch)


errors = 0

errors += verify("TIME FEATURE", 20000)
errors += verify("CHANNEL FEATURE", 100)

print("\n" + "=" * 45)
print("TOTAL MISMATCHES:", errors)

if errors == 0:
    print("QUANTIZATION REFERENCE CHECK PASSED")
else:
    print("QUANTIZATION CORRECTION REQUIRED")

