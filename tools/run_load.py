"""Guarded local read-only load test; independent numeric and execution gates."""
import argparse
import csv
import json
import math
import os
import re
import subprocess
import sys
import threading
import time
from datetime import datetime, timezone
from pathlib import Path
from .local import ACTORS, COMPOSE, ROOT, REPORTS, command, login, logout, session, verify

TIERS={5:(2,60),25:(5,120),50:(5,120),100:(5,180)}
EXPECTED={'student / get_assignments.php','student / get_student_grades.php','parent / get_parent_child_data.php','teacher / get_teacher_students.php','admin / get_admin_stats.php'}
BAD_LOG=re.compile(r'Traceback \(most recent call last\)|Unhandled exception|\bCRITICAL\b|I/O operation on closed file|\bERROR/locust',re.I)

def utc(): return datetime.now(timezone.utc).isoformat()

def evaluate(stats):
    with stats.open(encoding='utf-8-sig',newline='') as f: rows=list(csv.DictReader(f))
    total=next(r for r in rows if r['Name']=='Aggregated')
    n=int(total['Request Count']); failed=int(total['Failure Count'])
    if n<=0 or not 0<=failed<=n: raise ValueError('Invalid request totals')
    endpoints=[r for r in rows if r['Name']!='Aggregated']
    observed={r['Name'] for r in endpoints if int(r['Request Count'])>0}
    if sum(int(r['Request Count']) for r in endpoints)!=n or sum(int(r['Failure Count']) for r in endpoints)!=failed: raise ValueError('Endpoint totals do not reconcile')
    result={'requests':n,'failures':failed,'failure_pct':100*failed/n,'p50_ms':float(total['50%']),'p95_ms':float(total['95%']),'p99_ms':float(total['99%']),'requests_per_second':float(total['Requests/s']),'endpoints_observed':len(observed)}
    if not all(math.isfinite(result[k]) and result[k]>=0 for k in ('p50_ms','p95_ms','p99_ms','requests_per_second')): raise ValueError('Invalid metrics')
    result['numeric_gate_passed']=observed==EXPECTED and result['failure_pct']<=1 and result['p95_ms']<=1000 and result['p99_ms']<=2000
    result['endpoint_metrics']=[{'name':r['Name'],'requests':int(r['Request Count']),'failures':int(r['Failure Count']),'p95_ms':float(r['95%']),'p99_ms':float(r['99%'])} for r in endpoints]
    return result

def inspect_export(prefix,result,log,returncode):
    marker=json.loads(Path(str(prefix)+'-export.json').read_text(encoding='utf-8'))
    records=[json.loads(line) for line in Path(str(prefix)+'-requests.jsonl').read_text(encoding='utf-8').splitlines()]
    failure_count=sum(bool(r['error_type']) for r in records)
    ids=[r['request_id'] for r in records]
    issues=[]
    if marker['requests']!=result['requests'] or len(records)!=result['requests'] or marker['failures']!=result['failures'] or failure_count!=result['failures']: issues.append('Request/export counts do not reconcile')
    if not all(ids) or len(set(ids))!=len(ids): issues.append('Missing or duplicate request correlation IDs')
    if marker['runner_exceptions']: issues.append('Locust user exceptions')
    if BAD_LOG.search(log): issues.append('Internal exception/error in Locust console')
    # Explicit code 2 denotes recorded request failures; numeric gate separately allows <=1%.
    if returncode not in (0,2) or (returncode==2 and not result['failures']) or (returncode==0 and result['failures']): issues.append('Unexpected Locust exit code')
    if not Path(str(prefix)+'.html').is_file() or not Path(str(prefix)+'_failures.csv').is_file(): issues.append('Missing reports')
    return issues

def sample_resources(stop,path,ids):
    import psutil
    psutil.cpu_percent(None)
    with path.open('w',encoding='utf-8') as f:
        while not stop.is_set():
            entry={'utc':utc(),'host_cpu_pct':psutil.cpu_percent(None),'host_memory_pct':psutil.virtual_memory().percent}
            try:
                r=command(['docker','stats','--no-stream','--format','{{json .}}',*ids],timeout=12)
                entry['containers']=[json.loads(x) for x in r.stdout.splitlines() if x.strip()]
                if len(entry['containers'])!=len(ids): entry['error']='Missing container samples'
            except Exception as exc: entry['error']=type(exc).__name__+': '+str(exc)[:300]
            f.write(json.dumps(entry)+'\n'); f.flush(); stop.wait(5)

