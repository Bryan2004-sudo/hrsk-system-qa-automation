"""Scan exact local image archives without granting Trivy a Docker socket."""
import json
import hashlib
import tarfile
import subprocess
import tempfile
from pathlib import Path
from .local import COMPOSE, ROOT, REPORTS, command, verify

SCANNER='aquasec/trivy:0.77.0'

def inspect(service):
    cid=command(COMPOSE+['ps','-q',service]).stdout.strip()
    if not cid or '\n' in cid: raise RuntimeError('Expected exactly one '+service+' container')
    image=command(['docker','inspect','--format','{{.Image}}',cid]).stdout.strip()
    obj=json.loads(command(['docker','image','inspect',image]).stdout)[0]
    return {'id':obj['Id'],'repo_digests':obj.get('RepoDigests') or [],'architecture':obj.get('Architecture'),'os':obj.get('Os'),'diff_ids':obj['RootFS']['Layers']}

def archive_identity(path,image):
    with tarfile.open(path,'r:*') as tar:
        manifest=json.load(tar.extractfile('manifest.json'))
        if len(manifest)!=1: raise ValueError('Expected one saved image')
        config=tar.extractfile(manifest[0]['Config']).read()
        digest='sha256:'+hashlib.sha256(config).hexdigest()
        layers=json.loads(config)['rootfs']['diff_ids']
    if digest!=image['id'] or layers!=image['diff_ids']: raise ValueError('Saved image config or layers mismatch')
    return {'config_digest':digest,'diff_ids':layers}

def scan_identity(raw,archive):
    metadata=raw.get('Metadata',{})
    layers=metadata.get('DiffIDs')
    return {'scanner_image_id':metadata.get('ImageID'),'ordered_layers_match':bool(layers) and layers==archive['diff_ids'],'config_digest':archive['config_digest']}

def assess(raw):
    if raw.get('ArtifactType')!='container_image' or not isinstance(raw.get('Results'),list) or not raw['Results']:
        raise ValueError('Missing image scan result inventory')
    counts={}; findings=[]
    for target in raw['Results']:
        for v in target.get('Vulnerabilities') or []:
            sev=v.get('Severity','UNKNOWN').upper(); counts[sev]=counts.get(sev,0)+1
            if sev in ('CRITICAL','HIGH'):
                findings.append({k:v.get(k) for k in ('VulnerabilityID','PkgName','InstalledVersion','FixedVersion','Severity','Status','PrimaryURL')} | {'target':target.get('Target')})
    return {'severity_counts':counts,'high_critical_findings':findings,'high_critical_count':len(findings),'gate_passed':not findings}

def main():
    verify()
    if any(REPORTS.glob('trivy-*')): raise SystemExit('Archive existing trivy reports before rerun.')
    result={}; status=0
    # Fresh scanner image, then pin its resolved image ID for this execution.
    command(['docker','pull',SCANNER],timeout=600)
    scanner=json.loads(command(['docker','image','inspect',SCANNER]).stdout)[0]
    sid=scanner['Id']; result['scanner']={'tag':SCANNER,'id':sid,'repo_digests':scanner.get('RepoDigests',[]),'version':command(['docker','run','--rm',sid,'--version'],timeout=60).stdout}
    for service in ('api','db'):
        print('Scanning actual '+service+' image (temporary archive; may need substantial free disk space).',flush=True)
        try:
            image=inspect(service)
            with tempfile.TemporaryDirectory(prefix='hrskfinal-trivy-') as tmp:
                archive=Path(tmp)/'image.tar'
                command(['docker','image','save','-o',str(archive),image['id']],timeout=600)
                saved=archive_identity(archive,image)
                args=['docker','run','--rm','--mount',f'type=bind,source={tmp},target=/input,readonly','--mount',f'type=bind,source={REPORTS.resolve()},target=/reports','--mount','type=volume,source=hrskfinal_trivy_cache,target=/root/.cache/trivy',sid,'image','--input','/input/image.tar','--scanners','vuln','--format','json','--output',f'/reports/trivy-{service}.json','--exit-code','0','--timeout','10m']
                with (REPORTS/f'trivy-{service}-console.txt').open('w',encoding='utf-8') as log:
                    r=subprocess.run(args,cwd=ROOT,stdout=log,stderr=subprocess.STDOUT,timeout=900)
                if r.returncode: raise RuntimeError('Trivy scan execution failed: '+str(r.returncode))
            raw=json.loads((REPORTS/f'trivy-{service}.json').read_text(encoding='utf-8-sig'))
            identity=scan_identity(raw,saved)
            result[service]={'image':image,'identity':identity,'scan_exit_code':0,**assess(raw)}
            result[service]['gate_passed'] &= identity['ordered_layers_match']
            if not result[service]['gate_passed']: status=1
        except Exception as exc:
            result[service]={'gate_passed':False,'error':type(exc).__name__+': '+str(exc)[:800]}; status=1
    (REPORTS/'trivy-summary.json').write_text(json.dumps(result,indent=2),encoding='utf-8'); print(json.dumps(result,indent=2)); return status
if __name__=='__main__': raise SystemExit(main())
