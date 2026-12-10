"""Summarize distinct recorded repeats; never average percentiles across runs."""
import csv,json
from .local import REPORTS

def main():
    rows=[]
    for p in sorted(REPORTS.glob('*load-*-r*-summary.json')):
        d=json.loads(p.read_text(encoding='utf-8'))
        rows.append({k:d.get(k) for k in ('client_location','users','repeat','requests','failures','failure_pct','p50_ms','p95_ms','p99_ms','requests_per_second','numeric_gate_passed','execution_gate_passed','gate_passed')} | {'execution_issues':'; '.join(d.get('execution_issues',[]))})
    if not rows: raise SystemExit('No load summaries found')
    rows.sort(key=lambda r:(r['users'],r['repeat']))
    out=REPORTS/'load-comparison.csv'
    if out.exists(): raise SystemExit('Archive previous comparison first (never overwrite evidence).')
    with out.open('w',encoding='utf-8',newline='') as f:
        w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)
    print(json.dumps(rows,indent=2))
if __name__=='__main__':main()
