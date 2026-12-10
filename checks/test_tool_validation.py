"""Offline checks; run separately from the destructive API suite."""
import csv,json
from pathlib import Path
import pytest
from tools.run_load import evaluate, inspect_export, EXPECTED
from tools.run_trivy import assess

def stats(tmp_path,p95=1000,p99=2000,failed=0,missing=False):
    p=tmp_path/'x_stats.csv'; names=sorted(EXPECTED)
    if missing:names=names[:-1]
    with p.open('w',newline='') as f:
        w=csv.writer(f);w.writerow(['Name','Request Count','Failure Count','50%','95%','99%','Requests/s'])
        for i,n in enumerate(names):w.writerow([n,100,failed if i==0 else 0,6,p95,p99,2])
        w.writerow(['Aggregated',100*len(names),failed,6,p95,p99,10])
    return p

@pytest.mark.parametrize('kwargs,expected',[({},True),({'p95':1001},False),({'p99':2001},False),({'failed':6},False),({'missing':True},False),({'failed':5},True)])
def test_thresholds(tmp_path,kwargs,expected): assert evaluate(stats(tmp_path,**kwargs))['numeric_gate_passed'] is expected

@pytest.mark.parametrize('log,expected',[('Normal shutdown',False),('ValueError: I/O operation on closed file.',True),('Unhandled exception in greenlet',True)])
def test_execution_gate(tmp_path,log,expected):
    pre=tmp_path/'run';result={'requests':2,'failures':0}
    (tmp_path/'run-export.json').write_text(json.dumps({'requests':2,'failures':0,'runner_exceptions':0}))
    (tmp_path/'run-requests.jsonl').write_text('\n'.join(json.dumps({'error_type':'','request_id':str(i)}) for i in range(2)))
    (tmp_path/'run.html').touch();(tmp_path/'run_failures.csv').touch()
    assert bool(inspect_export(pre,result,log,0))==expected

def test_missing_export(tmp_path):
    with pytest.raises(FileNotFoundError):inspect_export(tmp_path/'run',{'requests':1,'failures':0},'',0)

@pytest.mark.parametrize('severity,passed',[('LOW',True),('HIGH',False),('CRITICAL',False)])
def test_trivy_gate(severity,passed):
    report={'ArtifactType':'container_image','Results':[{'Target':'test','Vulnerabilities':[{'Severity':severity,'VulnerabilityID':'example'}]}]}
    assert assess(report)['gate_passed'] is passed

def test_trivy_incomplete():
    with pytest.raises(ValueError):assess({'ArtifactType':'container_image','Results':[]})

@pytest.mark.parametrize('layers,expected',[(['sha256:a','sha256:b'],True),(['sha256:b','sha256:a'],False),([],False),(None,False)])
def test_ordered_image_layers(layers,expected):
    from tools.run_trivy import scan_identity
    assert scan_identity({'Metadata':{'DiffIDs':layers}}, {'diff_ids':['sha256:a','sha256:b'],'config_digest':'sha256:c'})['ordered_layers_match'] is expected
