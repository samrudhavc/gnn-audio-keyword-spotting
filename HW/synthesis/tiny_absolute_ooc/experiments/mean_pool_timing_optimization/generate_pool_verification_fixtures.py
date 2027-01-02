#!/usr/bin/env python3
"""Generate deterministic exact divider cases and fixture inventory.

Expected q/r values come from Python's integer divmod, independently of RTL.
The existing graph/Conv4/pool model fixtures are only inventoried; they are
never rewritten.
"""
from __future__ import annotations

import hashlib
import json
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
EXP = Path(__file__).resolve().parent
MAX_N = 16_384
QUOTIENTS = (0, 1, 2, 127, 128, 253, 254, 255)
RANDOM_CASES = 100_000


def round_even(q: int, r: int, n: int) -> int:
    return q + int(2 * r > n or (2 * r == n and (q & 1)))


def add_case(cases: list[tuple[int, int]], n: int, s: int) -> None:
    if not (1 <= n <= MAX_N and 0 <= s <= 255 * n):
        raise AssertionError((n, s))
    cases.append((n, s))


def build_divider_cases() -> dict[str, int | str]:
    cases: list[tuple[int, int]] = []
    for n in range(1, MAX_N + 1):
        remainders = {0, n - 1}
        if n > 1:
            remainders.add(1)
        remainders.add((n - 1) // 2)  # below half when a below-half value exists
        if n // 2 + 1 < n:
            remainders.add(n // 2 + 1)  # above half
        for q in QUOTIENTS:
            for r in sorted(remainders):
                if q * n + r <= 255 * n:
                    add_case(cases, n, q * n + r)
        if n % 2 == 0:
            for q in (2, 3, 254):
                add_case(cases, n, q * n + n // 2)
        add_case(cases, n, 0)
        add_case(cases, n, 255 * n)

    rng = random.Random(0x3B1_2026)
    for _ in range(RANDOM_CASES):
        n = rng.randint(1, MAX_N)
        add_case(cases, n, rng.randint(0, 255 * n))

    seen: set[tuple[int, int]] = set()
    repeated = 0
    out_path = EXP / "fixtures" / "divider_cases.mem"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    digest = hashlib.sha256()
    with out_path.open("w", encoding="ascii", newline="\n") as stream:
        for index, (n, s) in enumerate(cases):
            if (n, s) in seen:
                repeated += 1
            else:
                seen.add((n, s))
            q, r = divmod(s, n)
            rounded = round_even(q, r, n)
            if q > 255 or r >= n or not 0 <= rounded <= 255:
                raise AssertionError((s, n, q, r, rounded))
            channel = (index * 13 + (index >> 7)) & 63
            line = f"{s:06x} {n:04x} {channel:02x} {q:02x} {r:04x} {rounded:02x}\n"
            stream.write(line)
            digest.update(line.encode("ascii"))

    return {
        "fixture": str(out_path.relative_to(EXP)),
        "sha256": digest.hexdigest(),
        "denominators_covered": MAX_N,
        "quotient_representatives": list(QUOTIENTS),
        "deterministic_random_cases": RANDOM_CASES,
        "records": len(cases),
        "unique_numerator_denominator_cases": len(seen),
        "repeated_numeric_cases": repeated,
        "all_cases_valid_bound": True,
        "rounding": "q + (2*r > N or (2*r == N and q is odd))",
    }


def fixture_inventory() -> dict[str, dict[str, int | str]]:
    verification = ROOT / "HW" / "verification"
    graph = verification / "tiny_absolute_graph"
    layers = verification / "tiny_absolute_layers"
    pools = verification / "tiny_absolute_pool"
    metadata = json.loads((graph / "metadata.json").read_text())
    inventory: dict[str, dict[str, int | str]] = {}
    datasets = ("directed", "random", "sample_0", "sample_1", "sample_2")
    for name in datasets:
        if name in ("directed", "random"):
            samples = [s for s in metadata["samples"] if s["name"].startswith(name + "_")]
        else:
            samples = [json.loads((graph / name / "metadata.json").read_text())]
        events = sum(int(s["events"]) for s in samples)
        event_path = graph / name / "events.mem"
        conv4_path = layers / name / "conv4.mem"
        pool_path = pools / name / "pooled.mem"
        event_lines = sum(1 for _ in event_path.open(encoding="ascii"))
        conv4_lines = sum(1 for _ in conv4_path.open(encoding="ascii"))
        pool_lines = sum(1 for _ in pool_path.open(encoding="ascii"))
        if (event_lines, conv4_lines, pool_lines) != (events, events, len(samples)):
            raise AssertionError((name, events, len(samples), event_lines, conv4_lines, pool_lines))
        inventory[name] = {
            "events": events,
            "samples": len(samples),
            "event_words": event_lines,
            "conv4_words": conv4_lines,
            "pooled_reference_vectors": pool_lines,
        }
    if sum(int(v["events"]) for v in inventory.values()) != 35_786:
        raise AssertionError(inventory)
    if sum(int(v["samples"]) for v in inventory.values()) != 28:
        raise AssertionError(inventory)
    return inventory


def main() -> None:
    report = {"divider": build_divider_cases(), "pool_fixture_inventory": fixture_inventory()}
    out = EXP / "fixtures" / "verification_fixture_manifest.json"
    out.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
