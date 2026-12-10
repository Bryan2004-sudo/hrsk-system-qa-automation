"""One sequential, local-only QA run. Failed gates never become passes. No production data."""
import argparse, json, os, shutil, subprocess, sys, time, zipfile
from datetime import datetime, timezone
from pathlib import Path
from .local import ROOT, REPORTS, COMPOSE, verify

PY=sys.executable
STAMP=datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ')

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--ci',action='store_true',help='Use Linux Flutter integration test on hosted runner; no load/security scanners in fast CI')
    args=parser.parse_args()
    if REPORTS.exists() and any(REPORTS.iterdir()):
        archive=ROOT/'reports-archive'/STAMP
        archive.parent.mkdir(exist_ok=True)
        if archive.exists(): raise SystemExit('Archive already exists. Existing reports untouched.')
        REPORTS.rename(archive)
    REPORTS.mkdir(exist_ok=True)
    results={}
    def save():
        (REPORTS/'run-summary.json').write_text(json.dumps({'utc':STAMP,'mode':'ci' if args.ci else 'full','stages':results,'production_release':'NOT APPROVED: requires explicit risk review, live Google and untested UI workflows'},indent=2),encoding='utf-8')
    def stage(name, cmd, cwd=ROOT, timeout=1800):
        print('\n=== '+name+' ===',flush=True)
        t=time.monotonic(); log=REPORTS/f'stage-{name}.txt'
        try:
            with log.open('w',encoding='utf-8') as f:
                # Windows Flutter uses a .bat launcher. Only fixed trusted command arguments are used.
                if os.name=='nt' and str(cmd[0]).lower().endswith(('.bat','.cmd')): cmd=['cmd.exe','/d','/c',*cmd]
                rc=subprocess.run(cmd,cwd=cwd,stdout=f,stderr=subprocess.STDOUT,timeout=timeout).returncode
            state='PASS' if rc==0 else 'FAIL_OR_ERROR'
        except (OSError,subprocess.TimeoutExpired) as exc:
            rc=None; state='BLOCKED_OR_TIMEOUT'
            with log.open('a',encoding='utf-8') as f: f.write('\n'+str(exc))
        results[name]={'state':state,'exit_code':rc,'seconds':round(time.monotonic()-t,2),'log':log.name};save();print(name+': '+state,flush=True)
        return rc==0
    def blocked(name,reason):
        results[name]={'state':'BLOCKED','reason':reason};save();print(name+': '+reason,flush=True)
    def module(name,mod,*extra,timeout=1800):return stage(name,[PY,'-m',mod,*extra],timeout=timeout)
    build=stage('pull-db',COMPOSE+['pull','db'])
    build=stage('build-api',COMPOSE+['build','--pull','api']) and build
    if build: build=stage('start-api',COMPOSE+['up','-d','--wait','db','api'])
    if build: build=module('preflight','tools.preflight')
    module('offline-framework','pytest','checks','-q','--junitxml=reports/framework.xml')
    if build:
        module('api-regression','pytest','--run-final','--allow-outage','-v','--html=reports/final-regression.html','--self-contained-html','--junitxml=reports/final-regression.xml')
        if not args.ci:
            # Each scan is independent. Preserve evidence even if a security gate fails.
            module('zap','tools.run_zap')
            try:
                z=json.loads((REPORTS/'zap-summary.json').read_text())
                if z.get('alert_groups_by_risk'): results['zap']['state']='REVIEW_ALERTS';save()
            except (OSError,ValueError): pass
            module('trivy','tools.run_trivy',timeout=3600)
            module('dependency-audits','tools.run_audits')
            # 5-user host and container diagnostics even if one mode fails; no escalation after failure.
            container_ready=stage('build-load-client',COMPOSE+['--profile','load','build','--pull','load'])
            for container in (False,True):
                if container and not container_ready:blocked('container-load','Load image build failed');continue
                label='container' if container else 'host';flag=['--container'] if container else []
                proceed=True
                for users in ([5] if container else [5,25,50,100]):
                    if not proceed:blocked(f'{label}-load-{users}','Earlier tier failed; escalation stopped');continue
                    tier_ok=True
                    for repeat in (1,2):
                        opts=['--users',str(users),'--repeat',str(repeat),*flag]
                        ok=module(f'{label}-load-{users}-r{repeat}','tools.run_load',*opts)
                        prefix=('container-' if container else '')+f'load-{users}-r{repeat}'
                        if (REPORTS/(prefix+'-requests.jsonl')).exists():module(f'{label}-correlation-{users}-r{repeat}','tools.analyze_load',*opts)
                        else:blocked(f'{label}-correlation-{users}-r{repeat}','No request export')
                        tier_ok=tier_ok and ok
                    proceed=tier_ok
            if list(REPORTS.glob('*load-*-r*-summary.json')):module('load-comparison','tools.compare_load')
        else:
            for n in ('zap','trivy','dependency-audits','performance'):blocked(n,'Extended checks run via local full workflow, not fast CI')
    else:
        for n in ('api-regression','zap','trivy','dependency-audits','performance'):blocked(n,'API preflight/build failed')
    flutter=shutil.which('flutter'); app=ROOT/'flutter_app'
    if flutter:
        stage('flutter-version',[flutter,'--version'],app)
        if stage('flutter-pub-get',[flutter,'pub','get'],app):
            stage('flutter-analyze',[flutter,'analyze','--no-fatal-infos','--no-fatal-warnings'],app)
            stage('flutter-widgets',[flutter,'test','--reporter','expanded'],app)
            stage('flutter-web-build',[flutter,'build','web','--dart-define=HRSK_API_BASE=http://127.0.0.1:8085/hrsk_api'],app)
            if build:
                # Reinitialize disposable data for UI; no destructive operation unless identity verified.
                try:
                    verify()
                    r=subprocess.run(COMPOSE+['exec','-T','db','sh','-c','MYSQL_PWD="$MARIADB_PASSWORD" mariadb --user="$MARIADB_USER" --database="$MARIADB_DATABASE"'],input=(ROOT/'tests/seed.sql').read_text(),encoding='utf-8',cwd=ROOT,timeout=60,capture_output=True)
                    if r.returncode:raise RuntimeError('Synthetic UI seed failed')
                except Exception as exc: blocked('flutter-e2e',str(exc))
                else:
                    if args.ci:
                        stage('flutter-e2e',['xvfb-run','-a',flutter,'test','integration_test/portal_test.dart','-d','linux','--reporter','expanded'],app)
                    else:
                        driver=shutil.which('chromedriver')
                        if not driver:blocked('flutter-e2e','Install matching ChromeDriver on PATH (see README)')
                        else:
                            with (REPORTS/'chromedriver.txt').open('w',encoding='utf-8') as log:
                                process=subprocess.Popen([driver,'--port=4444','--allowed-ips=127.0.0.1'],stdout=log,stderr=subprocess.STDOUT,cwd=app)
                                try:
                                    time.sleep(2)
                                    if process.poll() is not None:blocked('flutter-e2e','ChromeDriver did not start; check log')
                                    else:stage('flutter-e2e',[flutter,'drive','-d','web-server','--web-hostname=127.0.0.1','--web-port=7357','--driver=test_driver/integration_test.dart','--target=integration_test/portal_test.dart'],app)
                                finally:
                                    process.terminate()
                                    try:process.wait(timeout=10)
                                    except subprocess.TimeoutExpired:process.kill();process.wait()
            else:blocked('flutter-e2e','Backend unavailable')
        else:
            for n in ('flutter-analyze','flutter-widgets','flutter-web-build','flutter-e2e'):blocked(n,'Flutter dependencies not resolved')
    else:
        for n in ('flutter-pub-get','flutter-analyze','flutter-widgets','flutter-web-build','flutter-e2e'):blocked(n,'Flutter SDK unavailable')
    save()
    summary=['# Final QA execution summary','',f'Run (UTC): {STAMP}', '', '| Stage | Result |','|---|---|']
    summary += [f"| {k} | {v['state']} |" for k,v in results.items()]
    try:
        import xml.etree.ElementTree as ET
        suites=list(ET.parse(REPORTS/'final-regression.xml').getroot().iter('testsuite'))
        totals={key:sum(int(x.get(key,'0')) for x in suites) for key in ('tests','failures','errors','skipped')}
        totals['passed']=totals['tests']-totals['failures']-totals['errors']-totals['skipped']
        summary += ['', 'API result: '+', '.join(f'{k}={v}' for k,v in totals.items())]
        (REPORTS/'api-metrics.json').write_text(json.dumps(totals,indent=2))
    except (OSError,ValueError,ET.ParseError): pass
    summary += ['', 'Release: not approved automatically. Review raw reports, Google configuration-dependent skip, security findings and UI backlog.']
    (REPORTS/'FINAL_EXECUTION_SUMMARY.md').write_text('\n'.join(summary)+'\n',encoding='utf-8')
    out=ROOT/f'HRSK-Final-Results-{STAMP}.zip'
    with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED) as z:
        for f in REPORTS.rglob('*'):
            if f.is_file():z.write(f,f.relative_to(REPORTS))
    print('Evidence archive: '+str(out),flush=True)
    required=['pull-db','build-api','start-api','preflight','offline-framework','api-regression','flutter-pub-get','flutter-analyze','flutter-widgets','flutter-web-build','flutter-e2e']
    if not args.ci:required+=['zap','trivy','dependency-audits','load-comparison',*[f'host-load-{u}-r{r}' for u in (5,25,50,100) for r in (1,2)],*[f'container-load-5-r{r}' for r in (1,2)]]
    return 0 if all(results.get(n,{}).get('state')=='PASS' for n in required) else 1
if __name__=='__main__':raise SystemExit(main())
