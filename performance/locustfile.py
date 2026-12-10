"""Read-only synthetic portal traffic. Run only through tools.run_load."""
import os
import uuid
from performance import diagnostics  # registers event listeners
from locust import HttpUser, task, between
from locust.exception import StopUser

HOST=os.environ.get('HRSK_LOAD_HOST','http://127.0.0.1:8085')
if HOST not in ('http://127.0.0.1:8085','http://api'): raise RuntimeError('Invalid QA host')

class PortalUser(HttpUser):
    host=HOST
    wait_time=between(1,3)
    def on_start(self):
        if self.environment.host!=HOST or os.environ.get('HRSK_FINAL_LOAD')!='1':
            raise StopUser('Use the guarded Final QA load runner.')
        self.client.trust_env=False
        self.tokens={role:os.environ.get('HRSK_LOAD_'+role.upper(),'') for role in ('student','teacher','parent','admin')}
        if not all(len(t)==64 for t in self.tokens.values()): raise StopUser('Missing local QA sessions')

    def read(self,role,endpoint,params,valid):
        request_id=uuid.uuid4().hex
        with self.client.get('/hrsk_api/'+endpoint,params=params,name=role+' / '+endpoint,headers={'Authorization':'Bearer '+self.tokens[role],'X-QA-Request-ID':request_id},context={'qa_request_id':request_id},timeout=10,allow_redirects=False,catch_response=True) as r:
            # Let Locust report the original transport exception; do not replace it with HTTP 0.
            if r.status_code==0: return
            if r.status_code!=200: r.failure(f'Unexpected HTTP {r.status_code}'); return
            try: body=r.json(); passed=valid(body)
            except (ValueError,TypeError,KeyError,AttributeError): passed=False
            if not passed: r.failure('Unexpected response contract')

    @task(4)
    def student_assignments(self):
        self.read('student','get_assignments.php',{'email':'s1@example.test'},lambda x:isinstance(x,list) and {int(r['id']) for r in x}=={201})

    @task(3)
    def student_grades(self):
        self.read('student','get_student_grades.php',{'student_email':'s1@example.test','subject_name':'QA Math 1'},lambda x:x.get('status')=='success' and float(x['data']['q1'])==80)

    @task(2)
    def parent_summary(self):
        self.read('parent','get_parent_child_data.php',{'parent_email':'parent1@example.test'},lambda x:isinstance(x,list) and bool(x) and all(r['student_email']=='s1@example.test' for r in x))

    @task(2)
    def teacher_roster(self):
        self.read('teacher','get_teacher_students.php',{'range':'1-6'},lambda x:isinstance(x,list) and {r['email'] for r in x}=={'s1@example.test'})

    @task(1)
    def admin_stats(self):
        self.read('admin','get_admin_stats.php',{},lambda x:x.get('students')==2 and x.get('teachers')==2)
