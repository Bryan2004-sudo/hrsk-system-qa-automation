"""Concurrency and controlled database outage; never target a non-QA stack."""
from concurrent.futures import ThreadPoolExecutor
import time
import pytest
from .helpers import case, success, grade_data, TEACHER, PASSWORD
from .conftest import BASE, COMPOSE, run
from tools.local import session

pytestmark = pytest.mark.advanced

def get_token(call, email):
    return success(call('login.php','POST',data={'email':email,'password':PASSWORD}))['access_token']

def write(token,data):
    with session() as s:
        r=s.post(BASE+'save_quarterly_grades.php',data=data,headers={'Authorization':'Bearer '+token},timeout=20,allow_redirects=False)
        return r.status_code, r.json().get('status')

@case('REL-01','save_quarterly_grades.php; unique student/subject key','Concurrent valid updates preserve one complete grade tuple and one row')
def test_concurrent_same_grade(call,sql):
    token=get_token(call,TEACHER)
    tuples=[(80+i,81+i,82+i,83+i) for i in range(8)]
    jobs=[grade_data(**{f'q{j+1}':value for j,value in enumerate(values)}) for values in tuples]
    with ThreadPoolExecutor(max_workers=8) as pool:
        result=list(pool.map(lambda data:write(token,data),jobs))
    assert result==[(200,'success')]*len(jobs)
    row=sql("SELECT q1,q2,q3,q4 FROM student_grades WHERE student_email='s1@example.test' AND subject_id=101;")
    assert len(row.splitlines())==1
    assert tuple(float(v) for v in row.split('\t')) in tuples
    assert sql('SELECT COUNT(*) FROM student_grades;')=='2'

@case('REL-02','save_quarterly_grades.php; teacher_subjects','Parallel writes for different authorized students retain both results')
def test_concurrent_distinct_grades(call,sql):
    lower=get_token(call,TEACHER); upper=get_token(call,'teacher10@example.test')
    jobs=[(lower,grade_data(q1=91,q2=92,q3=93,q4=94)),(upper,grade_data(student_email='s10@example.test',subject_name='QA Math 10',q1=71,q2=72,q3=73,q4=74))]
    with ThreadPoolExecutor(max_workers=2) as pool:
        result=list(pool.map(lambda job:write(*job),jobs))
    assert result==[(200,'success'),(200,'success')]
    assert sql("SELECT q1,q2,q3,q4 FROM student_grades WHERE student_email='s1@example.test' AND subject_id=101;")=='91.00\t92.00\t93.00\t94.00'
    assert sql("SELECT q1,q2,q3,q4 FROM student_grades WHERE student_email='s10@example.test' AND subject_id=110;")=='71.00\t72.00\t73.00\t74.00'

@case('REL-03','db.php; Docker service recovery; BUG-008','Database outage returns 503 without details, then service and persisted grades recover')
@pytest.mark.outage
def test_database_outage_recovery(call,sql):
    token=get_token(call,TEACHER); h={'Authorization':'Bearer '+token}
    before=sql("SELECT q1,q2,q3,q4 FROM student_grades WHERE student_email='s1@example.test' AND subject_id=101;")
    params={'student_email':'s1@example.test','subject_name':'QA Math 1'}
    assert call('get_student_grades.php',headers=h,params=params).status_code==200
    try:
        run(COMPOSE+['stop','db'])
        start=time.monotonic()
        with session() as s:
            r=s.get(BASE+'get_student_grades.php',params=params,headers=h,timeout=30,allow_redirects=False)
        print(f'Outage response duration: {time.monotonic()-start:.2f}s')
        assert r.status_code==503
        assert r.json()=={'status':'error','message':'Database unavailable'}
    finally:
        run(COMPOSE+['start','db'])
        deadline=time.monotonic()+90
        while time.monotonic()<deadline:
            try:
                with session() as s:
                    r=s.get(BASE+'get_student_grades.php',params=params,headers=h,timeout=5,allow_redirects=False)
                if r.status_code==200 and r.json().get('status')=='success': break
            except (OSError,ValueError): pass
            time.sleep(2)
        else: pytest.fail('API failed to recover within 90 seconds; check docker compose logs db api')
    assert sql("SELECT q1,q2,q3,q4 FROM student_grades WHERE student_email='s1@example.test' AND subject_id=101;")==before
    assert sql('SELECT COUNT(*) FROM student_grades;')=='2'
