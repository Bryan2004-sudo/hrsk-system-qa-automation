"""Hard-coded isolation checks shared by Final QA command-line tools."""
import json
import subprocess
from pathlib import Path
import requests

ROOT = Path(__file__).resolve().parents[1]
BASE = 'http://127.0.0.1:8085/hrsk_api/'
PROJECT = 'hrsk-qa-final'
COMPOSE = ['docker','compose','-f',str(ROOT/'compose.yaml'),'-p',PROJECT]
REPORTS = ROOT/'reports'
PASSWORD = 'QA-only-password-123'
ACTORS = {'admin':'admin@example.test','teacher':'approved@example.test','student':'s1@example.test','parent':'parent1@example.test'}

def command(args, *, check=True, timeout=90, **kwargs):
    result = subprocess.run(args,cwd=ROOT,encoding='utf-8',errors='replace',capture_output=True,timeout=timeout,**kwargs)
    if check and result.returncode:
        raise RuntimeError(f'Command failed ({result.returncode}): {result.stderr[-1200:]}')
    return result

def session():
    s=requests.Session(); s.trust_env=False; return s

def verify():
    c=json.loads(command(COMPOSE+['config','--format','json']).stdout)
    services=c['services']; api=services['api']; db=services['db']; vol=c['volumes']['qa_data']
    if (c['name']!=PROJECT or api['environment']['HRSK_DB_NAME']!='hrsk_final_db'
        or api['environment']['HRSK_DB_HOST']!='db' or db['environment']['MARIADB_DATABASE']!='hrsk_final_db'
        or vol['name']!=PROJECT+'_qa_data' or vol.get('external',False)
        or not any(str(p['published'])=='8085' and p.get('host_ip')=='127.0.0.1' for p in api['ports'])):
        raise RuntimeError('Final QA isolation checks failed; refusing to run.')
    if command(COMPOSE+['port','api','80']).stdout.strip()!='127.0.0.1:8085':
        raise RuntimeError('Final QA API port is not running.')
    actual=command(COMPOSE+['exec','-T','db','sh','-c','MYSQL_PWD="$MARIADB_PASSWORD" mariadb --user="$MARIADB_USER" --database="$MARIADB_DATABASE" --batch --skip-column-names -e "SELECT DATABASE();"']).stdout.strip()
    if actual!='hrsk_final_db': raise RuntimeError('Unexpected database.')
    with session() as s:
        r=s.get(BASE+'test.php',timeout=10,allow_redirects=False)
        if r.status_code!=200 or 'APACHE IS READING THIS FOLDER' not in r.text: raise RuntimeError('Unexpected QA endpoint.')
    REPORTS.mkdir(exist_ok=True)

def login(s,email):
    r=s.post(BASE+'login.php',data={'email':email,'password':PASSWORD},timeout=20,allow_redirects=False)
    if r.status_code!=200: raise RuntimeError(f'Synthetic login failed for {email}: HTTP {r.status_code}; check seed and rate limit.')
    token=r.json().get('access_token')
    if not isinstance(token,str) or len(token)!=64: raise RuntimeError('No QA session token returned.')
    return token

def logout(s,token):
    r=s.post(BASE+'logout.php',headers={'Authorization':'Bearer '+token},timeout=10,allow_redirects=False)
    return r.status_code==200
