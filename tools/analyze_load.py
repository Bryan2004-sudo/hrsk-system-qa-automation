"""Correlate client observations with server processing; diagnostic only."""
import argparse,csv,json,re,statistics
from collections import defaultdict
from .local import REPORTS
PAT=re.compile(r'hrsk_timing id=([0-9a-f]{32}) method=\S+ path=\S+ status=(\d+) duration_us=(\d+)')

def main():
    p=argparse.ArgumentParser();p.add_argument('--users',type=int,choices=[5,25,50,100],required=True);p.add_argument('--repeat',type=int,default=1,choices=range(1,10));p.add_argument('--container',action='store_true');a=p.parse_args()
    pre=REPORTS/f'load-{a.users}-r{a.repeat}'
    if a.container: pre=REPORTS/f'container-load-{a.users}-r{a.repeat}'
    server=defaultdict(list)
    for line in pre.with_name(pre.name+'-server.log').read_text(encoding='utf-8').splitlines():
        m=PAT.search(line)
        if m: server[m[1]].append((int(m[2]),int(m[3])/1000))
    pdo={}
    for line in pre.with_name(pre.name+'-server.log').read_text(encoding='utf-8').splitlines():
        m=re.search(r'hrsk_pdo id=([a-f0-9]{32}) php_ms=([0-9.]+) connect_ms=([0-9.]+) query_ms=([0-9.]+) query_count=(\d+)',line)
        if m: pdo[m[1]]=m.groups()[1:]
    rows=[]; matched=0
    for line in pre.with_name(pre.name+'-requests.jsonl').read_text(encoding='utf-8').splitlines():
        r=json.loads(line); matches=server[r['request_id']]; s=matches[0] if len(matches)==1 else None
        if s: matched+=1
        rows.append({'utc':r['utc'],'name':r['name'],'request_id':r['request_id'],'client_ms':r['response_time_ms'],'client_status':r['status'],'error_type':r['error_type'],'server_status':s[0] if s else '', 'server_ms':s[1] if s else '', 'client_minus_server_ms':round(r['response_time_ms']-s[1],3) if s else '', 'server_matches':len(matches),'php_ms':pdo.get(r['request_id'],['']*4)[0],'pdo_connect_ms':pdo.get(r['request_id'],['']*4)[1],'pdo_query_ms':pdo.get(r['request_id'],['']*4)[2],'pdo_query_count':pdo.get(r['request_id'],['']*4)[3]})
    out=pre.with_name(pre.name+'-correlation.csv')
    if out.exists(): raise SystemExit('Correlation already exists; preserve it.')
    if not rows: raise SystemExit('No requests to correlate')
    with out.open('w',encoding='utf-8',newline='') as f:
        w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)
    print(json.dumps({'requests':len(rows),'matched_server_records':matched,'unmatched_or_ambiguous':len(rows)-matched,'slow_client_requests_over_1000ms':sum(r['client_ms']>1000 for r in rows),'note':'Client minus Apache duration is diagnostic, not a precise network latency measurement; missing server record is not proof request never arrived.'},indent=2))
if __name__=='__main__': main()
