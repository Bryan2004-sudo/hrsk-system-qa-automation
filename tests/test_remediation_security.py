import hashlib
import time
import pytest
from .helpers import *
from .conftest import run, COMPOSE

UPPER = 'teacher10@example.test'
PARENT = 'parent1@example.test'
OTHER_PARENT = 'parent10@example.test'
UPPER_STUDENT = 's10@example.test'


def token(call, email=TEACHER, password=PASSWORD):
    result = success(call('login.php','POST',data={'email':email,'password':password}))
    assert result['token_type']=='Bearer' and result['expires_in']==3600
    assert len(result['access_token'])==64
    return result['access_token']


def bearer(t):
    return {'Authorization':'Bearer '+t}


@case('AUTH-05','auth_sessions; login.php; logout.php','Token is hashed at rest and logout revokes it')
@pytest.mark.security
def test_token_lifecycle(call,sql):
    t=token(call)
    stored=sql('SELECT token_hash FROM auth_sessions;')
    assert stored==hashlib.sha256(t.encode()).hexdigest() and stored!=t
    h=bearer(t)
    assert call('get_teacher_students.php',headers=h,params={'range':'1-6'}).status_code==200
    success(call('logout.php','POST',headers=h))
    denied(call('get_teacher_students.php',headers=h))
    assert sql('SELECT COUNT(*) FROM auth_sessions;')=='0'


@case('AUTH-06','auth_sessions; users.isApproved','Expired or revoked approval prevents further access')
@pytest.mark.security
@pytest.mark.parametrize('change',["UPDATE auth_sessions SET expires_at=DATE_SUB(UTC_TIMESTAMP(),INTERVAL 1 SECOND);","UPDATE users SET isApproved=0 WHERE email='approved@example.test';"],ids=['expired','approval-revoked'])
def test_session_invalidated(call,sql,change):
    t=token(call); sql(change)
    denied(call('get_teacher_students.php',headers=bearer(t)))


@case('AUTH-07','Bearer validation','Invalid or forged session token is rejected')
@pytest.mark.security
@pytest.mark.parametrize('value',['Bearer '+'0'*64,'Basic abc','Bearer invalid'],ids=['unknown-token','wrong-scheme','malformed'])
def test_invalid_token(call,value):
    denied(call('get_admin_stats.php',headers={'Authorization':value}))


@case('AUTH-08','register.php; login.php; approve_user.php','New password hashes authenticate only after admin approval')
@pytest.mark.security
def test_approval_roundtrip(call,sql):
    success(call('register.php','POST',data=registration()))
    denied(call('login.php','POST',data={'email':'new@example.test','password':PASSWORD}))
    pending=payload(call('get_pending_users.php',as_user=ADMIN))
    row=next(r for r in pending if r['email']=='new@example.test')
    assert 'password' not in row and 'google_sub' not in row
    success(call('approve_user.php','POST',as_user=ADMIN,data={'id':row['id']}))
    t=token(call,'new@example.test'); assert t
    assert sql("SELECT isApproved FROM users WHERE email='new@example.test';")=='1'


@case('AUTH-09','login.php; password_verify','Legacy plaintext credentials never authenticate')
@pytest.mark.security
def test_plaintext_not_accepted(call,sql):
    sql("UPDATE users SET password='QA-only-password-123' WHERE email='approved@example.test';")
    denied(call('login.php','POST',data={'email':TEACHER,'password':PASSWORD}))


@case('AUTH-10','auth_attempts; login.php','Excessive login requests are throttled with HTTP 429')
@pytest.mark.security
def test_rate_limit(call,sql):
    # Obtain actual container-observed bucket key via a normal request; no assumed IP.
    denied(call('login.php','POST',data={'email':TEACHER,'password':'wrong'}))
    sql('UPDATE auth_attempts SET attempts=30;')
    r=call('login.php','POST',data={'email':TEACHER,'password':PASSWORD})
    # A fixed five-minute bucket may roll over; retry with newly observed bucket.
    if r.status_code!=429:
        sql('UPDATE auth_attempts SET attempts=30;')
        r=call('login.php','POST',data={'email':TEACHER,'password':PASSWORD})
    assert r.status_code==429 and r.json()['status']=='error' and 'Retry-After' in r.headers


@case('SEC-05','get_parent_child_data.php; get_student_grades.php; assignments','Authenticated users cannot read other identities or administrative data')
@pytest.mark.security
@pytest.mark.parametrize('actor,endpoint,params',[(PARENT,'get_parent_child_data.php',{'parent_email':OTHER_PARENT}),(STUDENT,'get_student_grades.php',{'student_email':UPPER_STUDENT,'subject_name':'QA Math 10'}),(TEACHER,'get_student_grades.php',{'student_email':UPPER_STUDENT,'subject_name':'QA Math 10'}),(TEACHER,'get_student_grades.php',{'student_email':STUDENT,'subject_name':'QA Science 1'}),(STUDENT,'get_assignments.php',{'email':UPPER_STUDENT}),(TEACHER,'get_teacher_assignments.php',{'email':UPPER}),(PARENT,'get_admin_stats.php',{}),(TEACHER,'get_pending_users.php',{})],ids=['parent-cross-record','student-cross-grades','teacher-cross-grade','teacher-unassigned-subject','student-cross-assignments','teacher-cross-assignments','parent-admin-stats','teacher-pending-list'])
def test_cross_role_read(call,actor,endpoint,params):
    denied(call(endpoint,as_user=actor,params=params))


