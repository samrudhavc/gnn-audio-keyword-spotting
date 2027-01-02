"""Extract paths and telemetry from the preserved Phase 3C.4 sessions."""
import csv
import json
import re
from pathlib import Path

root = Path(__file__).resolve().parent
runs = root / 'runs'
report = runs / 'report_20270102_174105'
pins = runs / 'pins_20270102_174236'


def save(name, rows):
    with (root / (name+'.csv')).open('x') as out:
        writer = csv.DictWriter(out, fieldnames=list(rows[0]), lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)


paths = []
for file in sorted((report/'scopes').glob('*.rpt')) + sorted(pins.glob('*.rpt')):
    s = file.read_text()
    if 'Slack (MET)' not in s and 'Slack (VIOLATED)' not in s:
        continue
    def field(pattern):
        return re.search(pattern, s).group(1)
    paths.append(dict(scope=file.stem, start=field(r'Source:\s+(\S+)'),
                      end=field(r'Destination:\s+(\S+)'),
                      slack_ns=field(r'Slack .*?:\s+([-.\d]+)ns'),
                      data_ns=field(r'Data Path Delay:\s+([.\d]+)ns'),
                      logic_ns=field(r'logic ([.\d]+)ns'), route_ns=field(r'route ([.\d]+)ns'),
                      levels=field(r'Logic Levels:\s+(\d+)'),
                      cells=field(r'Logic Levels: +\d+ *(.*)'),
                      report=str(file.relative_to(root))))
save('paths', paths)
telemetry = []
for file in sorted(runs.glob('*/memory.csv')):
    with file.open() as stream:
        samples = list(csv.DictReader(stream))
    row = dict(run=file.parent.name)
    for k in list(samples[0])[2:]:
        seq = [int(x[k]) for x in samples]
        row[k] = seq[-1]-seq[0] if k.startswith('pswp') else max(seq)
    telemetry.append(row)
save('telemetry', telemetry)
metrics = [
    ('LUT',1568,380),('logic_LUT',1568,380),('LUTRAM',0,0),('FF',861,1102),
    ('CARRY8',None,47),('DSP48E2',2,9),('RAMB18E2',0,0),('RAMB36E2',0,0),('URAM',0,0),
    ('WNS_ns',-8.131,6.025),('TNS_ns',-53.357,0),('setup_failing',13,0),
    ('setup_endpoints',1365,2313),('WHS_ns',None,0.058),('THS_ns',None,0),
    ('hold_failing',None,0),('hold_endpoints',None,2313),
    ('data_ns',17.812,3.657),('logic_ns',3.147,2.105),('route_ns',14.665,1.552),
    ('levels',77,12),('synth_seconds',82,39),('peak_RSS_KiB',3814360,3373392),
    ('latency_cycles',24,29),('interval_cycles',25,30),
    ('unconstrained_internal',0,0),('missing_input_delay',390,390),('missing_output_delay',422,422)]
rows = [dict(metric=k, baseline=b, optimized=v, delta=None if b is None else round(v-b,3),
             percent_change=round((v-b)*100/b,2) if b and b>0 else None)
        for k,b,v in metrics]
save('comparison',rows)
with (root/'comparison.json').open('x') as out:
    json.dump(dict(metrics=rows, tns_magnitude_reduction_percent=100, phase='3C.4',
                   checkpoint_sha256='71287c10ba72248fbd90ae0f65523577ca742fb38ba5eaa8d4353c6f51532893',
                   stage='standalone OOC synthesis, pre-route', setup_target_met=True), out, indent=2)
    out.write('\n')
