#!/usr/bin/env python3
"""Sample aggregate memory for one Vivado batch process tree from /proc."""
from __future__ import annotations

import sys
import time
from pathlib import Path


def process_table() -> dict[int, tuple[int, str]]:
    table: dict[int, tuple[int, str]] = {}
    for path in Path('/proc').glob('[0-9]*'):
        try:
            fields = (path / 'stat').read_text().rsplit(')', 1)[1].split()
            table[int(path.name)] = (int(fields[1]), (path / 'comm').read_text().strip())
        except (OSError, ValueError, IndexError):
            continue
    return table


def descendants(root: int, table: dict[int, tuple[int, str]]) -> list[int]:
    found = {root}
    changed = True
    while changed:
        changed = False
        for pid, (parent, _) in table.items():
            if parent in found and pid not in found:
                found.add(pid)
                changed = True
    return sorted(found)


def values(pid: int) -> tuple[int, int, int]:
    status = Path(f'/proc/{pid}/status').read_text()
    data = {}
    for line in status.splitlines():
        if line.startswith(('VmSize:', 'VmRSS:')):
            key, value, *_ = line.split()
            data[key[:-1]] = int(value)
    pss = 0
    try:
        for line in Path(f'/proc/{pid}/smaps_rollup').read_text().splitlines():
            if line.startswith('Pss:'):
                pss = int(line.split()[1])
                break
    except OSError:
        pass
    return data.get('VmSize', 0), data.get('VmRSS', 0), pss


def meminfo_kb(name: str) -> int:
    for line in Path('/proc/meminfo').read_text().splitlines():
        if line.startswith(name + ':'):
            return int(line.split()[1])
    return 0


def main() -> int:
    if len(sys.argv) != 3:
        print('usage: monitor_vivado_memory.py <root-pid> <telemetry.tsv>', file=sys.stderr)
        return 2
    root = int(sys.argv[1])
    output = Path(sys.argv[2])
    start = time.monotonic()
    peaks = [0, 0, 0]
    rows = 0
    with output.open('w', encoding='ascii') as stream:
        stream.write('elapsed_s\tprocesses\tagg_vms_kb\tagg_rss_kb\tagg_pss_kb\tMemAvailable_kb\tSwapFree_kb\n')
        while True:
            table = process_table()
            pids = descendants(root, table) if root in table else []
            totals = [0, 0, 0]
            for pid in pids:
                try:
                    current = values(pid)
                except (OSError, ValueError):
                    continue
                totals = [a + b for a, b in zip(totals, current)]
            peaks = [max(a, b) for a, b in zip(peaks, totals)]
            elapsed = time.monotonic() - start
            stream.write(f'{elapsed:.1f}\t{len(pids)}\t{totals[0]}\t{totals[1]}\t{totals[2]}\t{meminfo_kb("MemAvailable")}\t{meminfo_kb("SwapFree")}\n')
            stream.flush()
            rows += 1
            if not pids and elapsed > 1.0:
                break
            time.sleep(1)
        stream.write(f'PEAK_KB\t\t{peaks[0]}\t{peaks[1]}\t{peaks[2]}\n')
    print(f'telemetry_samples={rows} peak_aggregate_vms_kib={peaks[0]} peak_aggregate_rss_kib={peaks[1]} peak_aggregate_pss_kib={peaks[2]}')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
