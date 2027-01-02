"""Read saved Vivado reports and emit new compact evidence without overwrites."""
import csv
import hashlib
import json
import re
import sys
from collections import Counter
from pathlib import Path

here = Path(__file__).resolve().parent
experiments = here.parents[1]
runs = here/'runs'
baselines = [
    ('2', 'tiny_absolute_bram_integrated', 'recovery_20261228_210512',274,'synth_resource_usage.txt'),
    ('3A','tiny_absolute_pipelined_integrated','run_20261229_164807',283,'resource_usage.txt'),
    ('3B','tiny_absolute_pipelined_pool_integrated','run_20270101_01',274,'synthesis_session/resource_usage.txt')]


def write_csv(path, rows):
    with path.open('x') as out:
        writer = csv.DictWriter(out, fieldnames=list(rows[0]), lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)


def match(text, pattern):
    m = re.search(pattern,text)
    if not m:
        raise ValueError(pattern)
    return m[1]


def path_metrics(file):
    text=file.read_text()
    if not re.search(r'Slack \((?:MET|VIOLATED)\)',text):
        return {}
    data,logic,route=re.search(r'Data Path Delay:\s+([\d.]+)ns\s+\(logic ([\d.]+)ns .*?route ([\d.]+)ns',text).groups()
    return dict(start=match(text,r'Source:\s+(\S+)'),end=match(text,r'Destination:\s+(\S+)'),
                slack_ns=float(match(text,r'Slack \(\w+\)\s*:\s+([-\d.]+)ns')),
                data_ns=float(data),logic_ns=float(logic),route_ns=float(route),
                levels=int(match(text,r'Logic Levels:\s+(\d+)')),
                cells=match(text,r'Logic Levels: +\d+ *(.*)').strip())


def stats(phase, directory, seconds, timefile):
    current=phase=='3C'
    timing=directory/('summary_max.rpt' if current else 'setup_timing_summary.rpt')
    hold=directory/('summary_min.rpt' if current else 'hold_timing_summary_preroute.rpt')
    util=(directory/('utilization_from_checkpoint.rpt' if phase=='2' else 'utilization.rpt')).read_text()
    def count(label):
        return int(match(util,r'\| +'+re.escape(label)+r' +\| +(\d+)'))
    def values(f,field):
        return match(f.read_text(),field+r'\(ns\).*\n.*\n([^\n]+)').split()
    w,t,n,total,pulse,*_=values(timing,'WNS')
    h,th,nh,htotal,*_=values(hold,'WHS')
    p=path_metrics(timing)
    assert p['slack_ns']==float(w)
    return dict(lut=count('CLB LUTs*'),logic_lut=count('LUT as Logic'),lutram=count('LUT as Distributed RAM'),
                ff=count('CLB Registers'),carry8=count('CARRY8'),ramb36=count('RAMB36E2 only'),
                ramb18=count('RAMB18E2 only'),bram36_eq=count('RAMB36E2 only')+count('RAMB18E2 only')/2,
                uram=count('URAM'),dsp=count('DSP48E2 only'),wns_ns=float(w),tns_ns=float(t),
                failing=int(n),timed=int(total),whs_ns=float(h),ths_ns=float(th),hold_failing=int(nh),
                hold_timed=int(htotal),pulse_width_slack_ns=float(pulse),
                data_ns=p['data_ns'],logic_ns=p['logic_ns'],route_ns=p['route_ns'],levels=p['levels'],
                synth_seconds=seconds,peak_rss_kib=int(match(timefile.read_text(),r'Maximum resident set size .*?: (\d+)')))


def history():
    result={}
    for phase,folder,run,seconds,timefile in baselines:
        d=experiments/folder/'results/synthesis'/run
        result[phase]=stats(phase,d,seconds,d/timefile)
    return result


def main():
    synth,report,scope=[runs/name for name in sys.argv[1:4]]
    out=here/sys.argv[4]
    metrics=history()
    log=(synth/'vivado.log').read_text()
    assert log.count('is read successfully')==4
    for name in (here/'weights.list').read_text().splitlines():
        assert name+"' is read successfully" in log
    metrics['3C']=stats('3C',report,int(match(log,r'SYNTH_SECONDS=(\d+)')),synth/'usage.txt')
    new=metrics['3C']
    estimates=dict(lut=29193,ff=14489,bram36_eq=14.5,dsp=50)
    table=[]
    for key,val in new.items():
        old=metrics['3B'][key]
        table.append(dict(metric=key,**{k:m[key] for k,m in metrics.items()},delta=round(val-old,6),
                          delta_pct=round(100*(val-old)/old,5) if old>0 else None,
                          estimate=estimates.get(key),vs_estimate=val-estimates[key] if key in estimates else None))
    scopes=[]
    for f in sorted((scope/'paths').glob('*.rpt')):
        path=path_metrics(f)
        if path:
            scopes.append(dict(scope=f.stem,**path,report=str(f.relative_to(here))))
    counts=Counter()
    with (report/'violations.tsv').open() as stream:
        for row in csv.DictReader(stream,delimiter='\t'):
            counts[row['end'].rsplit('/',1)[0].split('/')[0]]+=1
    assert sum(counts.values())==new['failing']
    sessions=[]
    for d in (synth,report,scope):
        with (d/'memory.csv').open() as stream:
            samples=list(csv.DictReader(stream))
        row={'session':d.name}
        for key in list(samples[0])[2:]:
            series=[int(x[key]) for x in samples]
            row[key]=series[-1]-series[0] if key.startswith('pswp') else max(series)
        row['gnu_peak_rss_kib']=int(match((d/'usage.txt').read_text(),r'Maximum resident set size .*?: (\d+)'))
        row['start'],end=(d/'status.txt').read_text().splitlines()
        row['end'],row['exit_status']=end.split()
        assert row['exit_status']=='0'
        sessions.append(row)
    design=synth/'accelerator_c5.dcp'
    m=metrics['3B']
    evidence=dict(stage='pre-route standalone OOC of integrated accelerator_c5',comparison=table,
                  setup_pass=new['wns_ns']>=0 and new['tns_ns']==0 and new['failing']==0,
                  tns_magnitude_reduction_pct=100*(1-abs(new['tns_ns']/m['tns_ns'])),
                  setup=path_metrics(report/'worst_max.rpt'),hold=path_metrics(report/'worst_min.rpt'),
                  failing_by_destination=counts,telemetry=sessions,
                  checkpoint=dict(path=str(design.relative_to(here)),bytes=design.stat().st_size,
                                  sha256=hashlib.sha256(design.read_bytes()).hexdigest()))
    out.mkdir()
    write_csv(out/'comparison.csv',table)
    write_csv(out/'scopes.csv',scopes)
    write_csv(out/'telemetry.csv',sessions)
    (out/'comparison.json').write_text(json.dumps(evidence,indent=2)+'\n')
    print(new,counts,len(scopes))


if __name__=='__main__':
    main()
