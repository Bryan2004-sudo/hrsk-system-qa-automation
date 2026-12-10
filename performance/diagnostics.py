"""Synchronous report export after Locust stops; no background CSV writer."""
import csv
import json
import os
import re
from datetime import datetime, timezone
from pathlib import Path
from locust import events

records=[]

def utc(): return datetime.now(timezone.utc).isoformat()

def safe_error(error):
    if error is None: return ''
    text=str(error)
    text=re.sub(r'(?i)(bearer\s+)[a-z0-9._-]+',r'\1[redacted]',text)
    text=re.sub(r'(?i)(token|password|authorization)=\S+',r'\1=[redacted]',text)
    return text[:1000]

@events.request.add_listener
def record(request_type,name,response_time,response=None,exception=None,context=None,**kwargs):
    # No request/response bodies, headers, credentials or session tokens.
    records.append({'utc':utc(),'name':name,'method':request_type,'response_time_ms':round(response_time,3),
                    'status':getattr(response,'status_code',None),'error_type':type(exception).__name__ if exception else '',
                    'error':safe_error(exception),'request_id':(context or {}).get('qa_request_id','')})

@events.quitting.add_listener
def export(environment,**kwargs):
    prefix=Path(os.environ['HRSK_LOAD_PREFIX'])
    stats=environment.stats
    with Path(str(prefix)+'_stats.csv').open('w',encoding='utf-8',newline='') as f:
        w=csv.writer(f); w.writerow(['Type','Name','Request Count','Failure Count','50%','95%','99%','Requests/s'])
        for s in [*stats.entries.values(),stats.total]:
            w.writerow([s.method or '',s.name,s.num_requests,s.num_failures,*[s.get_response_time_percentile(p) or 0 for p in (.5,.95,.99)],s.total_rps])
    with Path(str(prefix)+'-requests.jsonl').open('w',encoding='utf-8') as f:
        for r in records: f.write(json.dumps(r)+'\n')
    with Path(str(prefix)+'_failures.csv').open('w',encoding='utf-8',newline='') as f:
        w=csv.DictWriter(f,fieldnames=['utc','name','method','response_time_ms','status','error_type','error','request_id']); w.writeheader()
        w.writerows(r for r in records if r['error_type'])
    # Explicit completion marker written only after all files are closed.
    Path(str(prefix)+'-export.json').write_text(json.dumps({'requests':len(records),'failures':sum(bool(r['error_type']) for r in records),'runner_exceptions':len(environment.runner.exceptions)},indent=2),encoding='utf-8')
