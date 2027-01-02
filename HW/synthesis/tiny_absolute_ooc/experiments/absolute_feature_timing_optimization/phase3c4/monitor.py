import datetime
import pathlib
import subprocess
import sys
import time

proc = pathlib.Path('/proc')
with open('status.txt', 'x') as status, open('memory.csv', 'x') as log:
    print(datetime.datetime.now().astimezone().isoformat(), file=status, flush=True)
    print('seconds,processes,max_rss_kib,tree_rss_kib,tree_pss_kib,tree_swap_kib,pswpin,pswpout', file=log)
    start = time.monotonic()
    child = subprocess.Popen(sys.argv[1:])
    while child.poll() is None:
        pending = [str(child.pid)]
        values = []
        for pid in pending:
            folder = proc / pid
            try:
                for task in (folder / 'task').iterdir():
                    pending.extend((task / 'children').read_text().split())
                fields = dict((s[0], int(s[1])) for s in map(str.split, (folder / 'smaps_rollup').read_text().splitlines()) if s[0] in ('Rss:', 'Pss:', 'Swap:'))
                values.append([fields[k] for k in ('Rss:', 'Pss:', 'Swap:')])
            except (OSError, KeyError):
                continue
        swap = [s.split()[1] for s in (proc / 'vmstat').read_text().splitlines() if s.startswith('pswp')]
        if values:
            print(round(time.monotonic()-start, 3), len(values), max(v[0] for v in values),
                  *map(sum, zip(*values)), *swap, sep=',', file=log, flush=True)
        time.sleep(0.5)
    print(datetime.datetime.now().astimezone().isoformat(), child.returncode, file=status)
    sys.exit(child.returncode)