def main():
    parser=argparse.ArgumentParser(); parser.add_argument('--users',type=int,choices=TIERS,required=True); parser.add_argument('--repeat',type=int,default=1,choices=range(1,10)); parser.add_argument('--container',action='store_true'); a=parser.parse_args()
    verify(); rate,seconds=TIERS[a.users]; prefix=REPORTS/f'load-{a.users}-r{a.repeat}'
    if a.container: prefix=REPORTS/f'container-load-{a.users}-r{a.repeat}'
    if any(p.name.startswith(prefix.name+sep) for p in REPORTS.iterdir() for sep in ('-','_','.')): raise SystemExit('Existing run artifacts; choose another --repeat number.')
    tokens={}; env={k:v for k,v in os.environ.items() if not k.startswith(('LOCUST_','HRSK_LOAD_'))}
    env['HRSK_FINAL_LOAD']='1'; env['HRSK_LOAD_PREFIX']=str(prefix)
    env['PYTHONPATH']=str(ROOT)+os.pathsep+env.get('PYTHONPATH','')
    with session() as s:
        try:
            for role,email in ACTORS.items(): tokens[role]=login(s,email)
            env.update({'HRSK_LOAD_'+role.upper():token for role,token in tokens.items()})
            ids=command(COMPOSE+['ps','-q','api','db']).stdout.split()
            if len(ids)!=2: raise RuntimeError('Expected two local containers')
            start=utc(); stop=threading.Event(); monitor=threading.Thread(target=sample_resources,args=(stop,Path(str(prefix)+'-resources.jsonl'),ids),daemon=True); monitor.start()
            args=[sys.executable,'-m','locust','-f',str(ROOT/'performance'/'locustfile.py'),'--host','http://127.0.0.1:8085','--headless','-u',str(a.users),'-r',str(rate),'-t',f'{seconds}s','--html',str(prefix)+'.html','--exit-code-on-error','2','--stop-timeout','12','--only-summary']
            if a.container:
                env['HRSK_LOAD_HOST']='http://api'; env['HRSK_LOAD_PREFIX']='/reports/'+prefix.name
                passthrough=[]
                for key in ('HRSK_LOAD_HOST','HRSK_LOAD_PREFIX','HRSK_FINAL_LOAD',*('HRSK_LOAD_'+role.upper() for role in tokens)): passthrough+=['-e',key]
                args=COMPOSE+['--profile','load','run','--rm','--no-deps',*passthrough,'load','-f','/work/performance/locustfile.py','--host','http://api','--headless','-u',str(a.users),'-r',str(rate),'-t',f'{seconds}s','--html','/reports/'+prefix.name+'.html','--exit-code-on-error','2','--stop-timeout','12','--only-summary']
            print(f'Local tier {a.users} users, repeat {a.repeat}, {seconds}s; logs in reports.',flush=True)
            logpath=Path(str(prefix)+'-console.txt'); rc=None; execution_error=None
            try:
                with logpath.open('w',encoding='utf-8') as log: rc=subprocess.run(args,cwd=ROOT,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=seconds+120).returncode
            except (OSError,subprocess.TimeoutExpired) as exc: execution_error=type(exc).__name__
            finally: stop.set(); monitor.join(timeout=20)
            try:
                log=command(COMPOSE+['logs','--no-color','--timestamps','--since',start,'api','db'],timeout=60)
                Path(str(prefix)+'-server.log').write_text(log.stdout,encoding='utf-8')
            except Exception as exc: execution_error='Server logs unavailable: '+type(exc).__name__
            try:
                result=evaluate(Path(str(prefix)+'_stats.csv'))
                issues=inspect_export(prefix,result,logpath.read_text(encoding='utf-8',errors='replace'),rc)
            except (OSError,ValueError,KeyError,TypeError,StopIteration) as exc: result={'numeric_gate_passed':False}; issues=['Report validation failed: '+str(exc)]
            if execution_error: issues.append(execution_error)
            try:
                samples=[json.loads(line) for line in Path(str(prefix)+'-resources.jsonl').read_text(encoding='utf-8').splitlines()]
                if monitor.is_alive() or len(samples)<2 or any(x.get('error') for x in samples): issues.append('Incomplete resource monitoring')
            except (OSError,ValueError): issues.append('Missing resource monitoring')
            result.update({'users':a.users,'repeat':a.repeat,'client_location':'container' if a.container else 'host','duration_seconds':seconds,'spawn_rate':rate,'locust_exit_code':rc,'execution_issues':issues,'execution_gate_passed':not issues,'scope':'read-only; four shared synthetic sessions; ramp included; no login timing; bounded graceful shutdown','gate_passed':result['numeric_gate_passed'] and not issues})
            Path(str(prefix)+'-summary.json').write_text(json.dumps(result,indent=2),encoding='utf-8'); print(json.dumps(result,indent=2)); return 0 if result['gate_passed'] else 1
        finally:
            for token in tokens.values():
                try:
                    if not logout(s,token): print('Warning: session cleanup unsuccessful; expires within one hour.',file=sys.stderr)
                except Exception: print('Warning: session cleanup unavailable; expires within one hour.',file=sys.stderr)
if __name__=='__main__': raise SystemExit(main())
