from decimal import Decimal
import pytest
from .helpers import *

@case('STU-01','enlist_student.php; students/users/student_grades','Enlistment creates student, two pending accounts and grade-specific subjects')
@pytest.mark.legacy
def test_stu_01_enlist(call,sql):
    success(call('enlist_student.php','POST',as_user=ADMIN,data=enlistment()))
    assert sql("SELECT COUNT(*) FROM students WHERE email='newstudent@example.test' AND grade_level=1;") == '1'
    assert sql("SELECT COUNT(*) FROM users WHERE email IN ('newstudent@example.test','newparent@example.test') AND isApproved=0;") == '2'
    assert sql("SELECT GROUP_CONCAT(subject_id ORDER BY subject_id) FROM student_grades WHERE student_email='newstudent@example.test';") == '101,102'

@case('STU-02','enlist_student.php transaction; unique indexes','Duplicate identity rolls back all enrollment changes')
@pytest.mark.legacy
@pytest.mark.parametrize('overrides',[{'student_no':'QA-S1'},{'email':STUDENT},{'parent_email':'parent1@example.test'},{'email':TEACHER}],ids=['number','student-email','parent-email','existing-user'])
def test_stu_02_rollback(call,sql,overrides):
    rejected(call('enlist_student.php','POST',as_user=ADMIN,data=enlistment(**overrides)))
    assert [sql(f'SELECT COUNT(*) FROM {table};') for table in ('students','users','student_grades')] == ['2','8','2']

@case('STU-03','Proposed validation; enlist_student.php','Incomplete student details are rejected without partial records')
@pytest.mark.policy
@pytest.mark.legacy
@pytest.mark.parametrize('field',['name','student_no','email','parent_email','password','parent_name'])
def test_stu_03_required(call,sql,field):
    data=enlistment(); data.pop(field)
    response=call('enlist_student.php','POST',as_user=ADMIN,data=data)
    assert [sql(f'SELECT COUNT(*) FROM {table};') for table in ('students','users','student_grades')] == ['2','8','2'], 'Incomplete enrollment mutated database'
    rejected(response)

@case('STU-04','get_teacher_students.php','Returned students match requested numerical grade range (legacy filter)')
@pytest.mark.legacy
@pytest.mark.parametrize('range_,expected',[('1-6',{STUDENT}),('7-10',{'s10@example.test'}),('1-10',{STUDENT,'s10@example.test'}),('2-9',set()),('10-10',{'s10@example.test'})],ids=['lower','upper','all','empty','exact-ten'])
def test_stu_04_filter(call,range_,expected):
    rows=payload(call('get_teacher_students.php',as_user=ADMIN,params={'range':range_}))
    assert isinstance(rows,list)
    assert {r['email'] for r in rows} == expected
    assert all('password' not in r for r in rows)

@case('GRD-01','get_student_grades.php; student_grades','Existing quarterly grades match fixture values')
@pytest.mark.legacy
def test_grd_01_read(call):
    data=success(call('get_student_grades.php',as_user=TEACHER,params={'student_email':STUDENT,'subject_name':SUBJECT}))['data']
    assert [Decimal(str(data[f'q{i}'])) for i in range(1,5)] == [80,90,85,95]

@case('GRD-02','get_student_grades.php','Missing grade lookup parameters return an error')
@pytest.mark.parametrize('params',[{}, {'student_email':STUDENT},{'subject_name':SUBJECT}],ids=['both','subject','student'])
def test_grd_02_missing(call,params):
    rejected(call('get_student_grades.php',as_user=TEACHER,params=params))

@case('GRD-03','save_quarterly_grades.php; unique(student_email,subject_id)','Valid grade write and read-back agree; repeated update preserves one record')
@pytest.mark.legacy
@pytest.mark.parametrize('value',[0,100,75.25],ids=['zero','hundred','decimal'])
def test_grd_03_upsert(call,sql,value):
    for _ in range(2):
        success(call('save_quarterly_grades.php','POST',as_user=TEACHER,data=grade_data(q1=value)))
    data=success(call('get_student_grades.php',as_user=TEACHER,params={'student_email':STUDENT,'subject_name':SUBJECT}))['data']
    assert Decimal(str(data['q1'])) == Decimal(str(value))
    assert sql("SELECT COUNT(*) FROM student_grades WHERE student_email='s1@example.test' AND subject_id=101;") == '1'

@case('GRD-04','Proposed 0–100 grade domain; save_quarterly_grades.php','Out-of-range grades are rejected and previous value preserved')
@pytest.mark.policy
@pytest.mark.legacy
@pytest.mark.parametrize('value',[-1,101],ids=['below-min','above-max'])
def test_grd_04_invalid(call,sql,value):
    response=call('save_quarterly_grades.php','POST',as_user=TEACHER,data=grade_data(q1=value))
    assert Decimal(sql("SELECT q1 FROM student_grades WHERE student_email='s1@example.test' AND subject_id=101;")) == 80, 'Invalid grade changed persisted value'
    rejected(response)

@case('GRD-05','save_quarterly_grades.php; subjects','Unknown subject must not report a successful save')
@pytest.mark.legacy
def test_grd_05_unknown_subject(call,sql):
    response=call('save_quarterly_grades.php','POST',as_user=TEACHER,data=grade_data(subject_name='QA Missing Subject'))
    assert sql('SELECT COUNT(*) FROM student_grades;') == '2'
    rejected(response)

@case('GRD-06','Proposed referential integrity; student_grades','Unknown student cannot receive a grade')
@pytest.mark.policy
@pytest.mark.legacy
def test_grd_06_unknown_student(call,sql):
    response=call('save_quarterly_grades.php','POST',as_user=TEACHER,data=grade_data(student_email='absent@example.test'))
    assert sql('SELECT COUNT(*) FROM student_grades;') == '2', 'Orphan grade persisted'
    rejected(response)

@case('PAR-01','get_parent_child_data.php','Parent lookup returns only its matching synthetic child and correct arithmetic average')
@pytest.mark.legacy
@pytest.mark.parametrize('parent,student',[('parent1@example.test','s1@example.test'),('parent10@example.test','s10@example.test')],ids=['lower','upper'])
def test_par_01_average(call,parent,student):
    rows=payload(call('get_parent_child_data.php',as_user=parent,params={'parent_email':parent}))
    assert isinstance(rows,list) and rows
    assert {row['student_email'] for row in rows} == {student}
    expected=Decimal('87.5') if student==STUDENT else Decimal('85')
    assert Decimal(str(rows[0]['grade'])) == expected

@case('PAR-02','get_parent_child_data.php','Unknown identity returns an empty list')
@pytest.mark.legacy
def test_par_02_unknown(call):
    assert payload(call('get_parent_child_data.php',as_user=ADMIN,params={'parent_email':'absent@example.test'})) == []
