"""Extended assurance checks; only the synthetic local Final QA stack."""
import hashlib
import pytest
from .helpers import case, ADMIN, STUDENT, TEACHER, PASSWORD, success, denied

pytestmark = [pytest.mark.advanced, pytest.mark.security]

@case('ADV-01','db.php; protected API responses','Sensitive JSON responses prohibit storage and advertise JSON')
@pytest.mark.parametrize('endpoint,actor,params',[
    ('get_admin_stats.php',ADMIN,{}),
    ('get_student_grades.php',STUDENT,{'student_email':STUDENT,'subject_name':'QA Math 1'}),
    ('get_parent_child_data.php','parent1@example.test',{'parent_email':'parent1@example.test'}),
],ids=['admin','grades','parent'])
def test_sensitive_cache_headers(call,endpoint,actor,params):
    r=call(endpoint,as_user=actor,params=params)
    assert r.status_code==200
    assert 'no-store' in r.headers.get('Cache-Control','').lower()
    assert r.headers.get('Content-Type','').lower().startswith('application/json')

@case('ADV-02','db.php CORS policy','An untrusted browser origin does not receive cross-origin access')
@pytest.mark.parametrize('method',['OPTIONS','GET'])
def test_untrusted_origin(call,method):
    r=call('get_admin_stats.php',method,headers={'Origin':'https://untrusted.example.test','Access-Control-Request-Method':'GET','Access-Control-Request-Headers':'authorization'})
    assert r.status_code==(204 if method=='OPTIONS' else 401)
    assert 'Access-Control-Allow-Origin' not in r.headers
    assert 'Access-Control-Allow-Credentials' not in r.headers

@case('ADV-03','login.php; auth_sessions','Logging out one token does not revoke another valid session for the same account')
def test_independent_sessions(call,sql):
    a=success(call('login.php','POST',data={'email':ADMIN,'password':PASSWORD}))['access_token']
    b=success(call('login.php','POST',data={'email':ADMIN,'password':PASSWORD}))['access_token']
    assert a!=b
    success(call('logout.php','POST',headers={'Authorization':'Bearer '+a}))
    denied(call('get_admin_stats.php',headers={'Authorization':'Bearer '+a}))
    assert call('get_admin_stats.php',headers={'Authorization':'Bearer '+b}).status_code==200
    assert sql('SELECT token_hash FROM auth_sessions;')==hashlib.sha256(b.encode()).hexdigest()

@case('ADV-04','db.php actor; get_admin_stats.php','Session permissions follow current server-side role, not original login role')
def test_role_change(call,sql):
    t=success(call('login.php','POST',data={'email':ADMIN,'password':PASSWORD}))['access_token']
    h={'Authorization':'Bearer '+t}
    assert call('get_admin_stats.php',headers=h).status_code==200
    sql("UPDATE users SET role='Teacher (1-6)' WHERE email='admin@example.test';")
    denied(call('get_admin_stats.php',headers=h))

@case('ADV-05','upload_slideshow.php','Incorrect file contents are rejected even if client labels them as PNG')
@pytest.mark.parametrize('filename,mime',[('qa.png','image/png'),('qa.jpg','image/jpeg')],ids=['png-label','jpeg-label'])
def test_mislabelled_upload(call,sql,filename,mime):
    r=call('upload_slideshow.php','POST',as_user=ADMIN,files={'image':(filename,b'QA non-image fixture',mime)})
    assert r.status_code==400 and r.json().get('status')=='error'
    assert sql('SELECT COUNT(*) FROM slideshow;')=='1'

@case('ADV-06','get_pending_users.php; login.php','Account response excludes stored password, token hash and provider identifier')
@pytest.mark.parametrize('endpoint',['login.php','get_pending_users.php'])
def test_no_secret_fields(call,endpoint):
    r=call(endpoint,'POST',data={'email':ADMIN,'password':PASSWORD}) if endpoint=='login.php' else call(endpoint,as_user=ADMIN)
    assert r.status_code==200
    def keys(value):
        if isinstance(value,dict):
            return set(value).union(*(keys(v) for v in value.values()))
        if isinstance(value,list): return set().union(*(keys(v) for v in value))
        return set()
    assert not keys(r.json()) & {'password','token_hash','google_sub','password_hash'}

@case('ADV-07','get_student_grades.php; manage_announcements.php','Protected reads and writes enforce HTTP method contracts')
@pytest.mark.parametrize('endpoint,method,data',[('get_student_grades.php','POST',{}),('save_quarterly_grades.php','GET',{}),('manage_announcements.php','GET',{'action':'delete','id':301})],ids=['read-as-post','write-as-get','delete-as-get'])
def test_wrong_method(call,sql,endpoint,method,data):
    r=call(endpoint,method,as_user=ADMIN,params=data if method=='GET' else None,data=data if method=='POST' else None)
    assert r.status_code==405 and r.json().get('status')=='error'
    assert sql('SELECT COUNT(*) FROM announcements;')=='1'
    assert sql("SELECT q1 FROM student_grades WHERE student_email='s1@example.test' AND subject_id=101;")=='80.00'
