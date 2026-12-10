import pytest
from .helpers import *

@case('AUTH-01','login.php','Approved account returns its own identity, role and assigned grade range')
@pytest.mark.parametrize('email,role,grades', [(TEACHER,'Teacher (1-6)','1-6'),('teacher10@example.test','Teacher (7-10)','7-10')], ids=['lower-teacher','upper-teacher'])
def test_auth_01_approved(call,email,role,grades):
    user = success(call('login.php','POST',data=dict(email=email,password=PASSWORD)))['user']
    assert (user['email'],user['role'],user['assigned_grades'],user['isApproved']) == (email,role,grades,1)
    assert 'password' not in user

@case('AUTH-02','login.php','Incorrect or missing credentials are rejected')
@pytest.mark.parametrize('data',[{'email':TEACHER,'password':'incorrect'}, {'email':'unknown@example.test','password':PASSWORD},{'email':TEACHER},{'password':PASSWORD},{}], ids=['wrong-password','unknown-email','missing-password','missing-email','empty'])
def test_auth_02_invalid(call,data):
    rejected(call('login.php','POST',data=data), allow_auth=True)

@case('AUTH-03','register.php; login.php; users.isApproved','Pending account cannot authenticate')
@pytest.mark.security
def test_auth_03_pending(call):
    rejected(call('login.php','POST',data={'email':'pending@example.test','password':PASSWORD}), allow_auth=True)

@case('REG-01','register.php; users','Valid teacher registration persists pending status and assigned range')
@pytest.mark.parametrize('role,grades',[('Teacher (1-6)','1-6'),('Teacher (7-10)','7-10')],ids=['lower','upper'])
@pytest.mark.legacy
def test_reg_01_teacher(call,sql,role,grades):
    success(call('register.php','POST',data=registration(role=role)))
    assert sql("SELECT CONCAT(role,':',assigned_grades,':',isApproved) FROM users WHERE email='new@example.test';") == f'{role}:{grades}:0'

@case('REG-02','register.php','Each required registration field must be present')
@pytest.mark.parametrize('field',['name','email','password','role'])
def test_reg_02_required(call,sql,field):
    data=registration(); data.pop(field)
    rejected(call('register.php','POST',data=data))
    assert sql("SELECT COUNT(*) FROM users;") == '8'

@case('REG-03','register.php; users UNIQUE(email)','Duplicate email is rejected without creating another user')
@pytest.mark.parametrize('email',[TEACHER,TEACHER.upper()],ids=['exact','case-variant'])
def test_reg_03_duplicate(call,sql,email):
    rejected(call('register.php','POST',data=registration(email=email)))
    assert sql('SELECT COUNT(*) FROM users;') == '8'

@case('REG-04','Proposed validation; register.php','Malformed email is rejected and no user is persisted')
@pytest.mark.policy
@pytest.mark.parametrize('email',['not-an-email','missing-domain@'],ids=['no-at','no-domain'])
def test_reg_04_email(call,sql,email):
    response=call('register.php','POST',data=registration(email=email))
    assert sql('SELECT COUNT(*) FROM users;') == '8', 'Invalid registration changed users'
    rejected(response)

@case('REG-05','Proposed role allowlist; register.php','Unsupported role cannot be registered')
@pytest.mark.security
def test_reg_05_role(call,sql):
    response=call('register.php','POST',data=registration(role='QA-invalid-role'))
    assert sql('SELECT COUNT(*) FROM users;') == '8', 'Unsupported role persisted'
    rejected(response)

@case('AUTH-04','Proposed secure storage; users.password','Registered password is not stored verbatim')
@pytest.mark.security
@pytest.mark.legacy
def test_auth_04_password_storage(call,sql):
    success(call('register.php','POST',data=registration()))
    assert sql("SELECT COUNT(*) FROM users WHERE email='new@example.test' AND password='QA-only-password-123';") == '0', 'Plaintext password stored'
