import pytest
from .helpers import *

@case('SEC-01','Proposed authorization; protected PHP endpoints','Anonymous request to protected academic data returns HTTP 401/403')
@pytest.mark.security
@pytest.mark.parametrize('endpoint,params',[
 ('get_admin_stats.php',{}),('get_teacher_students.php',{'range':'1-6'}),('get_student_grades.php',{'student_email':STUDENT,'subject_name':SUBJECT}),('get_parent_child_data.php',{'parent_email':'parent1@example.test'}),('get_assignments.php',{'email':STUDENT}),('get_teacher_assignments.php',{'email':TEACHER})],ids=['admin-stats','student-roster','grades','parent-record','student-assignments','teacher-assignments'])
def test_sec_01_anonymous_read(call,endpoint,params):
    denied(call(endpoint,params=params))

@case('SEC-02','Proposed authorization; save_quarterly_grades.php','Anonymous grade write is denied and persisted grade is unchanged')
@pytest.mark.security
def test_sec_02_anonymous_grade_write(call,sql):
    response=call('save_quarterly_grades.php','POST',data=grade_data(q1=99))
    assert sql("SELECT q1 FROM student_grades WHERE student_email='s1@example.test' AND subject_id=101;") == '80.00', 'Anonymous request changed grade'
    denied(response)

@case('SEC-03','Proposed authorization; assignment endpoints','Anonymous edit/delete is denied without changing assignment')
@pytest.mark.security
@pytest.mark.parametrize('endpoint,data',[('update_assignment.php',{'assignment_id':201,'title':'QA Unauthorized'}),('delete_assignment.php',{'assignment_id':201})],ids=['edit','delete'])
def test_sec_03_anonymous_assignment_write(call,sql,endpoint,data):
    response=call(endpoint,'POST',data=data)
    assert sql('SELECT title FROM assignments WHERE id=201;') == 'QA Grade 1 Assignment', 'Anonymous request changed assignment'
    denied(response)

@case('SEC-04','Proposed authorization; manage_announcements.php; manage_slideshow.php','Anonymous content deletion is denied with record preserved')
@pytest.mark.security
@pytest.mark.parametrize('endpoint,table,id_',[('manage_announcements.php','announcements',301),('manage_slideshow.php','slideshow',401)],ids=['announcement','slideshow'])
def test_sec_04_anonymous_content_delete(call,sql,endpoint,table,id_):
    response=call(endpoint,'POST',data={'action':'delete','id':id_})
    assert sql(f'SELECT COUNT(*) FROM {table} WHERE id={id_};') == '1', 'Anonymous request deleted content'
    denied(response)

@case('API-01','Flutter admin_dashboard.dart; expected PHP routes','Frontend-referenced account approval route exists and rejects anonymous request')
@pytest.mark.security
@pytest.mark.parametrize('endpoint,method,data',[('get_pending_users.php','GET',None),('approve_user.php','POST',{'id':999999})],ids=['pending-list','approve'])
def test_api_01_approval_route(call,endpoint,method,data):
    response=call(endpoint,method,data=data)
    assert response.status_code != 404, 'Frontend-referenced PHP route is missing'
    denied(response)

@case('API-02','check_db.php; check_assignments_table.php','Database metadata endpoint reports required schema fields (legacy contract)')
@pytest.mark.legacy
def test_api_02_schema(call):
    schema=payload(call('check_db.php',as_user=ADMIN))
    assert {'subjects','assignments','school_years','students','student_grades'} <= set(schema)
    cols=payload(call('check_assignments_table.php',as_user=ADMIN))
    assert {'id','subject_id','teacher_email','sy_id','title','description'} <= {c['Field'] for c in cols}

@case('API-03','get_admin_stats.php','Admin counters include approved student and teacher accounts only')
@pytest.mark.legacy
def test_api_03_stats(call):
    data=payload(call('get_admin_stats.php',as_user=ADMIN))
    assert type(data['students']) is int and type(data['teachers']) is int
    assert (data['students'],data['teachers']) == (2,2)

@case('API-04','Proposed error contract; register.php','Invalid client input returns 4xx HTTP status and JSON error')
@pytest.mark.policy
def test_api_04_status(call):
    response=call('register.php','POST',data={})
    rejected(response)
    assert response.status_code in (400,422), 'Error response incorrectly uses success HTTP status'