@case('SEC-06','get_teacher_students.php','Teacher roster is constrained by server-side role range')
@pytest.mark.security
@pytest.mark.parametrize('actor,expected',[(TEACHER,{STUDENT}),(UPPER,{UPPER_STUDENT})],ids=['lower','upper'])
def test_roster_scope(call,actor,expected):
    rows=payload(call('get_teacher_students.php',as_user=actor,params={'range':'1-10'}))
    assert {r['email'] for r in rows}==expected


@case('SEC-07','save_quarterly_grades.php','Non-owner or unassigned actor cannot alter grades')
@pytest.mark.security
@pytest.mark.parametrize('actor,data',[(STUDENT,grade_data(q1=99)),(PARENT,grade_data(q1=99)),(UPPER,grade_data(q1=99)),(TEACHER,grade_data(subject_name='QA Science 1',q1=99))],ids=['student','parent','upper-teacher','unassigned-subject'])
def test_grade_write_scope(call,sql,actor,data):
    denied(call('save_quarterly_grades.php','POST',as_user=actor,data=data))
    assert sql("SELECT q1 FROM student_grades WHERE student_email='s1@example.test' AND subject_id=101;")=='80.00'
    assert sql('SELECT COUNT(*) FROM student_grades;')=='2'


@case('SEC-08','assignment mutation endpoints','Teacher cannot mutate another teacher’s assignment or spoof owner')
@pytest.mark.security
@pytest.mark.parametrize('endpoint,data',[('update_assignment.php',{'assignment_id':210,'title':'QA Unauthorized'}),('delete_assignment.php',{'assignment_id':210}),('add_assignment.php',{'teacher_email':UPPER,'subject_name':'QA Math 10','sy_id':101,'title':'QA Unauthorized'})],ids=['edit','delete','spoof-create'])
def test_assignment_scope(call,sql,endpoint,data):
    denied(call(endpoint,'POST',as_user=TEACHER,data=data))
    assert sql('SELECT title FROM assignments WHERE id=210;')=='QA Grade 10 Assignment'
    assert sql('SELECT COUNT(*) FROM assignments;')=='2'


@case('SEC-09','approve_user.php; enlist_student.php; content endpoints','Non-admin users cannot execute administrative mutations')
@pytest.mark.security
@pytest.mark.parametrize('endpoint,data,table,count',[('approve_user.php',{'id':1},'users',8),('enlist_student.php',enlistment(),'students',2),('manage_announcements.php',{'action':'delete','id':301},'announcements',1),('manage_slideshow.php',{'action':'delete','id':401},'slideshow',1)],ids=['approval','enrollment','announcement','slideshow'])
def test_admin_write_scope(call,sql,endpoint,data,table,count):
    denied(call(endpoint,'POST',as_user=TEACHER,data=data))
    assert sql(f'SELECT COUNT(*) FROM {table};')==str(count)
    if endpoint=='approve_user.php': assert sql("SELECT isApproved FROM users WHERE email='pending@example.test';")=='0'


@case('GOOG-01','google_login.php; google_challenge.php','Unconfigured Google provider fails closed; configured provider rejects invalid challenge')
@pytest.mark.security
@pytest.mark.parametrize('endpoint',['google_login.php','google_challenge.php'])
def test_google_configuration(call,endpoint):
    configured=bool(run(COMPOSE+['exec','-T','api','printenv','HRSK_GOOGLE_CLIENT_ID']))
    r=call(endpoint,'POST',data={'id_token':'invalid','nonce':'0'*64})
    if not configured:
        assert r.status_code==503 and r.json()['status']=='error'
    elif endpoint=='google_challenge.php':
        assert len(success(r)['nonce'])==64
    else: denied(r)


@case('GOOG-02','google_link.php','Anonymous account-link request is rejected without mutation')
@pytest.mark.security
def test_google_anonymous_link(call,sql):
    denied(call('google_link.php','POST',data={'id_token':'invalid','nonce':'0'*64,'password':PASSWORD}))
    assert sql('SELECT COUNT(*) FROM users WHERE google_sub IS NOT NULL;')=='0'


@case('GOOG-03','google_login.php','Invalid Google token with genuine challenge never produces a session (negative check, not proof of live signature verification)')
@pytest.mark.security
def test_google_bad_signature(call,sql):
    r=call('google_challenge.php','POST')
    if r.status_code==503:
        pytest.skip('Set HRSK_GOOGLE_CLIENT_ID for Google verifier negative test')
    n=success(r)['nonce']
    denied(call('google_login.php','POST',data={'id_token':'not.a.valid-token','nonce':n}))
    assert sql('SELECT COUNT(*) FROM auth_sessions;')=='0'
