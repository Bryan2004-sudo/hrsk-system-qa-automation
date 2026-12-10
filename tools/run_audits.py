"""Audit the installed Python environment and the actual Composer lock in the running image."""
import json
import sys
from .local import REPORTS, COMPOSE, command, verify

def write(name,content): (REPORTS/name).write_text(content,encoding='utf-8')
def main():
    verify()
    if any(REPORTS.glob('audit-*')): raise SystemExit('Archive previous audit artifacts before rerunning.')
    write('audit-python-freeze.txt',command([sys.executable,'-m','pip','freeze','--all']).stdout)
    write('audit-python-version.txt',sys.version+'\n')
    write('audit-composer.lock',command(COMPOSE+['exec','-T','api','cat','/opt/hrsk/composer.lock']).stdout)
    results={}
    jobs=[('python',[sys.executable,'-m','pip_audit','--local','--format','json']),('composer',COMPOSE+['exec','-T','api','composer','--working-dir=/opt/hrsk','audit','--locked','--format=json'])]
    for name,args in jobs:
        print('Running '+name+' dependency audit...',flush=True)
        try:
            r=command(args,check=False,timeout=300)
            write(f'audit-{name}.json',r.stdout); write(f'audit-{name}-stderr.txt',r.stderr)
            try:
                obj=json.loads(r.stdout)
                if name=='python':
                    dependencies=obj.get('dependencies')
                    if not isinstance(dependencies,list): raise ValueError('Missing dependency results')
                    count=sum(len(d.get('vulns',[])) for d in dependencies)
                    skipped=sum(bool(d.get('skip_reason')) for d in dependencies)
                else:
                    if not isinstance(obj,dict) or 'advisories' not in obj: raise ValueError('Missing advisory results')
                    advisories=obj['advisories']; count=sum(len(v) for v in advisories.values()) if isinstance(advisories,dict) else len(advisories)
                    skipped=0
                results[name]={'exit_code':r.returncode,'advisories':count,'skipped_dependencies':skipped,'status':'review required' if r.returncode or count or skipped or obj.get('abandoned') else 'no reported advisories'}
            except (ValueError,TypeError,AttributeError): results[name]={'exit_code':r.returncode,'status':'incomplete or invalid audit output'}
        except Exception as e:
            write(f'audit-{name}-error.txt',str(e)); results[name]={'status':'incomplete: execution error'}
    write('audit-summary.json',json.dumps(results,indent=2)); print(json.dumps(results,indent=2))
    return 0 if all(v['status']=='no reported advisories' for v in results.values()) else 1
if __name__=='__main__': raise SystemExit(main())
