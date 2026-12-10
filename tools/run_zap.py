"""Run only the committed passive plan against the Final QA Compose service."""
import json
import subprocess
from .local import ROOT, REPORTS, COMPOSE, command, verify

def main():
    verify()
    for f in REPORTS.glob('zap-*'):
        if f.is_file(): raise SystemExit('Archive previous ZAP artifacts before rerunning.')
    args=COMPOSE+['--profile','zap','run','--rm','--no-deps','zap']
    print('Running local unauthenticated passive ZAP plan. See reports/zap-console.txt.',flush=True)
    with (REPORTS/'zap-console.txt').open('w',encoding='utf-8') as log:
        r=subprocess.run(args,cwd=ROOT,stdout=log,stderr=subprocess.STDOUT,timeout=900)
    data={'exit_code':r.returncode,'scope':'12 GET + 1 OPTIONS; passive unauthenticated only','reports_present':all((REPORTS/('zap-passive.'+x)).is_file() for x in ['html','json'])}
    try:
        raw=json.loads((REPORTS/'zap-passive.json').read_text(encoding='utf-8-sig'))
        data['alert_groups_by_risk']={}
        for site in raw.get('site',[]):
            for alert in site.get('alerts',[]):
                key=str(alert.get('riskcode','unknown')); data['alert_groups_by_risk'][key]=data['alert_groups_by_risk'].get(key,0)+1
    except (OSError,ValueError,TypeError): data['reports_present']=False
    (REPORTS/'zap-summary.json').write_text(json.dumps(data,indent=2),encoding='utf-8'); print(json.dumps(data,indent=2))
    return 0 if data['reports_present'] and r.returncode==0 else 1
if __name__=='__main__': raise SystemExit(main())
